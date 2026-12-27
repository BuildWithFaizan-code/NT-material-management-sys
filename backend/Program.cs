using System.IO.Compression;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading.RateLimiting;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.ResponseCompression;
using Microsoft.Data.SqlClient;
using Microsoft.IdentityModel.Tokens;
using MMSERP.Api.Common;
using MMSERP.Api.Middleware;
using MMSERP.Api.Models;
using MMSERP.Api.Repositories;
using MMSERP.Api.Services;

var builder = WebApplication.CreateBuilder(args);

// Load optional developer-local overrides (gitignored)
builder.Configuration.AddJsonFile("appsettings.Local.json", optional: true, reloadOnChange: true);
builder.Configuration.AddJsonFile(Path.Combine(builder.Environment.ContentRootPath, "appsettings.Local.json"), optional: true, reloadOnChange: true);

// ============================================================================
// 1. Secrets & Environment Validation
// ============================================================================
var dbConnectionString = DbConnectionHelper.ResolveConnectionString(builder.Configuration);
try
{
    var builderCs = new SqlConnectionStringBuilder(dbConnectionString);
    Console.WriteLine($"[DATABASE] Target DataSource: {builderCs.DataSource}, InitialCatalog: {builderCs.InitialCatalog}");
}
catch { }

var jwtSigningKey = Environment.GetEnvironmentVariable("JWT_SIGNING_KEY")
    ?? builder.Configuration["JWT_SIGNING_KEY"];
if (string.IsNullOrWhiteSpace(jwtSigningKey))
{
    throw new InvalidOperationException(
        "FATAL STARTUP ERROR: Environment variable 'JWT_SIGNING_KEY' is missing. " +
        "A cryptographically secure secret of at least 256 bits (32 characters) must be configured.");
}

var keyBytes = Encoding.UTF8.GetBytes(jwtSigningKey);
if (keyBytes.Length < 32)
{
    throw new InvalidOperationException(
        $"FATAL STARTUP ERROR: 'JWT_SIGNING_KEY' is {keyBytes.Length * 8} bits. " +
        "HS256 requires a minimum of 256 bits (at least 32 UTF-8 characters).");
}

// ============================================================================
// 2. Caching, Controllers & JSON Options with Global Permission Filter
// ============================================================================
builder.Services.AddMemoryCache();
builder.Services.AddHttpClient();
builder.Services.AddSingleton<ApiGetCacheFilter>();

// Enable Brotli & Gzip compression for all JSON API responses (cuts payload size by ~80-90%)
builder.Services.AddResponseCompression(options =>
{
    options.EnableForHttps = true;
    options.Providers.Add<BrotliCompressionProvider>();
    options.Providers.Add<GzipCompressionProvider>();
    options.MimeTypes = ResponseCompressionDefaults.MimeTypes.Concat(new[]
    {
        "application/json",
        "application/json; charset=utf-8"
    });
});
builder.Services.Configure<BrotliCompressionProviderOptions>(options =>
{
    options.Level = CompressionLevel.Fastest;
});
builder.Services.Configure<GzipCompressionProviderOptions>(options =>
{
    options.Level = CompressionLevel.Fastest;
});

builder.Services.AddControllers(options =>
{
    // Global convention-based authorization filter (runs FIRST)
    options.Filters.Add<PermissionAuthorizationFilter>();
    // Authorized GET response cache with automatic write invalidation (runs AFTER auth)
    options.Filters.AddService<ApiGetCacheFilter>();
})
.AddJsonOptions(options =>
{
    options.JsonSerializerOptions.PropertyNamingPolicy =
        System.Text.Json.JsonNamingPolicy.CamelCase;
    options.JsonSerializerOptions.DictionaryKeyPolicy =
        System.Text.Json.JsonNamingPolicy.CamelCase;
});

// ============================================================================
// 3. CORS Configuration (Strict Allowlist + AllowCredentials)
// ============================================================================
var rawCorsOrigins = builder.Configuration["CORS_ALLOWED_ORIGINS"];
var allowedOriginsList = new List<string>();

if (!string.IsNullOrWhiteSpace(rawCorsOrigins))
{
    var entries = rawCorsOrigins.Split(new[] { ',', ';' }, StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
    foreach (var entry in entries)
    {
        var normalized = entry.Trim().TrimEnd('/');
        if (!string.IsNullOrEmpty(normalized) && !allowedOriginsList.Contains(normalized, StringComparer.OrdinalIgnoreCase))
        {
            allowedOriginsList.Add(normalized);
        }
    }
}
else
{
    if (builder.Environment.IsProduction())
    {
        Console.ForegroundColor = ConsoleColor.Yellow;
        Console.WriteLine("⚠️ WARNING: 'CORS_ALLOWED_ORIGINS' environment variable is NOT set in Production! Cross-origin requests may be blocked.");
        Console.ResetColor();
    }
    // Hardcoded fallback origins if unset
    allowedOriginsList.Add("https://newtech-mms.netlify.app");
    allowedOriginsList.Add("https://newtech-mms.vercel.app");
}

if (builder.Environment.IsDevelopment())
{
    var devLocalOrigins = new[]
    {
        "http://localhost:3000",
        "http://localhost:5000",
        "http://localhost:8080",
        "http://localhost:5173",
        "http://127.0.0.1:3000",
        "http://127.0.0.1:5000",
        "http://127.0.0.1:8080"
    };
    foreach (var devOrigin in devLocalOrigins)
    {
        if (!allowedOriginsList.Contains(devOrigin, StringComparer.OrdinalIgnoreCase))
        {
            allowedOriginsList.Add(devOrigin);
        }
    }
}

builder.Services.AddCors(options =>
{
    options.AddPolicy("AllowFrontend", policy =>
    {
        policy.SetIsOriginAllowed(origin =>
        {
            if (string.IsNullOrWhiteSpace(origin)) return false;
            var cleanOrigin = origin.TrimEnd('/');
            if (allowedOriginsList.Contains(cleanOrigin, StringComparer.OrdinalIgnoreCase)) return true;
            if (Uri.TryCreate(origin, UriKind.Absolute, out var uri))
            {
                if (builder.Environment.IsDevelopment() &&
                    (uri.Host.Equals("localhost", StringComparison.OrdinalIgnoreCase) ||
                     uri.Host.Equals("127.0.0.1", StringComparison.OrdinalIgnoreCase)))
                {
                    return true;
                }

                if (uri.Host.EndsWith("vercel.app", StringComparison.OrdinalIgnoreCase) ||
                    uri.Host.EndsWith("netlify.app", StringComparison.OrdinalIgnoreCase))
                {
                    return true;
                }
            }
            return false;
        })
        .AllowAnyHeader()
        .AllowAnyMethod()
        .AllowCredentials();
    });
});

// ============================================================================
// 4. IP-Based Rate Limiting for Auth Endpoints (5 attempts/minute/IP in production)
// ============================================================================
builder.Services.AddRateLimiter(options =>
{
    options.RejectionStatusCode = StatusCodes.Status429TooManyRequests;
    options.AddPolicy("LoginRateLimit", httpContext =>
    {
        var clientIp = IpHelper.GetClientIp(httpContext);
        var permitLimit = builder.Environment.IsDevelopment() ? 30 : 5;

        return RateLimitPartition.GetFixedWindowLimiter(
            partitionKey: clientIp,
            factory: _ => new FixedWindowRateLimiterOptions
            {
                PermitLimit = permitLimit,
                Window = TimeSpan.FromMinutes(1),
                QueueProcessingOrder = QueueProcessingOrder.OldestFirst,
                QueueLimit = 0
            });
    });

    options.OnRejected = async (context, token) =>
    {
        context.HttpContext.Response.StatusCode = StatusCodes.Status429TooManyRequests;
        context.HttpContext.Response.ContentType = "application/json";
        var response = ApiResponse<string>.Fail("Too many login attempts. Please wait a minute and try again.");
        await context.HttpContext.Response.WriteAsJsonAsync(response, cancellationToken: token);
    };
});

// ============================================================================
// 5. JWT Authentication (HS256, ClockSkew = TimeSpan.Zero)
// ============================================================================
builder.Services.AddAuthentication(options =>
{
    options.DefaultAuthenticateScheme = JwtBearerDefaults.AuthenticationScheme;
    options.DefaultChallengeScheme = JwtBearerDefaults.AuthenticationScheme;
})
.AddJwtBearer(options =>
{
    options.RequireHttpsMetadata = !builder.Environment.IsDevelopment();
    options.SaveToken = true;
    options.TokenValidationParameters = new TokenValidationParameters
    {
        ValidateIssuerSigningKey = true,
        IssuerSigningKey = new SymmetricSecurityKey(keyBytes),
        ValidateIssuer = false,
        ValidateAudience = false,
        ValidateLifetime = true,
        ClockSkew = TimeSpan.Zero // Crucial: default 5 min skew is strictly disabled
    };
});

// ============================================================================
// 6. Global Authorization Policy & Option A Development Bypass
// ============================================================================
builder.Services.AddAuthorization(options =>
{
    // Global fallback policy: every endpoint requires authentication unless marked [AllowAnonymous]
    options.FallbackPolicy = new AuthorizationPolicyBuilder()
        .RequireAuthenticatedUser()
        .Build();

    // Reusable AdminOnly policy protecting user management and role endpoints
    options.AddPolicy("AdminOnly", policy =>
        policy.RequireAssertion(ctx =>
            string.Equals(ctx.User.FindFirst("isAdmin")?.Value, "true", StringComparison.OrdinalIgnoreCase)));
});

// Register Option A Development Bypass ONLY in Development environment
if (builder.Environment.IsDevelopment())
{
    builder.Services.AddSingleton<IAuthorizationHandler, AllowAnonymousInDevelopmentHandler>();
}

// ============================================================================
// 7. Dependency Injection - Repositories & Services
// ============================================================================
builder.Services.AddScoped<IAuthRepository, AuthRepository>();
builder.Services.AddScoped<IAuthService, AuthService>();

builder.Services.AddScoped<IRolePermissionRepository, RolePermissionRepository>();
builder.Services.AddScoped<IUserManagementRepository, UserManagementRepository>();
builder.Services.AddScoped<IPermissionCacheService, PermissionCacheService>();

builder.Services.AddScoped<IDashboardRepository, SqlDashboardRepository>();
builder.Services.AddScoped<IDashboardService, DashboardService>();
builder.Services.AddScoped<IProjectMasterRepository, ProjectMasterRepository>();
builder.Services.AddScoped<IProjectMasterService, ProjectMasterService>();
builder.Services.AddScoped<ILocationMasterRepository, LocationMasterRepository>();
builder.Services.AddScoped<ILocationMasterService, LocationMasterService>();
builder.Services.AddScoped<IStoreMasterRepository, StoreMasterRepository>();
builder.Services.AddScoped<IStoreMasterService, StoreMasterService>();
builder.Services.AddScoped<IOperatorMasterRepository, OperatorMasterRepository>();
builder.Services.AddScoped<IOperatorMasterService, OperatorMasterService>();
builder.Services.AddScoped<IOperationMasterRepository, OperationMasterRepository>();
builder.Services.AddScoped<IOperationMasterService, OperationMasterService>();
builder.Services.AddScoped<IDepartmentMasterRepository, DepartmentMasterRepository>();
builder.Services.AddScoped<IDepartmentMasterService, DepartmentMasterService>();
builder.Services.AddScoped<ISubDepartmentMasterRepository, SubDepartmentMasterRepository>();
builder.Services.AddScoped<ISubDepartmentMasterService, SubDepartmentMasterService>();
builder.Services.AddScoped<IHeadMasterRepository, HeadMasterRepository>();
builder.Services.AddScoped<IHeadMasterService, HeadMasterService>();
builder.Services.AddScoped<IBookMasterRepository, BookMasterRepository>();
builder.Services.AddScoped<IBookMasterService, BookMasterService>();
builder.Services.AddScoped<INonStockableItemRepository, NonStockableItemRepository>();
builder.Services.AddScoped<INonStockableItemService, NonStockableItemService>();
builder.Services.AddScoped<IChargesMasterRepository, ChargesMasterRepository>();
builder.Services.AddScoped<IChargesMasterService, ChargesMasterService>();
builder.Services.AddScoped<IFabricSizeMasterRepository, FabricSizeMasterRepository>();
builder.Services.AddScoped<IFabricSizeMasterService, FabricSizeMasterService>();
builder.Services.AddScoped<IMakersMasterRepository, MakersMasterRepository>();
builder.Services.AddScoped<IMakersMasterService, MakersMasterService>();
builder.Services.AddScoped<ICapitalConsumableMasterRepository, CapitalConsumableMasterRepository>();
builder.Services.AddScoped<ICapitalConsumableMasterService, CapitalConsumableMasterService>();
builder.Services.AddScoped<IGradeMasterRepository, GradeMasterRepository>();
builder.Services.AddScoped<IGradeMasterService, GradeMasterService>();
builder.Services.AddScoped<IMainGroupMasterRepository, MainGroupMasterRepository>();
builder.Services.AddScoped<IMainGroupMasterService, MainGroupMasterService>();
builder.Services.AddScoped<IGroupMasterRepository, GroupMasterRepository>();
builder.Services.AddScoped<IGroupMasterService, GroupMasterService>();
builder.Services.AddScoped<IGroupMasterDefinitionRepository, GroupMasterDefinitionRepository>();
builder.Services.AddScoped<IGroupMasterDefinitionService, GroupMasterDefinitionService>();
builder.Services.AddScoped<IBomRepository, BomRepository>();
builder.Services.AddScoped<IBomService, BomService>();
builder.Services.AddScoped<IBomFollowupRepository, BomFollowupRepository>();
builder.Services.AddScoped<IBomFollowupService, BomFollowupService>();
builder.Services.AddScoped<IPurchaseOrderRepository, PurchaseOrderRepository>();
builder.Services.AddScoped<IPurchaseOrderService, PurchaseOrderService>();
builder.Services.AddScoped<IPurchaseOrderApprovalRepository, PurchaseOrderApprovalRepository>();
builder.Services.AddScoped<IPurchaseOrderApprovalService, PurchaseOrderApprovalService>();
builder.Services.AddScoped<IPurchaseOrderAdvanceRepository, PurchaseOrderAdvanceRepository>();
builder.Services.AddScoped<IPurchaseOrderAdvanceService, PurchaseOrderAdvanceService>();
builder.Services.AddScoped<ISalesOrderRepository, SalesOrderRepository>();
builder.Services.AddScoped<ISalesOrderService, SalesOrderService>();
builder.Services.AddScoped<ISalesOrderApprovalRepository, SalesOrderApprovalRepository>();
builder.Services.AddScoped<ISalesOrderApprovalService, SalesOrderApprovalService>();
builder.Services.AddScoped<IIndentRepository, IndentRepository>();
builder.Services.AddScoped<IIndentService, IndentService>();
builder.Services.AddScoped<IIndentApprovalRepository, IndentApprovalRepository>();
builder.Services.AddScoped<IIndentApprovalService, IndentApprovalService>();
builder.Services.AddScoped<IStockTransferRepository, StockTransferRepository>();
builder.Services.AddScoped<IStockTransferService, StockTransferService>();
builder.Services.AddScoped<IIssueManagerRepository, IssueManagerRepository>();
builder.Services.AddScoped<IIssueManagerService, IssueManagerService>();
builder.Services.AddScoped<IMaterialReturnRepository, MaterialReturnRepository>();
builder.Services.AddScoped<IMaterialReturnService, MaterialReturnService>();
builder.Services.AddScoped<IAiService, AiService>();
builder.Services.AddScoped<IGateEntryRepository, GateEntryRepository>();
builder.Services.AddScoped<IGateEntryService, GateEntryService>();
builder.Services.AddScoped<IMaterialReceiptRepository, MaterialReceiptRepository>();
builder.Services.AddScoped<IMaterialReceiptService, MaterialReceiptService>();

var app = builder.Build();

// ============================================================================
// 7.5 Consolidated One-Time Client Provisioning (CLI Flag or Environment Variable)
// ============================================================================
if (await HandleAdminProvisioningAsync(args, app.Services, app.Configuration, app.Logger))
{
    return;
}

// ============================================================================
// 8. Production Startup Guard & Development Warning Logging
// ============================================================================
if (app.Environment.IsProduction())
{
    // Fail-fast guard: ensure bypass handler is NEVER registered in production
    var handlers = app.Services.GetServices<IAuthorizationHandler>();
    if (handlers.Any(h => h is AllowAnonymousInDevelopmentHandler))
    {
        throw new InvalidOperationException(
            "FATAL SECURITY FAILURE: AllowAnonymousInDevelopmentHandler is registered in a PRODUCTION environment! " +
            "Refusing to start.");
    }
}
else if (app.Environment.IsDevelopment())
{
    var logger = app.Services.GetRequiredService<ILogger<Program>>();
    logger.LogWarning("*******************************************************************************");
    logger.LogWarning("⚠️  AUTH BYPASS ACTIVE — DEVELOPMENT ONLY — DO NOT DEPLOY THIS BUILD.  ⚠️");
    logger.LogWarning("*******************************************************************************");
}

// ============================================================================
// 8.5 Automated Security Guard: Reject Unauthorized [AllowAnonymous] Controllers
// ============================================================================
ValidateNoUnauthorizedAnonymousEndpoints();

// ============================================================================
// 9. HTTP Request Pipeline
// ============================================================================
app.UseMiddleware<ExceptionMiddleware>();
app.UseResponseCompression();

if (!app.Environment.IsDevelopment())
{
    app.UseHttpsRedirection();
    app.UseHsts();
}

app.UseRouting();
app.UseCors("AllowFrontend"); // Placed after UseRouting so named policy applies to routed endpoints
app.UseRateLimiter();
app.UseAuthentication();
app.UseAuthorization();

app.MapControllers();

// Warm up SQL Server connection pool asynchronously on startup so the first user request is instant
app.Lifetime.ApplicationStarted.Register(() =>
{
    _ = Task.Run(async () =>
    {
        try
        {
            using var conn = new SqlConnection(dbConnectionString);
            await conn.OpenAsync();
            using var cmd = conn.CreateCommand();
            cmd.CommandText = "SELECT 1";
            await cmd.ExecuteScalarAsync();
        }
        catch { /* Non-fatal warm-up */ }
    });
});

app.MapGet("/api/health", async (IConfiguration config, ILogger<Program> logger) =>
{
    var connStr = DbConnectionHelper.ResolveConnectionString(config);
    try
    {
        using var conn = new SqlConnection(connStr);
        await conn.OpenAsync();
        using var cmd = conn.CreateCommand();
        cmd.CommandText = "SELECT 1";
        await cmd.ExecuteScalarAsync();
        return Results.Ok(new { status = "Healthy" });
    }
    catch (Exception ex)
    {
        logger.LogError(ex, "Health check failed: database reachability check failed.");
        return Results.Json(new { status = "Unhealthy" }, statusCode: StatusCodes.Status503ServiceUnavailable);
    }
}).AllowAnonymous();

app.Run();

static async Task<bool> HandleAdminProvisioningAsync(string[] args, IServiceProvider services, IConfiguration configuration, ILogger logger)
{
    string? adminUsername = null;
    string? adminEmail = null;
    string? adminPassword = null;
    bool isCliCommand = false;

    // Check CLI argument: --provision-client or --provision-admin <username> <email> <password>
    for (int i = 0; i < args.Length; i++)
    {
        if (args[i] == "--provision-client" || args[i] == "--provision-admin")
        {
            var flag = args[i];
            isCliCommand = true;
            if (i + 3 < args.Length)
            {
                adminUsername = args[i + 1];
                adminEmail = args[i + 2];
                adminPassword = args[i + 3];
            }
            else
            {
                Console.ForegroundColor = ConsoleColor.Red;
                Console.WriteLine($"Error: {flag} requires 3 arguments: <username> <email> <password>");
                Console.ResetColor();
                return true; // Stop execution
            }
            break;
        }
    }

    // Check environment variable fallback
    if (string.IsNullOrWhiteSpace(adminPassword))
    {
        adminPassword = Environment.GetEnvironmentVariable("INITIAL_ADMIN_PASSWORD");
        if (!string.IsNullOrWhiteSpace(adminPassword))
        {
            adminUsername = Environment.GetEnvironmentVariable("INITIAL_ADMIN_USERNAME") ?? "admin";
            adminEmail = Environment.GetEnvironmentVariable("INITIAL_ADMIN_EMAIL") ?? "admin@newtechmms.com";
        }
    }

    if (string.IsNullOrWhiteSpace(adminPassword))
    {
        return false; // No provisioning requested, continue regular startup
    }

    // Validate password complexity
    if (adminPassword.Length < 10 || long.TryParse(adminPassword, out _))
    {
        const string errorMsg = "Provisioning error: Password must be at least 10 characters long and cannot be purely numeric.";
        if (isCliCommand)
        {
            Console.ForegroundColor = ConsoleColor.Red;
            Console.WriteLine(errorMsg);
            Console.ResetColor();
        }
        else
        {
            logger.LogError(errorMsg);
        }
        return isCliCommand;
    }

    try
    {
        var connectionString = DbConnectionHelper.ResolveConnectionString(configuration);

        // ====================================================================
        // Step 1: Run 001_CreateAuthTables.sql (if not applied)
        // Step 2: Run 002_CreateRolePermissionTables.sql (Phase 1)
        // Step 3: Seed Actions & Modules
        // ====================================================================
        await RunDatabaseMigrationsAsync(connectionString, isCliCommand, logger);

        // ====================================================================
        // Step 4: Create or Update Initial Admin User
        // ====================================================================
        using var scope = services.CreateScope();
        var authRepo = scope.ServiceProvider.GetRequiredService<IAuthRepository>();

        var existing = await authRepo.GetUserByUsernameAsync(adminUsername!);
        if (!isCliCommand && existing != null && existing.IsActive && existing.PasswordHash != "LOCKED_PENDING_PROVISIONING")
        {
            var existsMsg = $"Admin user '{adminUsername}' already exists and is active. Skipping provisioning.";
            logger.LogInformation(existsMsg);
            return false;
        }

        var hash = BCrypt.Net.BCrypt.HashPassword(adminPassword, workFactor: 11);
        int userId;

        if (existing != null)
        {
            existing.PasswordHash = hash;
            existing.IsActive = true;
            existing.IsAdmin = true;
            existing.RoleId = null; // Admins bypass permission system, RoleId is null
            existing.MustChangePassword = false;
            existing.FailedLoginCount = 0;
            existing.LockedUntil = null;
            await authRepo.UpdateUserAsync(existing);
            await authRepo.UpdatePasswordAsync(existing.UserId, hash);
            userId = existing.UserId;
        }
        else
        {
            var newUser = new User
            {
                Username = adminUsername!,
                Email = adminEmail ?? $"{adminUsername}@newtechmms.com",
                PasswordHash = hash,
                IsActive = true,
                IsAdmin = true,
                RoleId = null,
                MustChangePassword = false,
                CreatedAt = DateTime.UtcNow
            };
            userId = await authRepo.CreateUserAsync(newUser);
        }

        await authRepo.WriteAuditLogAsync(new AuthAuditLog
        {
            UserId = userId,
            EventType = "AdminProvisioned",
            Success = true,
            Detail = $"Initial admin user '{adminUsername}' provisioned via {(isCliCommand ? "CLI command" : "environment variable")}.",
            Timestamp = DateTime.UtcNow
        });

        var successMsg = $"Admin user '{adminUsername}' successfully provisioned with MustChangePassword = false, IsAdmin = true, RoleId = NULL.";
        if (isCliCommand)
        {
            Console.ForegroundColor = ConsoleColor.Green;
            Console.WriteLine($"✔ {successMsg}");
            Console.ResetColor();
        }
        else
        {
            logger.LogInformation(successMsg);
        }
    }
    catch (Exception ex)
    {
        var failMsg = $"Failed to provision admin and database: {ex.Message}";
        if (isCliCommand)
        {
            Console.ForegroundColor = ConsoleColor.Red;
            Console.WriteLine(failMsg);
            Console.ResetColor();
        }
        else
        {
            logger.LogError(ex, failMsg);
        }
    }

    return isCliCommand;
}

static async Task RunDatabaseMigrationsAsync(string connectionString, bool isCli, ILogger logger)
{
    // Search possible locations for Scripts directory
    var candidates = new[]
    {
        Path.Combine(AppContext.BaseDirectory, "Scripts"),
        Path.Combine(Directory.GetCurrentDirectory(), "Scripts"),
        Path.Combine(Directory.GetCurrentDirectory(), "backend", "Scripts")
    };

    var scriptsDir = candidates.FirstOrDefault(Directory.Exists);
    if (scriptsDir == null)
    {
        throw new DirectoryNotFoundException("Scripts directory could not be located in application base or working directories.");
    }

    var migrationFiles = new[]
    {
        "001_CreateAuthTables.sql",
        "002_CreateRolePermissionTables.sql"
    };

    using var connection = new SqlConnection(connectionString);
    await connection.OpenAsync();

    foreach (var file in migrationFiles)
    {
        var filePath = Path.Combine(scriptsDir, file);
        if (!File.Exists(filePath))
        {
            throw new FileNotFoundException($"Migration script '{file}' not found at path '{filePath}'.");
        }

        var scriptContent = await File.ReadAllTextAsync(filePath);
        // Split on SQL Server GO batches
        var batches = Regex.Split(scriptContent, @"^\s*GO\s*$", RegexOptions.Multiline | RegexOptions.IgnoreCase);

        foreach (var rawBatch in batches)
        {
            var batch = rawBatch.Trim();
            if (string.IsNullOrWhiteSpace(batch)) continue;

            using var cmd = connection.CreateCommand();
            cmd.CommandText = batch;
            cmd.CommandTimeout = 60;
            await cmd.ExecuteNonQueryAsync();
        }

        var msg = $"Migration script '{file}' executed successfully.";
        if (isCli)
        {
            Console.ForegroundColor = ConsoleColor.Green;
            Console.WriteLine($"✔ {msg}");
            Console.ResetColor();
        }
        else
        {
            logger.LogInformation(msg);
        }
    }

    // Confirm modules and actions seeded
    using (var verifyCmd = connection.CreateCommand())
    {
        verifyCmd.CommandText = "SELECT COUNT(*) FROM Modules; SELECT COUNT(*) FROM Actions;";
        using var reader = await verifyCmd.ExecuteReaderAsync();
        int moduleCount = 0;
        int actionCount = 0;
        if (await reader.ReadAsync()) moduleCount = reader.GetInt32(0);
        if (await reader.NextResultAsync() && await reader.ReadAsync()) actionCount = reader.GetInt32(0);

        var seedMsg = $"Database seed confirmed: {moduleCount} Modules, {actionCount} Actions active in system.";
        if (isCli)
        {
            Console.ForegroundColor = ConsoleColor.Green;
            Console.WriteLine($"✔ {seedMsg}");
            Console.ResetColor();
        }
        else
        {
            logger.LogInformation(seedMsg);
        }
    }
}

static void ValidateNoUnauthorizedAnonymousEndpoints()
{
    var controllerTypes = typeof(Program).Assembly.GetTypes()
        .Where(t => typeof(Microsoft.AspNetCore.Mvc.ControllerBase).IsAssignableFrom(t) && !t.IsAbstract);

    foreach (var controller in controllerTypes)
    {
        if (controller.Name == "AuthController")
        {
            continue;
        }

        // Check if controller class has [AllowAnonymous]
        if (controller.GetCustomAttributes(typeof(AllowAnonymousAttribute), inherit: true).Any())
        {
            throw new InvalidOperationException(
                $"FATAL SECURITY FAILURE: Controller '{controller.FullName}' is marked with [AllowAnonymous]. " +
                "Only AuthController is permitted to contain anonymous endpoints.");
        }

        // Check if any action on the controller has [AllowAnonymous]
        var actions = controller.GetMethods(System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.Public | System.Reflection.BindingFlags.DeclaredOnly);
        foreach (var action in actions)
        {
            if (action.GetCustomAttributes(typeof(AllowAnonymousAttribute), inherit: true).Any())
            {
                throw new InvalidOperationException(
                    $"FATAL SECURITY FAILURE: Action '{action.Name}' on controller '{controller.FullName}' is marked with [AllowAnonymous]. " +
                    "Only AuthController is permitted to contain anonymous endpoints.");
            }
        }
    }
}


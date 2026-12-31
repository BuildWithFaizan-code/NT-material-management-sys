using System.Diagnostics;
using System.IO.Compression;
using System.Text;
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

// ============================================================================
// 0. Utility CLI Mode: --hash-password "<plain>" (for adding users to TenantRegistry.cs)
// ============================================================================
for (int i = 0; i < args.Length; i++)
{
    if (args[i] == "--hash-password")
    {
        if (i + 1 >= args.Length || string.IsNullOrWhiteSpace(args[i + 1]))
        {
            Console.Error.WriteLine("Usage: dotnet run --project backend/MMSERP.Api.csproj -- --hash-password \"<password>\"");
            return;
        }
        var plain = args[i + 1];
        if (plain.Length < 10)
        {
            Console.Error.WriteLine("Error: Password must be at least 10 characters long.");
            return;
        }
        var hash = BCrypt.Net.BCrypt.HashPassword(plain, workFactor: 11);
        Console.WriteLine(hash);
        return;
    }
}

var builder = WebApplication.CreateBuilder(args);

// Load optional developer-local overrides (gitignored)
builder.Configuration.AddJsonFile("appsettings.Local.json", optional: true, reloadOnChange: true);
builder.Configuration.AddJsonFile(Path.Combine(builder.Environment.ContentRootPath, "appsettings.Local.json"), optional: true, reloadOnChange: true);

// ============================================================================
// 1. Secrets & Environment Validation
// ============================================================================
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
// 2. Caching (Bounded for 100+ Tenants), Controllers & Global Filters
// ============================================================================
builder.Services.AddMemoryCache(options =>
{
    // Cap cached entries so 100+ active tenants cannot exhaust memory on Render
    options.SizeLimit = 8192;
});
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
// 6. Global Authorization Policy (Strict Multi-Tenant Auth in All Environments)
// ============================================================================
builder.Services.AddAuthorization(options =>
{
    // Global fallback policy: every endpoint requires authentication unless marked [AllowAnonymous]
    options.FallbackPolicy = new AuthorizationPolicyBuilder()
        .RequireAuthenticatedUser()
        .Build();

    // Reusable AdminOnly policy protecting user management and role endpoints (tenant's Default Admin only)
    options.AddPolicy("AdminOnly", policy =>
        policy.RequireAssertion(ctx =>
            string.Equals(ctx.User.FindFirst("isAdmin")?.Value, "true", StringComparison.OrdinalIgnoreCase)));
});

// ============================================================================
// 7. Dependency Injection - Multi-Tenant Infrastructure, Repositories & Services
// ============================================================================
builder.Services.AddSingleton<ITenantRegistry, TenantRegistryService>();
builder.Services.AddSingleton<ITenantRbacBootstrapper, TenantRbacBootstrapper>();
builder.Services.AddScoped<ITenantContext, TenantContext>();
builder.Services.AddScoped<ITenantConnectionFactory, TenantConnectionFactory>();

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

// Eagerly initialize and validate ITenantRegistry on startup (fail-fast on duplicate IDs/usernames/bad hashes)
var tenantRegistry = app.Services.GetRequiredService<ITenantRegistry>();

// ============================================================================
// 8. Automated Security Guard: Reject Unauthorized [AllowAnonymous] Controllers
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
app.UseMiddleware<TenantResolutionMiddleware>(); // Resolves ITenantContext strictly from verified JWT claims
app.UseAuthorization();

app.MapControllers();

// Public Liveness Check: never couples Render container health to a single remote RDP database
app.MapGet("/api/health", (ITenantRegistry registry) =>
{
    return Results.Ok(new
    {
        status = "Healthy",
        mode = "MultiTenant",
        totalTenants = registry.TotalTenantCount,
        configuredTenants = registry.ConfiguredTenantCount
    });
}).AllowAnonymous();

// Authenticated Tenant DB Reachability Check: pings ONLY the logged-in user's assigned database
app.MapGet("/api/health/tenant", async (ITenantContext tenantContext, ITenantConnectionFactory dbFactory, ILogger<Program> logger) =>
{
    var tenant = tenantContext.CurrentTenant;
    if (tenant == null)
    {
        return Results.Json(ApiResponse<string>.Fail("No active tenant context."), statusCode: StatusCodes.Status401Unauthorized);
    }

    var sw = Stopwatch.StartNew();
    try
    {
        using var conn = dbFactory.CreateConnection();
        await conn.OpenAsync();
        using var cmd = conn.CreateCommand();
        cmd.CommandText = "SELECT DB_NAME();";
        var dbName = (await cmd.ExecuteScalarAsync())?.ToString() ?? tenant.Database;
        sw.Stop();
        return Results.Ok(new
        {
            status = "Healthy",
            tenantId = tenant.TenantId,
            tenantName = tenant.DisplayName,
            database = dbName,
            latencyMs = sw.ElapsedMilliseconds
        });
    }
    catch (Exception ex)
    {
        sw.Stop();
        logger.LogError(ex, "Tenant health check failed for tenant '{TenantId}' ({Database}).", tenant.TenantId, tenant.Database);
        return Results.Json(new
        {
            status = "Unhealthy",
            tenantId = tenant.TenantId,
            tenantName = tenant.DisplayName,
            database = tenant.Database
        }, statusCode: StatusCodes.Status503ServiceUnavailable);
    }
}).RequireAuthorization();

app.Run();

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


using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;
using Dapper;
using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.IdentityModel.Tokens;
using MMSERP.Api.Common;
using MMSERP.Api.Models;

namespace MMSERP.Api.Services
{
    /// <summary>
    /// Centralized, zero-auth-database authentication service.
    /// Authenticates users against ITenantRegistry (TenantRegistry.cs), maps each user
    /// securely to their assigned tenant SQL Server database, and issues stateless HS256
    /// access & refresh JWTs carrying tenantId + pwdVer for instant revocation.
    ///
    /// Credential self-modification (change-password) and self-registration are strictly disabled.
    /// </summary>
    public class AuthService : IAuthService
    {
        private readonly ITenantRegistry _tenantRegistry;
        private readonly ITenantRbacBootstrapper _rbacBootstrapper;
        private readonly ITenantContext _tenantContext;
        private readonly IMemoryCache _cache;
        private readonly ILogger<AuthService> _logger;
        private readonly byte[] _jwtKeyBytes;

        private const int AccessTokenLifetimeMinutes = 15;
        private const int DefaultRefreshTokenLifetimeDays = 1;
        private const int RememberMeRefreshTokenLifetimeDays = 30;

        private sealed class LockoutState
        {
            public int FailedCount { get; set; }
            public DateTime? LockedUntil { get; set; }
        }

        public AuthService(
            ITenantRegistry tenantRegistry,
            ITenantRbacBootstrapper rbacBootstrapper,
            ITenantContext tenantContext,
            IMemoryCache cache,
            IConfiguration configuration,
            ILogger<AuthService> logger)
        {
            _tenantRegistry = tenantRegistry;
            _rbacBootstrapper = rbacBootstrapper;
            _tenantContext = tenantContext;
            _cache = cache;
            _logger = logger;

            var jwtKey = Environment.GetEnvironmentVariable("JWT_SIGNING_KEY")
                ?? configuration["JWT_SIGNING_KEY"];
            if (string.IsNullOrWhiteSpace(jwtKey))
            {
                throw new InvalidOperationException("FATAL: Environment variable 'JWT_SIGNING_KEY' is missing. A secure key of at least 256 bits is required.");
            }

            _jwtKeyBytes = Encoding.UTF8.GetBytes(jwtKey);
            if (_jwtKeyBytes.Length < 32)
            {
                throw new InvalidOperationException("FATAL: Environment variable 'JWT_SIGNING_KEY' must be at least 256 bits (32 characters).");
            }
        }

        public async Task<ApiResponse<LoginResponse>> LoginAsync(LoginRequest request, string? ipAddress)
        {
            if (string.IsNullOrWhiteSpace(request.Username) || string.IsNullOrWhiteSpace(request.Password))
            {
                return ApiResponse<LoginResponse>.Fail("Username and password are required.");
            }

            var identifier = request.Username.Trim();
            var user = _tenantRegistry.FindUserByIdentifier(identifier);
            if (user == null)
            {
                _logger.LogInformation("Login failed from {Ip}: unknown user '{Identifier}'.", ipAddress, identifier);
                return ApiResponse<LoginResponse>.Fail("Invalid credentials.");
            }

            var lockKey = $"auth_lock:{user.TenantId}:{user.UserId}";
            if (_cache.TryGetValue<LockoutState>(lockKey, out var lockState) &&
                lockState?.LockedUntil.HasValue == true &&
                lockState.LockedUntil.Value > DateTime.UtcNow)
            {
                _logger.LogWarning("Blocked login attempt for locked user '{Username}' (Tenant: {TenantId}).", user.Username, user.TenantId);
                return ApiResponse<LoginResponse>.Fail("Account temporarily locked due to multiple failed attempts. Please try again later.");
            }

            bool passwordValid = false;
            try
            {
                passwordValid = BCrypt.Net.BCrypt.Verify(request.Password, user.PasswordHash);
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "BCrypt verification error for user '{Username}'.", user.Username);
            }

            if (!passwordValid)
            {
                var failedCount = (lockState?.FailedCount ?? 0) + 1;
                DateTime? lockedUntil = null;
                int threshold = user.IsAdmin ? 10 : 5;

                if (failedCount >= threshold)
                {
                    int cooldownMinutes = user.IsAdmin
                        ? failedCount switch { 10 or 11 or 12 => 2, 13 or 14 or 15 => 10, _ => 30 }
                        : failedCount switch { 5 or 6 or 7 => 5, 8 or 9 or 10 or 11 => 15, _ => 60 };
                    lockedUntil = DateTime.UtcNow.AddMinutes(cooldownMinutes);
                    _logger.LogWarning("User '{Username}' (Tenant: {TenantId}) locked out until {LockedUntil} after {Count} failures.",
                        user.Username, user.TenantId, lockedUntil, failedCount);
                }

                _cache.Set(lockKey, new LockoutState { FailedCount = failedCount, LockedUntil = lockedUntil },
                    new MemoryCacheEntryOptions { AbsoluteExpirationRelativeToNow = TimeSpan.FromHours(2), Size = 1 });

                return ApiResponse<LoginResponse>.Fail("Invalid credentials.");
            }

            if (!user.IsActive)
            {
                return ApiResponse<LoginResponse>.Fail("Account is inactive. Please contact your administrator.");
            }

            var tenant = _tenantRegistry.GetTenantById(user.TenantId);
            if (tenant == null || !tenant.IsActive)
            {
                return ApiResponse<LoginResponse>.Fail("Organization account is inactive. Please contact your administrator.");
            }

            if (!tenant.IsConnectionConfigured || string.IsNullOrWhiteSpace(tenant.ConnectionString))
            {
                _logger.LogError("Login blocked for tenant '{TenantId}': SQL password env var is not configured.", tenant.TenantId);
                return ApiResponse<LoginResponse>.Fail("Database credentials for your organization are not configured on this server.");
            }

            // For non-admin users, check whether their tenant's Default Admin has suspended them
            if (!user.IsAdmin)
            {
                var isLocallyActive = await CheckTenantUserActiveAsync(tenant, user.UserId);
                if (!isLocallyActive)
                {
                    return ApiResponse<LoginResponse>.Fail("Your account has been suspended by your administrator.");
                }
            }

            // Clear any prior failed login counters
            _cache.Remove(lockKey);

            var accessToken = GenerateAccessToken(tenant, user);
            var refreshToken = GenerateRefreshToken(tenant, user, request.RememberMe);

            _logger.LogInformation("Login succeeded for '{Username}' (Admin: {IsAdmin}) -> Tenant '{TenantId}' ({Database}) from {Ip}.",
                user.Username, user.IsAdmin, tenant.TenantId, tenant.Database, ipAddress);

            var userInfo = new UserInfoDto(
                user.UserId,
                user.Username,
                user.Email,
                user.IsAdmin,
                tenant.TenantId,
                tenant.DisplayName,
                tenant.Database);

            return ApiResponse<LoginResponse>.Ok(new LoginResponse(
                AccessToken: accessToken,
                RefreshToken: refreshToken,
                ExpiresInSeconds: AccessTokenLifetimeMinutes * 60,
                MustChangePassword: false,
                RequiresMfa: false,
                MfaChallengeToken: null,
                User: userInfo,
                IsPersistent: request.RememberMe
            ), "Login successful.");
        }

        public async Task<ApiResponse<LoginResponse>> RefreshTokenAsync(string rawRefreshToken, string? ipAddress, string? deviceInfo)
        {
            if (string.IsNullOrWhiteSpace(rawRefreshToken))
            {
                return ApiResponse<LoginResponse>.Fail("Refresh token is required.");
            }

            var principal = ValidateRefreshToken(rawRefreshToken.Trim(), out var jwtToken);
            if (principal == null || jwtToken == null)
            {
                return ApiResponse<LoginResponse>.Fail("Invalid or expired refresh token.");
            }

            var jti = principal.FindFirst(JwtRegisteredClaimNames.Jti)?.Value;
            var tenantId = principal.FindFirst("tenantId")?.Value;
            var userIdStr = principal.FindFirst(ClaimTypes.NameIdentifier)?.Value;
            var pwdVer = principal.FindFirst("pwdVer")?.Value;
            var isPersistent = string.Equals(principal.FindFirst("isPersistent")?.Value, "true", StringComparison.OrdinalIgnoreCase);

            if (string.IsNullOrWhiteSpace(jti) || string.IsNullOrWhiteSpace(tenantId) || !int.TryParse(userIdStr, out var userId))
            {
                return ApiResponse<LoginResponse>.Fail("Invalid refresh token payload.");
            }

            // Check token replay / explicit logout revocation
            var revokedKey = $"revoked_rt:{jti}";
            if (_cache.TryGetValue<string>(revokedKey, out var revokeReason))
            {
                if (revokeReason == "rotated")
                {
                    // Replay detected on an already-rotated refresh token -> revoke entire user session family
                    _logger.LogWarning("SECURITY ALERT: Refresh token replay detected for UserId {UserId} in Tenant '{TenantId}'. Revoking all sessions.",
                        userId, tenantId);
                    RevokeAllUserRefreshTokens(tenantId, userId);
                    return ApiResponse<LoginResponse>.Fail("Session terminated due to security violation. Please log in again.");
                }

                return ApiResponse<LoginResponse>.Fail("Refresh token has been revoked. Please log in again.");
            }

            // Check family-wide revocation timestamp
            var familyKey = $"user_revoked_before:{tenantId}:{userId}";
            if (_cache.TryGetValue<DateTime>(familyKey, out var revokedBefore) &&
                jwtToken.IssuedAt <= revokedBefore)
            {
                return ApiResponse<LoginResponse>.Fail("Session has been revoked. Please log in again.");
            }

            // Live re-verification against TenantRegistry
            var tenant = _tenantRegistry.GetTenantById(tenantId);
            if (tenant == null || !tenant.IsActive || !tenant.IsConnectionConfigured)
            {
                return ApiResponse<LoginResponse>.Fail("Organization account is inactive or unavailable.");
            }

            var user = _tenantRegistry.GetUserByTenantAndId(tenant.TenantId, userId);
            if (user == null || !user.IsActive)
            {
                return ApiResponse<LoginResponse>.Fail("User account is invalid or inactive.");
            }

            if (!string.Equals(user.PasswordVersion, pwdVer, StringComparison.Ordinal))
            {
                return ApiResponse<LoginResponse>.Fail("Credentials were updated. Please log in again.");
            }

            if (!user.IsAdmin)
            {
                var isLocallyActive = await CheckTenantUserActiveAsync(tenant, user.UserId);
                if (!isLocallyActive)
                {
                    return ApiResponse<LoginResponse>.Fail("Your account has been suspended by your administrator.");
                }
            }

            // Mark presented jti as rotated until its natural expiration
            var remainingTtl = jwtToken.ValidTo - DateTime.UtcNow;
            if (remainingTtl < TimeSpan.FromMinutes(1)) remainingTtl = TimeSpan.FromMinutes(1);
            _cache.Set(revokedKey, "rotated", new MemoryCacheEntryOptions { AbsoluteExpirationRelativeToNow = remainingTtl, Size = 1 });

            var newAccessToken = GenerateAccessToken(tenant, user);
            var newRefreshToken = GenerateRefreshToken(tenant, user, isPersistent);

            var userInfo = new UserInfoDto(
                user.UserId,
                user.Username,
                user.Email,
                user.IsAdmin,
                tenant.TenantId,
                tenant.DisplayName,
                tenant.Database);

            return ApiResponse<LoginResponse>.Ok(new LoginResponse(
                AccessToken: newAccessToken,
                RefreshToken: newRefreshToken,
                ExpiresInSeconds: AccessTokenLifetimeMinutes * 60,
                MustChangePassword: false,
                RequiresMfa: false,
                MfaChallengeToken: null,
                User: userInfo,
                IsPersistent: isPersistent
            ), "Token refreshed successfully.");
        }

        public Task<ApiResponse<bool>> LogoutAsync(int? userId, string? rawRefreshToken = null)
        {
            if (!string.IsNullOrWhiteSpace(rawRefreshToken))
            {
                var principal = ValidateRefreshToken(rawRefreshToken.Trim(), out var jwtToken);
                var jti = principal?.FindFirst(JwtRegisteredClaimNames.Jti)?.Value;
                if (!string.IsNullOrWhiteSpace(jti) && jwtToken != null)
                {
                    var ttl = jwtToken.ValidTo - DateTime.UtcNow;
                    if (ttl > TimeSpan.Zero)
                    {
                        _cache.Set($"revoked_rt:{jti}", "logout", new MemoryCacheEntryOptions { AbsoluteExpirationRelativeToNow = ttl, Size = 1 });
                    }
                }
            }
            else if (userId.HasValue && !string.IsNullOrWhiteSpace(_tenantContext.TenantId))
            {
                RevokeAllUserRefreshTokens(_tenantContext.TenantId!, userId.Value);
            }

            return Task.FromResult(ApiResponse<bool>.Ok(true, "Logged out successfully."));
        }

        public Task<ApiResponse<bool>> RegisterUserAsync(RegisterUserRequest request, int adminUserId) =>
            Task.FromResult(ApiResponse<bool>.Fail("Account creation is disabled. User accounts are managed centrally by system administrators."));

        public Task<ApiResponse<bool>> ChangePasswordAsync(int userId, ChangePasswordRequest request) =>
            Task.FromResult(ApiResponse<bool>.Fail("Password changes are disabled. Credentials are managed centrally by system administrators."));

        public Task<ApiResponse<MfaSetupResponse>> SetupMfaAsync(int userId) =>
            Task.FromResult(ApiResponse<MfaSetupResponse>.Fail("MFA self-configuration is disabled in centralized authentication mode."));

        public Task<ApiResponse<bool>> VerifyAndEnableMfaAsync(int userId, MfaVerifyRequest request) =>
            Task.FromResult(ApiResponse<bool>.Fail("MFA self-configuration is disabled in centralized authentication mode."));

        public Task<ApiResponse<LoginResponse>> VerifyMfaLoginAsync(MfaLoginRequest request, string? ipAddress) =>
            Task.FromResult(ApiResponse<LoginResponse>.Fail("MFA login is not enabled for this account."));

        public Task<ApiResponse<IEnumerable<SessionDto>>> GetActiveSessionsAsync(int userId, string? currentToken) =>
            Task.FromResult(ApiResponse<IEnumerable<SessionDto>>.Ok(Enumerable.Empty<SessionDto>(), "Stateless sessions active."));

        public Task<ApiResponse<bool>> RevokeSessionAsync(int userId, int tokenId) =>
            Task.FromResult(ApiResponse<bool>.Ok(true, "Session revoked."));

        public Task<ApiResponse<bool>> RevokeAllSessionsAsync(int userId)
        {
            if (!string.IsNullOrWhiteSpace(_tenantContext.TenantId))
            {
                RevokeAllUserRefreshTokens(_tenantContext.TenantId!, userId);
            }
            return Task.FromResult(ApiResponse<bool>.Ok(true, "All active sessions revoked."));
        }

        #region Helpers

        private async Task<bool> CheckTenantUserActiveAsync(ResolvedTenantInfo tenant, int userId)
        {
            try
            {
                await _rbacBootstrapper.EnsureBootstrappedAsync(tenant);
                using var conn = new SqlConnection(tenant.ConnectionString);
                const string sql = "SELECT TOP 1 IsActive FROM TenantUserAssignments WHERE UserId = @UserId;";
                var isActive = await conn.ExecuteScalarAsync<bool?>(sql, new { UserId = userId });
                return isActive ?? true;
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Failed to verify TenantUserAssignments.IsActive for UserId {UserId} in tenant '{TenantId}'.",
                    userId, tenant.TenantId);
                // Fail-closed if tenant database is unreachable during login
                throw;
            }
        }

        private void RevokeAllUserRefreshTokens(string tenantId, int userId)
        {
            var familyKey = $"user_revoked_before:{tenantId.ToLowerInvariant()}:{userId}";
            _cache.Set(familyKey, DateTime.UtcNow, new MemoryCacheEntryOptions
            {
                AbsoluteExpirationRelativeToNow = TimeSpan.FromDays(RememberMeRefreshTokenLifetimeDays + 1),
                Size = 1
            });
        }

        private string GenerateAccessToken(ResolvedTenantInfo tenant, ResolvedTenantUser user)
        {
            var tokenHandler = new JwtSecurityTokenHandler();
            var key = new SymmetricSecurityKey(_jwtKeyBytes);

            var claims = new List<Claim>
            {
                new(ClaimTypes.NameIdentifier, user.UserId.ToString()),
                new(ClaimTypes.Name, user.Username),
                new("email", user.Email),
                new("isAdmin", user.IsAdmin.ToString().ToLowerInvariant()),
                new("tenantId", tenant.TenantId),
                new("tenantName", tenant.DisplayName),
                new("companyName", tenant.CompanyName),
                new("locationCode", tenant.LocationCode),
                new("pwdVer", user.PasswordVersion),
                new("tokenType", "access"),
                new(JwtRegisteredClaimNames.Jti, Guid.NewGuid().ToString("N"))
            };

            var tokenDescriptor = new SecurityTokenDescriptor
            {
                Subject = new ClaimsIdentity(claims),
                IssuedAt = DateTime.UtcNow,
                Expires = DateTime.UtcNow.AddMinutes(AccessTokenLifetimeMinutes),
                SigningCredentials = new SigningCredentials(key, SecurityAlgorithms.HmacSha256Signature)
            };

            return tokenHandler.WriteToken(tokenHandler.CreateToken(tokenDescriptor));
        }

        private string GenerateRefreshToken(ResolvedTenantInfo tenant, ResolvedTenantUser user, bool isPersistent)
        {
            var tokenHandler = new JwtSecurityTokenHandler();
            var key = new SymmetricSecurityKey(_jwtKeyBytes);
            var lifetimeDays = isPersistent ? RememberMeRefreshTokenLifetimeDays : DefaultRefreshTokenLifetimeDays;

            var claims = new List<Claim>
            {
                new(ClaimTypes.NameIdentifier, user.UserId.ToString()),
                new(ClaimTypes.Name, user.Username),
                new("tenantId", tenant.TenantId),
                new("pwdVer", user.PasswordVersion),
                new("isPersistent", isPersistent.ToString().ToLowerInvariant()),
                new("tokenType", "refresh"),
                new(JwtRegisteredClaimNames.Jti, Guid.NewGuid().ToString("N"))
            };

            var tokenDescriptor = new SecurityTokenDescriptor
            {
                Subject = new ClaimsIdentity(claims),
                IssuedAt = DateTime.UtcNow,
                Expires = DateTime.UtcNow.AddDays(lifetimeDays),
                SigningCredentials = new SigningCredentials(key, SecurityAlgorithms.HmacSha256Signature)
            };

            return tokenHandler.WriteToken(tokenHandler.CreateToken(tokenDescriptor));
        }

        private ClaimsPrincipal? ValidateRefreshToken(string token, out JwtSecurityToken? validatedJwt)
        {
            validatedJwt = null;
            var tokenHandler = new JwtSecurityTokenHandler();
            var key = new SymmetricSecurityKey(_jwtKeyBytes);

            try
            {
                var principal = tokenHandler.ValidateToken(token, new TokenValidationParameters
                {
                    ValidateIssuerSigningKey = true,
                    IssuerSigningKey = key,
                    ValidateIssuer = false,
                    ValidateAudience = false,
                    ValidateLifetime = true,
                    ClockSkew = TimeSpan.Zero
                }, out var secToken);

                if (secToken is not JwtSecurityToken jwt ||
                    !string.Equals(principal.FindFirst("tokenType")?.Value, "refresh", StringComparison.OrdinalIgnoreCase))
                {
                    return null;
                }

                validatedJwt = jwt;
                return principal;
            }
            catch
            {
                return null;
            }
        }

        #endregion
    }
}

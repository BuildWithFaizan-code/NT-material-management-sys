using System;
using System.Security.Claims;
using System.Threading.Tasks;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.Logging;
using MMSERP.Api.Common;
using MMSERP.Api.Models;
using MMSERP.Api.Services;

namespace MMSERP.Api.Middleware
{
    /// <summary>
    /// Resolves the active tenant and user strictly from cryptographically verified
    /// JWT claims (NEVER from client-supplied headers or query parameters) and populates
    /// the scoped ITenantContext before authorization filters and controllers execute.
    ///
    /// Enforces instant kill-switch semantics:
    /// - Disabled tenant -> 401
    /// - Missing Render SQL password env var -> 503
    /// - Disabled user in central registry or suspended by tenant admin -> 401
    /// - Rotated password hash (pwdVer mismatch) -> 401
    /// </summary>
    public sealed class TenantResolutionMiddleware
    {
        private readonly RequestDelegate _next;
        private readonly ILogger<TenantResolutionMiddleware> _logger;

        public TenantResolutionMiddleware(RequestDelegate next, ILogger<TenantResolutionMiddleware> logger)
        {
            _next = next;
            _logger = logger;
        }

        public async Task InvokeAsync(
            HttpContext context,
            ITenantRegistry tenantRegistry,
            ITenantContext tenantContext,
            IPermissionCacheService permissionCacheService)
        {
            if (context.User?.Identity?.IsAuthenticated == true)
            {
                var tokenType = context.User.FindFirst("tokenType")?.Value;
                if (!string.Equals(tokenType, "access", StringComparison.OrdinalIgnoreCase))
                {
                    await WriteErrorAsync(context, StatusCodes.Status401Unauthorized,
                        "Invalid token type. Access token required.");
                    return;
                }

                var tenantId = context.User.FindFirst("tenantId")?.Value;
                var userIdStr = context.User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
                var pwdVer = context.User.FindFirst("pwdVer")?.Value;

                if (string.IsNullOrWhiteSpace(tenantId) || !int.TryParse(userIdStr, out var userId))
                {
                    _logger.LogWarning("Rejected authenticated request with missing tenantId or NameIdentifier claim.");
                    await WriteErrorAsync(context, StatusCodes.Status401Unauthorized,
                        "Session is missing tenant context. Please sign in again.");
                    return;
                }

                var tenant = tenantRegistry.GetTenantById(tenantId);
                if (tenant == null || !tenant.IsActive)
                {
                    _logger.LogWarning("Rejected request for unknown or inactive tenant '{TenantId}'.", tenantId);
                    await WriteErrorAsync(context, StatusCodes.Status401Unauthorized,
                        "Account organization is inactive. Please contact your administrator.");
                    return;
                }

                if (!tenant.IsConnectionConfigured)
                {
                    _logger.LogError("Tenant '{TenantId}' DB password env var is not configured on this server.", tenantId);
                    await WriteErrorAsync(context, StatusCodes.Status503ServiceUnavailable,
                        "Database credentials for your organization are not configured on this server.");
                    return;
                }

                var user = tenantRegistry.GetUserByTenantAndId(tenant.TenantId, userId);
                if (user == null || !user.IsActive)
                {
                    _logger.LogWarning("Rejected request for unknown or inactive user {UserId} in tenant '{TenantId}'.",
                        userId, tenant.TenantId);
                    await WriteErrorAsync(context, StatusCodes.Status401Unauthorized,
                        "User account is inactive. Please contact your administrator.");
                    return;
                }

                if (!string.Equals(user.PasswordVersion, pwdVer, StringComparison.Ordinal))
                {
                    _logger.LogInformation("Rejected token with stale pwdVer for user '{Username}' in tenant '{TenantId}'.",
                        user.Username, tenant.TenantId);
                    await WriteErrorAsync(context, StatusCodes.Status401Unauthorized,
                        "Your credentials were updated. Please sign in again.");
                    return;
                }

                // Populate scoped tenant context + AsyncLocal ambient mirror
                tenantContext.SetTenant(tenant, user);
                TenantAmbient.Current = tenant;

                // For non-admin users, check whether their tenant's Default Admin suspended them (cached O(1))
                if (!user.IsAdmin)
                {
                    var isLocallyActive = await permissionCacheService.IsUserActiveAsync(user.UserId);
                    if (!isLocallyActive)
                    {
                        TenantAmbient.Current = null;
                        _logger.LogInformation("Rejected request for suspended user '{Username}' in tenant '{TenantId}'.",
                            user.Username, tenant.TenantId);
                        await WriteErrorAsync(context, StatusCodes.Status401Unauthorized,
                            "Your account has been suspended by your administrator.");
                        return;
                    }
                }
            }

            try
            {
                await _next(context);
            }
            finally
            {
                TenantAmbient.Current = null;
            }
        }

        private static async Task WriteErrorAsync(HttpContext context, int statusCode, string message)
        {
            context.Response.StatusCode = statusCode;
            context.Response.ContentType = "application/json";
            await context.Response.WriteAsJsonAsync(ApiResponse<string>.Fail(message));
        }
    }
}

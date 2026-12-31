using System.Collections.Concurrent;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Filters;
using Microsoft.Extensions.Caching.Memory;
using MMSERP.Api.Common;

namespace MMSERP.Api.Middleware
{
    /// <summary>
    /// High-performance, strictly tenant-isolated authorized GET response cache filter backed by IMemoryCache.
    ///
    /// Multi-tenant safety invariants:
    /// - Every cache key, per-controller generation token, and lookup generation token is scoped
    ///   strictly by the verified request TenantId so Tenant A can NEVER receive Tenant B's cached responses.
    /// - Every cache entry sets Size = 1 so bounded MemoryCache SizeLimit prevents OOM at 100+ tenants.
    /// - Unauthenticated / unresolved tenant requests bypass caching completely.
    /// </summary>
    public class ApiGetCacheFilter : IAsyncActionFilter
    {
        private readonly IMemoryCache _cache;
        private readonly ConcurrentDictionary<string, long> _controllerVersions = new(StringComparer.OrdinalIgnoreCase);
        private readonly ConcurrentDictionary<string, long> _tenantLookupsVersions = new(StringComparer.OrdinalIgnoreCase);

        private static readonly HashSet<string> ExcludedControllers = new(StringComparer.OrdinalIgnoreCase)
        {
            "AuthController",
            "UserManagementController",
            "RolesController",
            "AiController"
        };

        public ApiGetCacheFilter(IMemoryCache cache)
        {
            _cache = cache;
        }

        private long GetVersion(string tenantId, string controllerName) =>
            _controllerVersions.GetOrAdd($"{tenantId}:{controllerName}", 0);

        private long GetLookupVersion(string tenantId) =>
            _tenantLookupsVersions.GetOrAdd(tenantId, 0);

        private void InvalidateController(string tenantId, string controllerName)
        {
            _controllerVersions.AddOrUpdate($"{tenantId}:{controllerName}", 1, (_, current) => current + 1);
            // Always refresh this tenant's dashboard metrics/transactions after any write
            _controllerVersions.AddOrUpdate($"{tenantId}:DashboardController", 1, (_, current) => current + 1);

            if (controllerName.EndsWith("MasterController", StringComparison.OrdinalIgnoreCase) ||
                controllerName.Equals("NonStockableItemController", StringComparison.OrdinalIgnoreCase))
            {
                _tenantLookupsVersions.AddOrUpdate(tenantId, 1, (_, current) => current + 1);
            }
        }

        public async Task OnActionExecutionAsync(ActionExecutingContext context, ActionExecutionDelegate next)
        {
            var controllerName = context.Controller.GetType().Name;
            if (ExcludedControllers.Contains(controllerName))
            {
                await next();
                return;
            }

            var httpContext = context.HttpContext;
            var tenantId = httpContext.RequestServices.GetService<ITenantContext>()?.TenantId;
            if (string.IsNullOrWhiteSpace(tenantId))
            {
                // Fail-safe: never read or populate cache without a verified tenant context
                await next();
                return;
            }

            var normalizedTenant = tenantId.ToLowerInvariant();
            var method = httpContext.Request.Method;

            // Handle mutations: execute action, then immediately invalidate ONLY this tenant's cache
            if (HttpMethods.IsPost(method) ||
                HttpMethods.IsPut(method) ||
                HttpMethods.IsPatch(method) ||
                HttpMethods.IsDelete(method))
            {
                var executed = await next();
                if (executed.Exception == null)
                {
                    var statusCode = (executed.Result as ObjectResult)?.StatusCode
                        ?? (executed.Result as StatusCodeResult)?.StatusCode
                        ?? httpContext.Response.StatusCode;
                    if (statusCode < 400)
                    {
                        InvalidateController(normalizedTenant, controllerName);
                    }
                }
                return;
            }

            if (!HttpMethods.IsGet(method))
            {
                await next();
                return;
            }

            var cacheControl = httpContext.Request.Headers.CacheControl.ToString();
            var noCacheQuery = httpContext.Request.Query["noCache"].ToString();
            if (cacheControl.Contains("no-cache", StringComparison.OrdinalIgnoreCase) ||
                string.Equals(noCacheQuery, "true", StringComparison.OrdinalIgnoreCase))
            {
                await next();
                return;
            }

            var path = httpContext.Request.Path.Value?.ToLowerInvariant() ?? string.Empty;
            var query = httpContext.Request.QueryString.Value?.ToLowerInvariant() ?? string.Empty;
            var ctrlVersion = GetVersion(normalizedTenant, controllerName);
            var lookupVersion = GetLookupVersion(normalizedTenant);
            var cacheKey = $"api_get:{normalizedTenant}:{controllerName}:v{ctrlVersion}:l{lookupVersion}:{path}{query}";

            if (_cache.TryGetValue(cacheKey, out object? cachedValue) && cachedValue != null)
            {
                httpContext.Response.Headers["X-Cache"] = "HIT";
                context.Result = new ObjectResult(cachedValue)
                {
                    StatusCode = StatusCodes.Status200OK
                };
                return;
            }

            var executedContext = await next();
            if (executedContext.Exception == null &&
                executedContext.Result is ObjectResult objResult &&
                objResult.Value != null &&
                (objResult.StatusCode == null || objResult.StatusCode == StatusCodes.Status200OK))
            {
                var ttl = ResolveTtl(controllerName, path);
                _cache.Set(cacheKey, objResult.Value, new MemoryCacheEntryOptions
                {
                    AbsoluteExpirationRelativeToNow = ttl,
                    Size = 1
                });
                httpContext.Response.Headers["X-Cache"] = "MISS";
            }
        }

        private static TimeSpan ResolveTtl(string controllerName, string lowerPath)
        {
            if (lowerPath.Contains("next") || lowerPath.Contains("preview"))
            {
                return TimeSpan.FromSeconds(5);
            }

            if (lowerPath.Contains("/lookups") ||
                lowerPath.Contains("/books") ||
                lowerPath.Contains("/shades") ||
                controllerName.EndsWith("MasterController", StringComparison.OrdinalIgnoreCase) ||
                controllerName.Equals("NonStockableItemController", StringComparison.OrdinalIgnoreCase))
            {
                return TimeSpan.FromSeconds(90);
            }

            return TimeSpan.FromSeconds(30);
        }
    }
}

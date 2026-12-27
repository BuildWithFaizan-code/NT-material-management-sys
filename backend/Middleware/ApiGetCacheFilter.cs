using System.Collections.Concurrent;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Filters;
using Microsoft.Extensions.Caching.Memory;

namespace MMSERP.Api.Middleware
{
    /// <summary>
    /// High-performance authorized GET response cache filter backed by IMemoryCache.
    ///
    /// Runs AFTER PermissionAuthorizationFilter so unauthenticated/unauthorized callers
    /// are always rejected with 401/403 before the cache is ever consulted.
    ///
    /// Real-time consistency guarantee:
    /// - Any successful mutating request (POST, PUT, PATCH, DELETE) immediately increments
    ///   the controller's cache generation token (and Dashboard + lookup generations where
    ///   applicable), so the very next GET fetches fresh data from SQL Server.
    /// - Auth, Users, Roles, and AI controllers are strictly excluded.
    /// - Callers can bypass cache at any time via `Cache-Control: no-cache` or `?noCache=true`.
    /// </summary>
    public class ApiGetCacheFilter : IAsyncActionFilter
    {
        private readonly IMemoryCache _cache;
        private readonly ConcurrentDictionary<string, long> _controllerVersions = new(StringComparer.OrdinalIgnoreCase);
        private long _globalLookupsVersion = 0;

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

        private long GetVersion(string controllerName) =>
            _controllerVersions.GetOrAdd(controllerName, 0);

        private void InvalidateController(string controllerName)
        {
            _controllerVersions.AddOrUpdate(controllerName, 1, (_, current) => current + 1);
            // Always refresh dashboard metrics/transactions after any write
            _controllerVersions.AddOrUpdate("DashboardController", 1, (_, current) => current + 1);

            // If a Master table changed, bump global lookups version so transaction dropdowns stay fresh
            if (controllerName.EndsWith("MasterController", StringComparison.OrdinalIgnoreCase) ||
                controllerName.Equals("NonStockableItemController", StringComparison.OrdinalIgnoreCase))
            {
                Interlocked.Increment(ref _globalLookupsVersion);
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
            var method = httpContext.Request.Method;

            // Handle mutations: execute action, then immediately invalidate controller cache on success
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
                        InvalidateController(controllerName);
                    }
                }
                return;
            }

            if (!HttpMethods.IsGet(method))
            {
                await next();
                return;
            }

            // Respect explicit cache bypass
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
            var ctrlVersion = GetVersion(controllerName);
            var lookupVersion = Interlocked.Read(ref _globalLookupsVersion);
            var cacheKey = $"api_get:{controllerName}:v{ctrlVersion}:l{lookupVersion}:{path}{query}";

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
                    Size = null
                });
                httpContext.Response.Headers["X-Cache"] = "MISS";
            }
        }

        private static TimeSpan ResolveTtl(string controllerName, string lowerPath)
        {
            // Next-number / preview endpoints should stay very short so sequential codes stay fresh
            if (lowerPath.Contains("next") || lowerPath.Contains("preview"))
            {
                return TimeSpan.FromSeconds(5);
            }

            // Lookups, books, shades, and Master catalogs change infrequently
            if (lowerPath.Contains("/lookups") ||
                lowerPath.Contains("/books") ||
                lowerPath.Contains("/shades") ||
                controllerName.EndsWith("MasterController", StringComparison.OrdinalIgnoreCase) ||
                controllerName.Equals("NonStockableItemController", StringComparison.OrdinalIgnoreCase))
            {
                return TimeSpan.FromSeconds(90);
            }

            // Transaction lists, dashboard, details
            return TimeSpan.FromSeconds(30);
        }
    }
}

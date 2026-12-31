using Microsoft.Extensions.Caching.Memory;
using MMSERP.Api.Common;
using MMSERP.Api.Models;
using MMSERP.Api.Repositories;

namespace MMSERP.Api.Services
{
    /// <summary>
    /// Strictly tenant-isolated in-memory permission & role cache.
    /// Every cache key is prefixed with the current request's verified TenantId so roles,
    /// module IDs, and user assignments can NEVER collide across 100+ client databases.
    /// </summary>
    public class PermissionCacheService : IPermissionCacheService
    {
        private readonly IMemoryCache _cache;
        private readonly IRolePermissionRepository _repository;
        private readonly ITenantContext _tenantContext;
        private readonly ILogger<PermissionCacheService> _logger;
        private static readonly TimeSpan DefaultTtl = TimeSpan.FromMinutes(30);

        public PermissionCacheService(
            IMemoryCache cache,
            IRolePermissionRepository repository,
            ITenantContext tenantContext,
            ILogger<PermissionCacheService> logger)
        {
            _cache = cache;
            _repository = repository;
            _tenantContext = tenantContext;
            _logger = logger;
        }

        private string TenantPrefix =>
            (_tenantContext.TenantId ?? throw new UnauthorizedAccessException("Tenant context is required for permission lookup.")).ToLowerInvariant();

        public async Task<bool> HasPermissionAsync(int roleId, int moduleId, int actionId)
        {
            var cacheKey = $"t:{TenantPrefix}:role_perms_{roleId}";

            if (!_cache.TryGetValue<HashSet<(int, int)>>(cacheKey, out var permissions) || permissions == null)
            {
                _logger.LogDebug("Cache miss for Tenant '{Tenant}' RoleId {RoleId} permissions.", TenantPrefix, roleId);
                permissions = await _repository.GetRolePermissionsAsync(roleId);

                _cache.Set(cacheKey, permissions, new MemoryCacheEntryOptions
                {
                    AbsoluteExpirationRelativeToNow = DefaultTtl,
                    Size = 1
                });
            }

            return permissions.Contains((moduleId, actionId));
        }

        public void InvalidateRole(int roleId)
        {
            var cacheKey = $"t:{TenantPrefix}:role_perms_{roleId}";
            _cache.Remove(cacheKey);
            _logger.LogInformation("Invalidated permission cache for Tenant '{Tenant}' RoleId {RoleId}.", TenantPrefix, roleId);
        }

        public async Task<int?> GetUserRoleIdAsync(int userId)
        {
            var cacheKey = $"t:{TenantPrefix}:user_role_{userId}";

            if (!_cache.TryGetValue<int?>(cacheKey, out var roleId))
            {
                roleId = await _repository.GetUserRoleIdAsync(userId);
                _cache.Set(cacheKey, roleId, new MemoryCacheEntryOptions
                {
                    AbsoluteExpirationRelativeToNow = DefaultTtl,
                    Size = 1
                });
            }

            return roleId;
        }

        public async Task<bool> IsUserActiveAsync(int userId)
        {
            var cacheKey = $"t:{TenantPrefix}:user_active_{userId}";

            if (!_cache.TryGetValue<bool>(cacheKey, out var isActive))
            {
                isActive = await _repository.IsUserActiveAsync(userId);
                _cache.Set(cacheKey, isActive, new MemoryCacheEntryOptions
                {
                    AbsoluteExpirationRelativeToNow = TimeSpan.FromMinutes(10),
                    Size = 1
                });
            }

            return isActive;
        }

        public void InvalidateUser(int userId)
        {
            _cache.Remove($"t:{TenantPrefix}:user_role_{userId}");
            _cache.Remove($"t:{TenantPrefix}:user_active_{userId}");
            _logger.LogInformation("Invalidated role & active-status cache for Tenant '{Tenant}' UserId {UserId}.", TenantPrefix, userId);
        }

        public async Task<ModuleItem?> GetModuleByControllerNameAsync(string controllerName)
        {
            var cacheKey = $"t:{TenantPrefix}:module_ctrl_{controllerName.ToLowerInvariant()}";

            if (!_cache.TryGetValue<ModuleItem?>(cacheKey, out var module))
            {
                module = await _repository.GetModuleByControllerNameAsync(controllerName);
                if (module != null)
                {
                    _cache.Set(cacheKey, module, new MemoryCacheEntryOptions
                    {
                        AbsoluteExpirationRelativeToNow = TimeSpan.FromHours(6),
                        Size = 1
                    });
                }
            }

            return module;
        }

        public async Task<ActionItem?> GetActionByHttpVerbAsync(string verb)
        {
            var cacheKey = $"t:{TenantPrefix}:action_verb_{verb.ToUpperInvariant()}";

            if (!_cache.TryGetValue<ActionItem?>(cacheKey, out var action))
            {
                action = await _repository.GetActionByHttpVerbAsync(verb);
                if (action != null)
                {
                    _cache.Set(cacheKey, action, new MemoryCacheEntryOptions
                    {
                        AbsoluteExpirationRelativeToNow = TimeSpan.FromHours(6),
                        Size = 1
                    });
                }
            }

            return action;
        }
    }
}

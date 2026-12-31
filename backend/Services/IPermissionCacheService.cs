using MMSERP.Api.Models;

namespace MMSERP.Api.Services
{
    public interface IPermissionCacheService
    {
        Task<bool> HasPermissionAsync(int roleId, int moduleId, int actionId);
        void InvalidateRole(int roleId);
        Task<int?> GetUserRoleIdAsync(int userId);
        Task<bool> IsUserActiveAsync(int userId);
        void InvalidateUser(int userId);
        Task<ModuleItem?> GetModuleByControllerNameAsync(string controllerName);
        Task<ActionItem?> GetActionByHttpVerbAsync(string verb);
    }
}

using MMSERP.Api.Models;

namespace MMSERP.Api.Repositories
{
    public interface IUserManagementRepository
    {
        Task<IEnumerable<UserManagementItemDto>> GetAllUsersAsync();
        Task<UserManagementItemDto?> GetUserByIdAsync(int userId);
        Task<bool> UpdateUserRoleAndStatusAsync(int userId, int? roleId, bool isActive, int updatedBy);
        Task<bool> SetUserActiveStatusAsync(int userId, bool isActive, int updatedBy);
    }
}

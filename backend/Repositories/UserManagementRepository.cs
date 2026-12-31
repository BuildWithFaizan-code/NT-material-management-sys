using Dapper;
using Microsoft.Data.SqlClient;
using MMSERP.Api.Common;
using MMSERP.Api.Models;
using MMSERP.Api.Services;

namespace MMSERP.Api.Repositories
{
    /// <summary>
    /// Merges the current tenant's authoritative user list from TenantRegistry.cs
    /// with per-tenant role & active-status assignments stored in TenantUserAssignments.
    /// Guarantees a Default Admin sees ONLY their own tenant's users (1 Admin + N Standard Users)
    /// and can never inspect, create, delete, or alter credentials of any user.
    /// </summary>
    public class UserManagementRepository : IUserManagementRepository
    {
        private readonly ITenantConnectionFactory _dbFactory;
        private readonly ITenantContext _tenantContext;
        private readonly ITenantRbacBootstrapper _bootstrapper;

        private sealed class AssignmentRow
        {
            public int UserId { get; set; }
            public int? RoleId { get; set; }
            public string? RoleName { get; set; }
            public bool IsActive { get; set; }
            public DateTime UpdatedAt { get; set; }
        }

        public UserManagementRepository(
            ITenantConnectionFactory dbFactory,
            ITenantContext tenantContext,
            ITenantRbacBootstrapper bootstrapper)
        {
            _dbFactory = dbFactory;
            _tenantContext = tenantContext;
            _bootstrapper = bootstrapper;
        }

        private async Task<(ResolvedTenantInfo Tenant, SqlConnection Connection)> OpenAsync()
        {
            var tenant = _tenantContext.CurrentTenant
                ?? throw new UnauthorizedAccessException("Tenant context is required.");
            await _bootstrapper.EnsureBootstrappedAsync(tenant);
            return (tenant, _dbFactory.CreateConnection());
        }

        public async Task<IEnumerable<UserManagementItemDto>> GetAllUsersAsync()
        {
            var (tenant, connection) = await OpenAsync();
            using (connection)
            {
                const string sql = @"
                    SELECT
                        a.UserId,
                        a.RoleId,
                        r.RoleName,
                        a.IsActive,
                        a.UpdatedAt
                    FROM TenantUserAssignments a
                    LEFT JOIN Roles r ON r.RoleId = a.RoleId;";

                var assignments = (await connection.QueryAsync<AssignmentRow>(sql))
                    .ToDictionary(x => x.UserId);

                return tenant.Users
                    .OrderByDescending(u => u.IsAdmin)
                    .ThenBy(u => u.UserId)
                    .Select(u =>
                    {
                        assignments.TryGetValue(u.UserId, out var a);
                        var effectiveActive = u.IsAdmin ? u.IsActive : (u.IsActive && (a?.IsActive ?? true));
                        return new UserManagementItemDto
                        {
                            UserId = u.UserId,
                            Username = u.Username,
                            Email = u.Email,
                            IsActive = effectiveActive,
                            IsAdmin = u.IsAdmin,
                            RoleId = u.IsAdmin ? null : a?.RoleId,
                            RoleName = u.IsAdmin ? "Administrator" : a?.RoleName,
                            LastLoginAt = null,
                            CreatedAt = a?.UpdatedAt ?? DateTime.UtcNow
                        };
                    })
                    .ToList();
            }
        }

        public async Task<UserManagementItemDto?> GetUserByIdAsync(int userId)
        {
            var (tenant, connection) = await OpenAsync();
            var regUser = tenant.Users.FirstOrDefault(u => u.UserId == userId);
            if (regUser == null)
            {
                connection.Dispose();
                return null;
            }

            using (connection)
            {
                const string sql = @"
                    SELECT
                        a.UserId,
                        a.RoleId,
                        r.RoleName,
                        a.IsActive,
                        a.UpdatedAt
                    FROM TenantUserAssignments a
                    LEFT JOIN Roles r ON r.RoleId = a.RoleId
                    WHERE a.UserId = @UserId;";

                var a = await connection.QueryFirstOrDefaultAsync<AssignmentRow>(sql, new { UserId = userId });
                var effectiveActive = regUser.IsAdmin ? regUser.IsActive : (regUser.IsActive && (a?.IsActive ?? true));

                return new UserManagementItemDto
                {
                    UserId = regUser.UserId,
                    Username = regUser.Username,
                    Email = regUser.Email,
                    IsActive = effectiveActive,
                    IsAdmin = regUser.IsAdmin,
                    RoleId = regUser.IsAdmin ? null : a?.RoleId,
                    RoleName = regUser.IsAdmin ? "Administrator" : a?.RoleName,
                    LastLoginAt = null,
                    CreatedAt = a?.UpdatedAt ?? DateTime.UtcNow
                };
            }
        }

        public async Task<bool> UpdateUserRoleAndStatusAsync(int userId, int? roleId, bool isActive, int updatedBy)
        {
            var (tenant, connection) = await OpenAsync();
            var regUser = tenant.Users.FirstOrDefault(u => u.UserId == userId);
            if (regUser == null || regUser.IsAdmin)
            {
                connection.Dispose();
                return false;
            }

            using (connection)
            {
                const string sql = @"
                    IF EXISTS (SELECT 1 FROM TenantUserAssignments WHERE UserId = @UserId)
                    BEGIN
                        UPDATE TenantUserAssignments
                        SET RoleId = @RoleId,
                            IsActive = @IsActive,
                            UpdatedBy = @UpdatedBy,
                            UpdatedAt = GETDATE()
                        WHERE UserId = @UserId;
                    END
                    ELSE
                    BEGIN
                        INSERT INTO TenantUserAssignments (UserId, RoleId, IsActive, UpdatedBy, UpdatedAt)
                        VALUES (@UserId, @RoleId, @IsActive, @UpdatedBy, GETDATE());
                    END;";

                var rows = await connection.ExecuteAsync(sql, new
                {
                    UserId = userId,
                    RoleId = roleId,
                    IsActive = isActive,
                    UpdatedBy = updatedBy
                });
                return rows > 0;
            }
        }

        public async Task<bool> SetUserActiveStatusAsync(int userId, bool isActive, int updatedBy)
        {
            var (tenant, connection) = await OpenAsync();
            var regUser = tenant.Users.FirstOrDefault(u => u.UserId == userId);
            if (regUser == null || regUser.IsAdmin)
            {
                connection.Dispose();
                return false;
            }

            using (connection)
            {
                const string sql = @"
                    IF EXISTS (SELECT 1 FROM TenantUserAssignments WHERE UserId = @UserId)
                    BEGIN
                        UPDATE TenantUserAssignments
                        SET IsActive = @IsActive,
                            UpdatedBy = @UpdatedBy,
                            UpdatedAt = GETDATE()
                        WHERE UserId = @UserId;
                    END
                    ELSE
                    BEGIN
                        INSERT INTO TenantUserAssignments (UserId, RoleId, IsActive, UpdatedBy, UpdatedAt)
                        VALUES (@UserId, NULL, @IsActive, @UpdatedBy, GETDATE());
                    END;";

                var rows = await connection.ExecuteAsync(sql, new
                {
                    UserId = userId,
                    IsActive = isActive,
                    UpdatedBy = updatedBy
                });
                return rows > 0;
            }
        }
    }
}

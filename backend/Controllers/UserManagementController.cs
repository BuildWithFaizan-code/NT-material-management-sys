using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using MMSERP.Api.Models;
using MMSERP.Api.Repositories;
using MMSERP.Api.Services;

namespace MMSERP.Api.Controllers
{
    /// <summary>
    /// Tenant-scoped User Management controller accessible ONLY to the tenant's Default Admin.
    /// Allows listing the tenant's assigned users, updating Role assignments, and activating/suspending
    /// standard users. Creating users, deleting users, or changing credentials is strictly forbidden (403).
    /// </summary>
    [ApiController]
    [Route("api/[controller]")]
    [Authorize(Policy = "AdminOnly")]
    public class UserManagementController : ControllerBase
    {
        private readonly IUserManagementRepository _userMgmtRepo;
        private readonly IRolePermissionRepository _roleRepo;
        private readonly IPermissionCacheService _cacheService;
        private readonly ILogger<UserManagementController> _logger;

        public UserManagementController(
            IUserManagementRepository userMgmtRepo,
            IRolePermissionRepository roleRepo,
            IPermissionCacheService cacheService,
            ILogger<UserManagementController> logger)
        {
            _userMgmtRepo = userMgmtRepo;
            _roleRepo = roleRepo;
            _cacheService = cacheService;
            _logger = logger;
        }

        private int GetCurrentUserId()
        {
            var claim = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
            return int.TryParse(claim, out var id) ? id : 0;
        }

        /// <summary>
        /// GET /api/usermanagement/users
        /// Returns ONLY the current tenant's users (1 Default Admin + standard users) with role names & status.
        /// </summary>
        [HttpGet("users")]
        public async Task<IActionResult> GetAllUsers()
        {
            var users = await _userMgmtRepo.GetAllUsersAsync();
            return Ok(ApiResponse<IEnumerable<UserManagementItemDto>>.Ok(users, "Users fetched successfully."));
        }

        /// <summary>
        /// GET /api/usermanagement/users/{id}
        /// Returns a single user belonging to the current tenant.
        /// </summary>
        [HttpGet("users/{id:int}")]
        public async Task<IActionResult> GetUserById(int id)
        {
            var user = await _userMgmtRepo.GetUserByIdAsync(id);
            if (user == null)
            {
                return NotFound(ApiResponse<string>.Fail($"User with ID #{id} was not found."));
            }
            return Ok(ApiResponse<UserManagementItemDto>.Ok(user, "User fetched successfully."));
        }

        /// <summary>
        /// POST /api/usermanagement/users
        /// Disabled: new accounts are provisioned centrally by system administrators.
        /// </summary>
        [HttpPost("users")]
        public IActionResult CreateUser([FromBody] CreateUserManagementRequest? request)
        {
            return StatusCode(StatusCodes.Status403Forbidden,
                ApiResponse<string>.Fail("Creating new user accounts is disabled. Contact your system administrator."));
        }

        /// <summary>
        /// PUT /api/usermanagement/users/{id}
        /// Updates ONLY Role assignment and active status for a standard user within the current tenant.
        /// Username, Email, Password, and Admin status are strictly immutable.
        /// </summary>
        [HttpPut("users/{id:int}")]
        public async Task<IActionResult> UpdateUser(int id, [FromBody] UpdateUserManagementRequest request)
        {
            if (request == null)
            {
                return BadRequest(ApiResponse<string>.Fail("Invalid update payload."));
            }

            var existing = await _userMgmtRepo.GetUserByIdAsync(id);
            if (existing == null)
            {
                return NotFound(ApiResponse<string>.Fail($"User with ID #{id} was not found."));
            }

            if (existing.IsAdmin)
            {
                return BadRequest(ApiResponse<string>.Fail("The default administrator account cannot be modified."));
            }

            if (request.RoleId.HasValue)
            {
                var role = await _roleRepo.GetRoleByIdAsync(request.RoleId.Value);
                if (role == null)
                {
                    return BadRequest(ApiResponse<string>.Fail($"Role with ID #{request.RoleId.Value} does not exist."));
                }
            }

            var adminUserId = GetCurrentUserId();
            var roleId = request.RoleId ?? existing.RoleId;
            var isActive = request.IsActive ?? existing.IsActive;

            var updated = await _userMgmtRepo.UpdateUserRoleAndStatusAsync(id, roleId, isActive, adminUserId);
            if (!updated)
            {
                return StatusCode(500, ApiResponse<string>.Fail("Failed to update user role assignment."));
            }

            _cacheService.InvalidateUser(id);
            _logger.LogInformation("Admin {AdminUserId} updated RoleId={RoleId}, IsActive={IsActive} for UserId {UserId}.",
                adminUserId, roleId, isActive, id);

            var updatedDto = await _userMgmtRepo.GetUserByIdAsync(id);
            return Ok(ApiResponse<UserManagementItemDto>.Ok(updatedDto!, "User role updated successfully."));
        }

        /// <summary>
        /// PATCH /api/usermanagement/users/{id}/status
        /// Suspends or activates a standard user within the current tenant.
        /// </summary>
        [HttpPatch("users/{id:int}/status")]
        public async Task<IActionResult> SetUserStatus(int id, [FromBody] bool isActive)
        {
            var currentAdminId = GetCurrentUserId();
            if (id == currentAdminId && !isActive)
            {
                return BadRequest(ApiResponse<string>.Fail("You cannot suspend your own administrative account."));
            }

            var existing = await _userMgmtRepo.GetUserByIdAsync(id);
            if (existing == null)
            {
                return NotFound(ApiResponse<string>.Fail($"User with ID #{id} was not found."));
            }

            if (existing.IsAdmin)
            {
                return BadRequest(ApiResponse<string>.Fail("The default administrator account cannot be suspended."));
            }

            var updated = await _userMgmtRepo.SetUserActiveStatusAsync(id, isActive, currentAdminId);
            if (!updated)
            {
                return StatusCode(500, ApiResponse<string>.Fail("Failed to update user status."));
            }

            _cacheService.InvalidateUser(id);
            var actionLabel = isActive ? "activated" : "suspended";
            _logger.LogInformation("Admin {AdminUserId} {Action} UserId {UserId}.", currentAdminId, actionLabel, id);

            return Ok(ApiResponse<bool>.Ok(isActive, $"User has been {actionLabel} successfully."));
        }

        /// <summary>
        /// DELETE /api/usermanagement/users/{id}
        /// Disabled: accounts cannot be deleted from the application.
        /// </summary>
        [HttpDelete("users/{id:int}")]
        public IActionResult DeleteUser(int id)
        {
            return StatusCode(StatusCodes.Status403Forbidden,
                ApiResponse<string>.Fail("Deleting user accounts is disabled. Contact your system administrator."));
        }
    }
}

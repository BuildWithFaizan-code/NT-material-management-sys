using System;
using System.Collections.Concurrent;
using System.Threading;
using System.Threading.Tasks;
using Dapper;
using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Logging;
using MMSERP.Api.Models;

namespace MMSERP.Api.Services
{
    public interface ITenantRbacBootstrapper
    {
        Task EnsureBootstrappedAsync(ResolvedTenantInfo tenant);
    }

    /// <summary>
    /// Automatically and idempotently provisions per-tenant RBAC tables
    /// (Roles, Modules, Actions, RolePermissions, PermissionAuditLog, TenantUserAssignments)
    /// inside a client's SQL Server database on first RBAC/UserManagement access.
    ///
    /// Runs at most ONCE per tenant lifetime per server process, eliminating any need
    /// to manually run SQL scripts when onboarding new client databases (#4..#100).
    /// No user credentials or password hashes are ever stored in client databases.
    /// </summary>
    public sealed class TenantRbacBootstrapper : ITenantRbacBootstrapper
    {
        private readonly ConcurrentDictionary<string, bool> _bootstrapped = new(StringComparer.OrdinalIgnoreCase);
        private readonly ConcurrentDictionary<string, SemaphoreSlim> _locks = new(StringComparer.OrdinalIgnoreCase);
        private readonly ILogger<TenantRbacBootstrapper> _logger;

        public TenantRbacBootstrapper(ILogger<TenantRbacBootstrapper> logger)
        {
            _logger = logger;
        }

        public async Task EnsureBootstrappedAsync(ResolvedTenantInfo tenant)
        {
            if (tenant == null || !tenant.IsConnectionConfigured || string.IsNullOrWhiteSpace(tenant.ConnectionString))
            {
                return;
            }

            if (_bootstrapped.ContainsKey(tenant.TenantId))
            {
                return;
            }

            var sem = _locks.GetOrAdd(tenant.TenantId, _ => new SemaphoreSlim(1, 1));
            await sem.WaitAsync();
            try
            {
                if (_bootstrapped.ContainsKey(tenant.TenantId))
                {
                    return;
                }

                await RunIdempotentBootstrapSqlAsync(tenant);
                _bootstrapped[tenant.TenantId] = true;
                _logger.LogInformation("[RBAC BOOTSTRAP] Verified RBAC schema & module seeds for tenant '{TenantId}' ({Database}).",
                    tenant.TenantId, tenant.Database);
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "[RBAC BOOTSTRAP] Failed to bootstrap RBAC schema for tenant '{TenantId}' ({Database}).",
                    tenant.TenantId, tenant.Database);
                throw;
            }
            finally
            {
                sem.Release();
            }
        }

        private static async Task RunIdempotentBootstrapSqlAsync(ResolvedTenantInfo tenant)
        {
            using var conn = new SqlConnection(tenant.ConnectionString);
            await conn.OpenAsync();

            const string bootstrapSql = @"
-- 1. Roles
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'Roles')
BEGIN
    CREATE TABLE Roles (
        RoleId INT IDENTITY(1,1) PRIMARY KEY,
        RoleName NVARCHAR(100) NOT NULL,
        CreatedBy INT NULL,
        CreatedAt DATETIME NOT NULL DEFAULT GETDATE(),
        CONSTRAINT UQ_Roles_RoleName UNIQUE (RoleName)
    );
END;

-- 2. Modules
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'Modules')
BEGIN
    CREATE TABLE Modules (
        ModuleId INT IDENTITY(1,1) PRIMARY KEY,
        ModuleName NVARCHAR(100) NOT NULL,
        ModuleGroup NVARCHAR(50) NOT NULL,
        ControllerName NVARCHAR(100) NOT NULL
    );
    CREATE UNIQUE NONCLUSTERED INDEX IX_Modules_ControllerName ON Modules(ControllerName);
END;

-- 3. Actions
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'Actions')
BEGIN
    CREATE TABLE Actions (
        ActionId INT IDENTITY(1,1) PRIMARY KEY,
        ActionName NVARCHAR(50) NOT NULL,
        HttpVerb NVARCHAR(10) NOT NULL
    );
END;

-- 4. RolePermissions
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'RolePermissions')
BEGIN
    CREATE TABLE RolePermissions (
        RoleId INT NOT NULL,
        ModuleId INT NOT NULL,
        ActionId INT NOT NULL,
        CONSTRAINT PK_RolePermissions PRIMARY KEY (RoleId, ModuleId, ActionId),
        CONSTRAINT FK_RolePermissions_Roles FOREIGN KEY (RoleId) REFERENCES Roles(RoleId) ON DELETE CASCADE,
        CONSTRAINT FK_RolePermissions_Modules FOREIGN KEY (ModuleId) REFERENCES Modules(ModuleId),
        CONSTRAINT FK_RolePermissions_Actions FOREIGN KEY (ActionId) REFERENCES Actions(ActionId)
    );
    CREATE NONCLUSTERED INDEX IX_RolePermissions_RoleId ON RolePermissions(RoleId);
END;

-- 5. PermissionAuditLog
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'PermissionAuditLog')
BEGIN
    CREATE TABLE PermissionAuditLog (
        LogId INT IDENTITY(1,1) PRIMARY KEY,
        ChangedBy INT NOT NULL,
        RoleId INT NOT NULL,
        ModuleId INT NOT NULL,
        ActionId INT NOT NULL,
        Change NVARCHAR(20) NOT NULL,
        Timestamp DATETIME NOT NULL DEFAULT GETDATE()
    );
    CREATE NONCLUSTERED INDEX IX_PermissionAuditLog_RoleId ON PermissionAuditLog(RoleId);
    CREATE NONCLUSTERED INDEX IX_PermissionAuditLog_Timestamp ON PermissionAuditLog(Timestamp DESC);
END;

-- 6. TenantUserAssignments (maps central registry UserId -> Tenant RoleId & Active override; zero credentials stored)
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'TenantUserAssignments')
BEGIN
    CREATE TABLE TenantUserAssignments (
        UserId INT PRIMARY KEY,
        RoleId INT NULL,
        IsActive BIT NOT NULL DEFAULT 1,
        UpdatedBy INT NULL,
        UpdatedAt DATETIME NOT NULL DEFAULT GETDATE(),
        CONSTRAINT FK_TenantUserAssignments_Roles FOREIGN KEY (RoleId) REFERENCES Roles(RoleId)
    );
    CREATE NONCLUSTERED INDEX IX_TenantUserAssignments_RoleId ON TenantUserAssignments(RoleId);
END;

-- 7. Seed 4 standard HTTP Actions
IF NOT EXISTS (SELECT 1 FROM Actions WHERE ActionName = 'View' AND HttpVerb = 'GET')
    INSERT INTO Actions (ActionName, HttpVerb) VALUES ('View', 'GET');
IF NOT EXISTS (SELECT 1 FROM Actions WHERE ActionName = 'Add' AND HttpVerb = 'POST')
    INSERT INTO Actions (ActionName, HttpVerb) VALUES ('Add', 'POST');
IF NOT EXISTS (SELECT 1 FROM Actions WHERE ActionName = 'Update' AND HttpVerb = 'PUT')
    INSERT INTO Actions (ActionName, HttpVerb) VALUES ('Update', 'PUT');
IF NOT EXISTS (SELECT 1 FROM Actions WHERE ActionName = 'Delete' AND HttpVerb = 'DELETE')
    INSERT INTO Actions (ActionName, HttpVerb) VALUES ('Delete', 'DELETE');

-- 8. Seed all 32 Master & Transaction ERP Modules (exact ControllerName match)
MERGE INTO Modules AS target
USING (VALUES
    -- 18 Master Modules
    ('Project Master', 'Master', 'ProjectMasterController'),
    ('Location Master', 'Master', 'LocationMasterController'),
    ('Store Master', 'Master', 'StoreMasterController'),
    ('Operator Master', 'Master', 'OperatorMasterController'),
    ('Operation Master', 'Master', 'OperationMasterController'),
    ('Department Master', 'Master', 'DepartmentMasterController'),
    ('Sub-Department Master', 'Master', 'SubDepartmentMasterController'),
    ('Non-Stockable Item', 'Master', 'NonStockableItemController'),
    ('Head Master', 'Master', 'HeadMasterController'),
    ('Book Master', 'Master', 'BookMasterController'),
    ('Fabric Size Master', 'Master', 'FabricSizeMasterController'),
    ('Makers Master', 'Master', 'MakersMasterController'),
    ('Capital / Consumable', 'Master', 'CapitalConsumableMasterController'),
    ('Grade Master', 'Master', 'GradeMasterController'),
    ('Main Group Master', 'Master', 'MainGroupMasterController'),
    ('Group Master', 'Master', 'GroupMasterController'),
    ('Group Master Definition', 'Master', 'GroupMasterDefinitionController'),
    ('Charges Master', 'Master', 'ChargesMasterController'),
    -- 14 Transaction Modules
    ('Bill of Material', 'Transaction', 'BomController'),
    ('BOM Followup', 'Transaction', 'BomFollowupController'),
    ('Create Indent', 'Transaction', 'IndentController'),
    ('Indent Approval', 'Transaction', 'IndentApprovalController'),
    ('Sales Order', 'Transaction', 'SalesOrderController'),
    ('Sales Order Approval', 'Transaction', 'SoApprovalController'),
    ('Generate Purchase Order', 'Transaction', 'PurchaseOrderController'),
    ('Release Purchase Order', 'Transaction', 'PoApprovalController'),
    ('PO Advance Entry', 'Transaction', 'PurchaseOrderAdvanceController'),
    ('Gate Entry', 'Transaction', 'GateEntryController'),
    ('Material Receipt', 'Transaction', 'MaterialReceiptController'),
    ('Stock Transfer', 'Transaction', 'StockTransferController'),
    ('Issue Manager', 'Transaction', 'IssueManagerController'),
    ('Material Return', 'Transaction', 'MaterialReturnController')
) AS source (ModuleName, ModuleGroup, ControllerName)
ON target.ControllerName = source.ControllerName
WHEN MATCHED THEN
    UPDATE SET target.ModuleName = source.ModuleName, target.ModuleGroup = source.ModuleGroup
WHEN NOT MATCHED THEN
    INSERT (ModuleName, ModuleGroup, ControllerName)
    VALUES (source.ModuleName, source.ModuleGroup, source.ControllerName);
";

            await conn.ExecuteAsync(bootstrapSql, commandTimeout: 45);
        }
    }
}

using System.Collections.Generic;
using MMSERP.Api.Models;

namespace MMSERP.Api.Config
{
    /// <summary>
    /// ============================================================================
    /// CENTRAL MULTI-TENANT DATABASE & USER REGISTRY (SINGLE SOURCE OF TRUTH)
    /// ============================================================================
    /// Scales seamlessly from 3 to 100+ client SQL Server databases.
    ///
    /// HOW TO ADD A NEW CLIENT DATABASE (#4 .. #100):
    /// 1. Copy one TenantDefinition block below and set a unique TenantId, Server,
    ///    Port, Database, DbUser, and DbPasswordEnvVar (e.g., "DB_PASS_CLIENT4").
    /// 2. Add the SQL password on Render Dashboard -> Environment -> DB_PASS_CLIENT4.
    ///    (NEVER commit raw SQL passwords to this file or appsettings.json!)
    /// 3. Generate BCrypt hashes for the tenant's 1 Default Admin + standard users:
    ///      dotnet run --project backend/MMSERP.Api.csproj -- --hash-password "YourPasswordHere"
    /// 4. Deploy! RBAC tables (Roles/Modules/Actions/TenantUserAssignments) bootstrap
    ///    automatically inside the new client database on first access.
    /// ============================================================================
    /// </summary>
    public static class TenantRegistry
    {
        public static IReadOnlyList<TenantDefinition> Tenants { get; } = new List<TenantDefinition>
        {
            // ====================================================================
            // TENANT 1: CMC (219.91.133.75:1433 -> CMC18_SQL)
            // Render Env Var Required: DB_PASS_CMC
            // ====================================================================
            new()
            {
                TenantId         = "cmc",
                DisplayName      = "CMC",
                CompanyName      = "CMC",
                LocationCode     = "CMC18_SQL",
                Server           = "219.91.133.75",
                Port             = 1433,
                Database         = "CMC18_SQL",
                DbUser           = "sa",
                DbPasswordEnvVar = "DB_PASS_CMC",
                IsActive         = true,
                Users = new List<TenantUserDefinition>
                {
                    new()
                    {
                        UserId       = 101,
                        Username     = "cmc_admin",
                        DisplayName  = "CMC Admin",
                        Email        = "admin@cmc.ntmms.local",
                        PasswordHash = "$2a$11$YPWt21vTut7heI/tiXIjo.Lwc.HfJf7L4KMRIIvP1WqiXGhgsahee",
                        IsAdmin      = true,
                        IsActive     = true
                    },
                    new()
                    {
                        UserId       = 102,
                        Username     = "cmc_user1",
                        DisplayName  = "CMC User 1",
                        Email        = "user1@cmc.ntmms.local",
                        PasswordHash = "$2a$11$aEitWZMtHWroIjkG4KnF4e9kQPpkEjW3B68dk0wlUhUj2n5BoaP36",
                        IsAdmin      = false,
                        IsActive     = true
                    },
                    new()
                    {
                        UserId       = 103,
                        Username     = "cmc_user2",
                        DisplayName  = "CMC User 2",
                        Email        = "user2@cmc.ntmms.local",
                        PasswordHash = "$2a$11$Jca5S4SYpXsccXPQP/gctOJ9jae6IpyWoq4tPbhG/8u79pebDdGxi",
                        IsAdmin      = false,
                        IsActive     = true
                    }
                }
            },

            // ====================================================================
            // TENANT 2: MEERA (103.59.57.250:1435 -> MCMSL18_SQL)
            // Render Env Var Required: DB_PASS_MEERA
            // ====================================================================
            new()
            {
                TenantId         = "meera",
                DisplayName      = "Meera",
                CompanyName      = "MEERA",
                LocationCode     = "MCMSL18_SQL",
                Server           = "103.59.57.250",
                Port             = 1435,
                Database         = "MCMSL18_SQL",
                DbUser           = "sa",
                DbPasswordEnvVar = "DB_PASS_MEERA",
                IsActive         = true,
                Users = new List<TenantUserDefinition>
                {
                    new()
                    {
                        UserId       = 201,
                        Username     = "meera_admin",
                        DisplayName  = "Meera Admin",
                        Email        = "admin@meera.ntmms.local",
                        PasswordHash = "$2a$11$vhH3mXsKVPyHI6qWinbvrutXGtJshmrt7Es7xPg4iD6QelyUYHD8W",
                        IsAdmin      = true,
                        IsActive     = true
                    },
                    new()
                    {
                        UserId       = 202,
                        Username     = "meera_user1",
                        DisplayName  = "Meera User 1",
                        Email        = "user1@meera.ntmms.local",
                        PasswordHash = "$2a$11$R/MK68ctvFYeM47NAqyoHuRxIPCLioPzzV0C2EI5/C7jeGmX8PBA2",
                        IsAdmin      = false,
                        IsActive     = true
                    },
                    new()
                    {
                        UserId       = 203,
                        Username     = "meera_user2",
                        DisplayName  = "Meera User 2",
                        Email        = "user2@meera.ntmms.local",
                        PasswordHash = "$2a$11$k4mA0vhvuh6Y/Pk8vREmB.PgIHDcb.eRsrGBMaSDiVgQvcDMza1W6",
                        IsAdmin      = false,
                        IsActive     = true
                    }
                }
            },

            // ====================================================================
            // TENANT 3: LWHL (43.228.126.198:1433 -> LWHL24_SQL)
            // Render Env Var Required: DB_PASS_LWHL
            // ====================================================================
            new()
            {
                TenantId         = "lwhl",
                DisplayName      = "LWHL",
                CompanyName      = "LWHL",
                LocationCode     = "LWHL24_SQL",
                Server           = "43.228.126.198",
                Port             = 1433,
                Database         = "LWHL24_SQL",
                DbUser           = "sa",
                DbPasswordEnvVar = "DB_PASS_LWHL",
                IsActive         = true,
                Users = new List<TenantUserDefinition>
                {
                    new()
                    {
                        UserId       = 301,
                        Username     = "lwhl_admin",
                        DisplayName  = "LWHL Admin",
                        Email        = "admin@lwhl.ntmms.local",
                        PasswordHash = "$2a$11$komGZwT3B6GR7/X4p7cXZuhLhqG923MguxNLvlxHFgY2C/dtF8iTG",
                        IsAdmin      = true,
                        IsActive     = true
                    },
                    new()
                    {
                        UserId       = 302,
                        Username     = "lwhl_user1",
                        DisplayName  = "LWHL User 1",
                        Email        = "user1@lwhl.ntmms.local",
                        PasswordHash = "$2a$11$Yl59X6pvm4dXofGvQ3WgfO2T4r/ZAcD6lB.qiXQjcQJIOOdM5CxYi",
                        IsAdmin      = false,
                        IsActive     = true
                    },
                    new()
                    {
                        UserId       = 303,
                        Username     = "lwhl_user2",
                        DisplayName  = "LWHL User 2",
                        Email        = "user2@lwhl.ntmms.local",
                        PasswordHash = "$2a$11$ESDys2J6dBM.7PK0/xBrwe3296duc77XPPe5livAqQ/DFExaXPwZu",
                        IsAdmin      = false,
                        IsActive     = true
                    }
                }
            }
        };
    }
}

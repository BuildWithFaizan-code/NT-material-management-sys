using System;
using System.Collections.Generic;
using System.Linq;
using System.Security.Cryptography;
using System.Text;
using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;
using MMSERP.Api.Config;
using MMSERP.Api.Models;

namespace MMSERP.Api.Services
{
    public interface ITenantRegistry
    {
        int TotalTenantCount { get; }
        int ConfiguredTenantCount { get; }
        IReadOnlyCollection<ResolvedTenantInfo> GetAllTenants();
        ResolvedTenantInfo? GetTenantById(string tenantId);
        ResolvedTenantUser? FindUserByIdentifier(string usernameOrEmail);
        ResolvedTenantUser? GetUserByTenantAndId(string tenantId, int userId);
    }

    /// <summary>
    /// Singleton in-memory registry built once at startup from TenantRegistry.Tenants.
    /// Provides O(1) tenant and user resolution, fail-fast configuration validation,
    /// Render-env-var-strict SQL password resolution, and 100-database connection pool tuning.
    /// </summary>
    public sealed class TenantRegistryService : ITenantRegistry
    {
        private readonly Dictionary<string, ResolvedTenantInfo> _tenantsById;
        private readonly Dictionary<string, ResolvedTenantUser> _usersByUsername;
        private readonly Dictionary<string, ResolvedTenantUser> _usersByEmail;
        private readonly Dictionary<(string TenantId, int UserId), ResolvedTenantUser> _usersByTenantAndId;

        public TenantRegistryService(
            IConfiguration configuration,
            IHostEnvironment environment,
            ILogger<TenantRegistryService> logger)
        {
            _tenantsById = new Dictionary<string, ResolvedTenantInfo>(StringComparer.OrdinalIgnoreCase);
            _usersByUsername = new Dictionary<string, ResolvedTenantUser>(StringComparer.OrdinalIgnoreCase);
            _usersByEmail = new Dictionary<string, ResolvedTenantUser>(StringComparer.OrdinalIgnoreCase);
            _usersByTenantAndId = new Dictionary<(string, int), ResolvedTenantUser>();

            var definitions = TenantRegistry.Tenants;
            if (definitions == null || definitions.Count == 0)
            {
                throw new InvalidOperationException(
                    "FATAL STARTUP ERROR: TenantRegistry.Tenants is empty. Configure at least one tenant database.");
            }

            foreach (var def in definitions)
            {
                ValidateTenantDefinition(def);

                var tenantId = def.TenantId.Trim().ToLowerInvariant();
                if (_tenantsById.ContainsKey(tenantId))
                {
                    throw new InvalidOperationException(
                        $"FATAL STARTUP ERROR: Duplicate TenantId '{tenantId}' in TenantRegistry.");
                }

                // Resolve SQL password strictly from environment variables (Production),
                // allowing gitignored appsettings.Local.json / user-secrets fallback ONLY in Development.
                var sqlPassword = Environment.GetEnvironmentVariable(def.DbPasswordEnvVar);
                if (string.IsNullOrWhiteSpace(sqlPassword) && environment.IsDevelopment())
                {
                    sqlPassword = configuration[def.DbPasswordEnvVar];
                }

                string? connectionString = null;
                bool isConnConfigured = false;
                if (!string.IsNullOrWhiteSpace(sqlPassword))
                {
                    connectionString = BuildPooledConnectionString(def, sqlPassword);
                    isConnConfigured = true;
                }
                else
                {
                    logger.LogWarning(
                        "Tenant '{TenantId}' ({Database}) is missing SQL password environment variable '{EnvVar}'. " +
                        "Logins for this tenant will return 503 until '{EnvVar}' is configured.",
                        tenantId, def.Database, def.DbPasswordEnvVar, def.DbPasswordEnvVar);
                }

                var resolvedUsers = new List<ResolvedTenantUser>();
                var localUserIds = new HashSet<int>();

                foreach (var u in def.Users)
                {
                    ValidateUserDefinition(tenantId, u);

                    if (!localUserIds.Add(u.UserId))
                    {
                        throw new InvalidOperationException(
                            $"FATAL STARTUP ERROR: Duplicate UserId {u.UserId} inside tenant '{tenantId}'.");
                    }

                    var username = u.Username.Trim();
                    var email = u.Email.Trim();

                    if (_usersByUsername.ContainsKey(username))
                    {
                        throw new InvalidOperationException(
                            $"FATAL STARTUP ERROR: Duplicate Username '{username}' across tenants in TenantRegistry. " +
                            "Usernames must be globally unique across all databases.");
                    }

                    if (!string.IsNullOrWhiteSpace(email) && _usersByEmail.ContainsKey(email))
                    {
                        throw new InvalidOperationException(
                            $"FATAL STARTUP ERROR: Duplicate Email '{email}' across tenants in TenantRegistry.");
                    }

                    var resolvedUser = new ResolvedTenantUser
                    {
                        UserId = u.UserId,
                        TenantId = tenantId,
                        Username = username,
                        DisplayName = string.IsNullOrWhiteSpace(u.DisplayName) ? username : u.DisplayName.Trim(),
                        Email = email,
                        PasswordHash = u.PasswordHash.Trim(),
                        PasswordVersion = ComputePasswordVersion(u.PasswordHash.Trim()),
                        IsAdmin = u.IsAdmin,
                        IsActive = u.IsActive
                    };

                    resolvedUsers.Add(resolvedUser);
                    _usersByUsername[username] = resolvedUser;
                    if (!string.IsNullOrWhiteSpace(email))
                    {
                        _usersByEmail[email] = resolvedUser;
                    }
                    _usersByTenantAndId[(tenantId, resolvedUser.UserId)] = resolvedUser;
                }

                var resolvedTenant = new ResolvedTenantInfo
                {
                    TenantId = tenantId,
                    DisplayName = string.IsNullOrWhiteSpace(def.DisplayName) ? tenantId.ToUpperInvariant() : def.DisplayName.Trim(),
                    CompanyName = string.IsNullOrWhiteSpace(def.CompanyName) ? def.Database.Trim() : def.CompanyName.Trim(),
                    LocationCode = string.IsNullOrWhiteSpace(def.LocationCode) ? def.Database.Trim() : def.LocationCode.Trim(),
                    Server = def.Server.Trim(),
                    Port = def.Port,
                    Database = def.Database.Trim(),
                    IsActive = def.IsActive,
                    IsConnectionConfigured = isConnConfigured,
                    ConnectionString = connectionString,
                    Users = resolvedUsers
                };

                _tenantsById[tenantId] = resolvedTenant;
            }

            logger.LogInformation(
                "[TENANT REGISTRY] Loaded {Total} tenants ({Configured} ready with SQL credentials, {Users} total users).",
                TotalTenantCount, ConfiguredTenantCount, _usersByUsername.Count);
        }

        public int TotalTenantCount => _tenantsById.Count;

        public int ConfiguredTenantCount => _tenantsById.Values.Count(t => t.IsActive && t.IsConnectionConfigured);

        public IReadOnlyCollection<ResolvedTenantInfo> GetAllTenants() => _tenantsById.Values;

        public ResolvedTenantInfo? GetTenantById(string tenantId)
        {
            if (string.IsNullOrWhiteSpace(tenantId)) return null;
            return _tenantsById.TryGetValue(tenantId.Trim(), out var tenant) ? tenant : null;
        }

        public ResolvedTenantUser? FindUserByIdentifier(string usernameOrEmail)
        {
            if (string.IsNullOrWhiteSpace(usernameOrEmail)) return null;
            var key = usernameOrEmail.Trim();
            if (_usersByUsername.TryGetValue(key, out var byUser)) return byUser;
            if (_usersByEmail.TryGetValue(key, out var byEmail)) return byEmail;
            return null;
        }

        public ResolvedTenantUser? GetUserByTenantAndId(string tenantId, int userId)
        {
            if (string.IsNullOrWhiteSpace(tenantId)) return null;
            return _usersByTenantAndId.TryGetValue((tenantId.Trim().ToLowerInvariant(), userId), out var user)
                ? user
                : null;
        }

        private static string BuildPooledConnectionString(TenantDefinition def, string password)
        {
            // Tuned for 100+ database scalability on a single Render web service:
            // - MinPoolSize = 0 so idle databases hold ZERO open sockets
            // - MaxPoolSize = 20 per tenant to bound memory & file descriptors
            // - ConnectTimeout = 15s + retry so offline RDP servers fail fast without hanging
            var sb = new SqlConnectionStringBuilder
            {
                DataSource = $"tcp:{def.Server.Trim()},{def.Port}",
                InitialCatalog = def.Database.Trim(),
                UserID = def.DbUser.Trim(),
                Password = password,
                TrustServerCertificate = true,
                Pooling = true,
                MinPoolSize = 0,
                MaxPoolSize = 20,
                ConnectTimeout = 15,
                ConnectRetryCount = 2,
                ConnectRetryInterval = 2
            };
            return sb.ConnectionString;
        }

        private static void ValidateTenantDefinition(TenantDefinition def)
        {
            if (string.IsNullOrWhiteSpace(def.TenantId))
                throw new InvalidOperationException("FATAL STARTUP ERROR: TenantDefinition.TenantId cannot be empty.");
            if (string.IsNullOrWhiteSpace(def.Server))
                throw new InvalidOperationException($"FATAL STARTUP ERROR: Tenant '{def.TenantId}' is missing Server.");
            if (def.Port <= 0 || def.Port > 65535)
                throw new InvalidOperationException($"FATAL STARTUP ERROR: Tenant '{def.TenantId}' has invalid Port {def.Port}.");
            if (string.IsNullOrWhiteSpace(def.Database))
                throw new InvalidOperationException($"FATAL STARTUP ERROR: Tenant '{def.TenantId}' is missing Database.");
            if (string.IsNullOrWhiteSpace(def.DbUser))
                throw new InvalidOperationException($"FATAL STARTUP ERROR: Tenant '{def.TenantId}' is missing DbUser.");
            if (string.IsNullOrWhiteSpace(def.DbPasswordEnvVar))
                throw new InvalidOperationException($"FATAL STARTUP ERROR: Tenant '{def.TenantId}' is missing DbPasswordEnvVar.");
        }

        private static void ValidateUserDefinition(string tenantId, TenantUserDefinition u)
        {
            if (u.UserId <= 0)
                throw new InvalidOperationException($"FATAL STARTUP ERROR: User '{u.Username}' in tenant '{tenantId}' must have UserId > 0.");
            if (string.IsNullOrWhiteSpace(u.Username))
                throw new InvalidOperationException($"FATAL STARTUP ERROR: UserId {u.UserId} in tenant '{tenantId}' is missing Username.");
            if (string.IsNullOrWhiteSpace(u.PasswordHash) ||
                (!u.PasswordHash.StartsWith("$2a$") && !u.PasswordHash.StartsWith("$2b$") && !u.PasswordHash.StartsWith("$2y$")) ||
                u.PasswordHash.Length < 59)
            {
                throw new InvalidOperationException(
                    $"FATAL STARTUP ERROR: User '{u.Username}' in tenant '{tenantId}' does not have a valid BCrypt PasswordHash. " +
                    "Generate one via: dotnet run --project backend/MMSERP.Api.csproj -- --hash-password \"<password>\"");
            }
        }

        private static string ComputePasswordVersion(string passwordHash)
        {
            var bytes = SHA256.HashData(Encoding.UTF8.GetBytes(passwordHash));
            return Convert.ToHexString(bytes)[..12];
        }
    }
}

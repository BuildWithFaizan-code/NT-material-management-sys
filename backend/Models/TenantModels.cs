using System;
using System.Collections.Generic;

namespace MMSERP.Api.Models
{
    /// <summary>
    /// Declarative configuration for a single client SQL Server database (tenant)
    /// and its centrally managed login accounts.
    /// SQL database passwords are NEVER stored here — only the environment variable
    /// name holding the password (e.g., "DB_PASS_CMC").
    /// </summary>
    public sealed class TenantDefinition
    {
        public string TenantId { get; init; } = string.Empty;
        public string DisplayName { get; init; } = string.Empty;
        public string CompanyName { get; init; } = string.Empty;
        public string LocationCode { get; init; } = string.Empty;
        public string Server { get; init; } = string.Empty;
        public int Port { get; init; } = 1433;
        public string Database { get; init; } = string.Empty;
        public string DbUser { get; init; } = "sa";

        /// <summary>
        /// Name of the Render environment variable (or appsettings.Local.json key in dev)
        /// that stores this tenant's SQL Server password.
        /// </summary>
        public string DbPasswordEnvVar { get; init; } = string.Empty;

        public bool IsActive { get; init; } = true;
        public List<TenantUserDefinition> Users { get; init; } = new();
    }

    /// <summary>
    /// Declarative configuration for a centrally managed user bound to exactly one tenant.
    /// Passwords are stored exclusively as BCrypt hashes (work factor 11).
    /// </summary>
    public sealed class TenantUserDefinition
    {
        public int UserId { get; init; }
        public string Username { get; init; } = string.Empty;
        public string DisplayName { get; init; } = string.Empty;
        public string Email { get; init; } = string.Empty;
        public string PasswordHash { get; init; } = string.Empty;

        /// <summary>
        /// True ONLY for the tenant's single default administrator who manages
        /// roles and permissions for that tenant's standard users.
        /// </summary>
        public bool IsAdmin { get; init; }

        public bool IsActive { get; init; } = true;
    }

    /// <summary>
    /// Immutable runtime representation of a validated tenant, including its
    /// pooled SQL Server connection string (if the password env var is configured).
    /// </summary>
    public sealed class ResolvedTenantInfo
    {
        public string TenantId { get; init; } = string.Empty;
        public string DisplayName { get; init; } = string.Empty;
        public string CompanyName { get; init; } = string.Empty;
        public string LocationCode { get; init; } = string.Empty;
        public string Server { get; init; } = string.Empty;
        public int Port { get; init; }
        public string Database { get; init; } = string.Empty;
        public bool IsActive { get; init; }
        public bool IsConnectionConfigured { get; init; }
        public string? ConnectionString { get; init; }
        public IReadOnlyList<ResolvedTenantUser> Users { get; init; } = Array.Empty<ResolvedTenantUser>();
    }

    /// <summary>
    /// Immutable runtime representation of a user bound to a ResolvedTenantInfo,
    /// including a short PasswordVersion fingerprint used for instant token invalidation
    /// whenever a password hash is rotated in TenantRegistry.cs.
    /// </summary>
    public sealed class ResolvedTenantUser
    {
        public int UserId { get; init; }
        public string TenantId { get; init; } = string.Empty;
        public string Username { get; init; } = string.Empty;
        public string DisplayName { get; init; } = string.Empty;
        public string Email { get; init; } = string.Empty;
        public string PasswordHash { get; init; } = string.Empty;
        public string PasswordVersion { get; init; } = string.Empty;
        public bool IsAdmin { get; init; }
        public bool IsActive { get; init; }
    }
}

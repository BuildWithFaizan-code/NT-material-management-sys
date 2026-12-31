using System;
using System.Threading;
using Microsoft.Data.SqlClient;
using MMSERP.Api.Models;

namespace MMSERP.Api.Common
{
    /// <summary>
    /// AsyncLocal ambient mirror of the active HTTP request's verified tenant.
    /// Set and cleared exclusively by TenantResolutionMiddleware inside try/finally.
    /// Allows static helpers (CompanyConfigHelper, DbConnectionHelper) to resolve
    /// per-tenant values safely without static cross-tenant caching.
    /// </summary>
    public static class TenantAmbient
    {
        private static readonly AsyncLocal<ResolvedTenantInfo?> _current = new();

        public static ResolvedTenantInfo? Current
        {
            get => _current.Value;
            set => _current.Value = value;
        }
    }
    /// <summary>
    /// Scoped per-HTTP-request container holding the authenticated caller's
    /// verified tenant and user definition. Populated exclusively by
    /// TenantResolutionMiddleware from the signed JWT claims.
    /// </summary>
    public interface ITenantContext
    {
        ResolvedTenantInfo? CurrentTenant { get; }
        ResolvedTenantUser? CurrentUser { get; }
        string? TenantId { get; }
        bool IsResolved { get; }
        void SetTenant(ResolvedTenantInfo tenant, ResolvedTenantUser? user = null);
    }

    public sealed class TenantContext : ITenantContext
    {
        public ResolvedTenantInfo? CurrentTenant { get; private set; }
        public ResolvedTenantUser? CurrentUser { get; private set; }
        public string? TenantId => CurrentTenant?.TenantId;
        public bool IsResolved => CurrentTenant != null;

        public void SetTenant(ResolvedTenantInfo tenant, ResolvedTenantUser? user = null)
        {
            CurrentTenant = tenant ?? throw new ArgumentNullException(nameof(tenant));
            CurrentUser = user;
        }
    }

    /// <summary>
    /// Fail-closed scoped database connection factory.
    /// Guarantees every repository query executes strictly against the
    /// authenticated user's assigned SQL Server database — never a global default.
    /// </summary>
    public interface ITenantConnectionFactory
    {
        string TenantId { get; }
        string CompanyName { get; }
        string LocationCode { get; }
        string DatabaseName { get; }
        string GetConnectionString();
        SqlConnection CreateConnection();
    }

    public sealed class TenantConnectionFactory : ITenantConnectionFactory
    {
        private readonly ITenantContext _tenantContext;

        public TenantConnectionFactory(ITenantContext tenantContext)
        {
            _tenantContext = tenantContext;
        }

        private ResolvedTenantInfo RequireTenant()
        {
            var tenant = _tenantContext.CurrentTenant;
            if (tenant == null)
            {
                throw new UnauthorizedAccessException(
                    "Access denied: No active tenant context resolved for this request.");
            }

            if (!tenant.IsActive)
            {
                throw new UnauthorizedAccessException(
                    $"Access denied: Tenant '{tenant.TenantId}' is inactive.");
            }

            if (!tenant.IsConnectionConfigured || string.IsNullOrWhiteSpace(tenant.ConnectionString))
            {
                throw new InvalidOperationException(
                    $"Tenant '{tenant.TenantId}' database password environment variable is not configured on this server.");
            }

            return tenant;
        }

        public string TenantId => RequireTenant().TenantId;
        public string CompanyName => RequireTenant().CompanyName;
        public string LocationCode => RequireTenant().LocationCode;
        public string DatabaseName => RequireTenant().Database;

        public string GetConnectionString() => RequireTenant().ConnectionString!;

        public SqlConnection CreateConnection() => new SqlConnection(GetConnectionString());
    }
}

using Microsoft.Extensions.Configuration;

namespace MMSERP.Api.Common;

/// <summary>
/// Fail-closed multi-tenant connection string resolver.
/// Resolves strictly from the current authenticated request's verified tenant context
/// (TenantAmbient.Current). There is NO global static connection string cache and
/// NO fallback to a default database, preventing any cross-tenant data leakage.
/// </summary>
public static class DbConnectionHelper
{
    public static string ResolveConnectionString(IConfiguration configuration)
    {
        var tenant = TenantAmbient.Current;
        if (tenant == null)
        {
            throw new UnauthorizedAccessException(
                "Access denied: No active tenant database context resolved for this request.");
        }

        if (!tenant.IsActive || !tenant.IsConnectionConfigured || string.IsNullOrWhiteSpace(tenant.ConnectionString))
        {
            throw new InvalidOperationException(
                $"Tenant '{tenant.TenantId}' database is inactive or its password environment variable is not configured.");
        }

        return tenant.ConnectionString;
    }
}

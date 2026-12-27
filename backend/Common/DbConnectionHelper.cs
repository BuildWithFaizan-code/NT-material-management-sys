using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Configuration;

namespace MMSERP.Api.Common;

public static class DbConnectionHelper
{
    private static string? _cachedConnectionString;

    /// <summary>
    /// Safely resolves the database connection string. Environment-variable-first ordering
    /// is deliberate: appsettings.json is committed to source control and must never be the
    /// effective source of a real secret, even as a fallback that could accidentally get populated.
    /// The CONNECTION_STRING environment variable is the authoritative source of truth in all
    /// deployed environments. Fallback to configuration.GetConnectionString("DefaultConnection")
    /// is retained strictly for local development via appsettings.Development.json (or appsettings.Local.json).
    /// Also ensures SQL connection pooling is enabled with warm pool sizing for low-latency WAN queries.
    /// </summary>
    public static string ResolveConnectionString(IConfiguration configuration)
    {
        if (!string.IsNullOrEmpty(_cachedConnectionString))
        {
            return _cachedConnectionString;
        }

        var connStr = Environment.GetEnvironmentVariable("CONNECTION_STRING");
        if (string.IsNullOrWhiteSpace(connStr))
        {
            connStr = configuration.GetConnectionString("DefaultConnection");
        }

        if (string.IsNullOrWhiteSpace(connStr))
        {
            throw new InvalidOperationException(
                "Database connection string is unconfigured or empty. " +
                "Please configure 'ConnectionStrings:DefaultConnection' in appsettings.Development.json (or appsettings.Local.json) " +
                "or set the 'CONNECTION_STRING' environment variable.");
        }

        try
        {
            var sb = new SqlConnectionStringBuilder(connStr.Trim())
            {
                Pooling = true
            };
            if (sb.MinPoolSize < 4) sb.MinPoolSize = 4;
            if (sb.MaxPoolSize < 100) sb.MaxPoolSize = 100;
            _cachedConnectionString = sb.ConnectionString;
            return _cachedConnectionString;
        }
        catch
        {
            _cachedConnectionString = connStr.Trim();
            return _cachedConnectionString;
        }
    }
}

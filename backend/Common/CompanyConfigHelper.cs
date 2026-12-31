using System;
using Microsoft.Extensions.Configuration;

namespace MMSERP.Api.Common
{
    public static class CompanyConfigHelper
    {
        private const string DefaultCompanyName = "NEWTECHINFOSOL";
        private const string DefaultLocationCode = "NT_MMS";

        /// <summary>
        /// Resolves the active tenant's CompanyName first (from verified JWT tenant context),
        /// falling back to environment/config only if called outside a tenant context.
        /// </summary>
        public static string ResolveCompanyName(IConfiguration configuration)
        {
            var tenantCompany = TenantAmbient.Current?.CompanyName;
            if (!string.IsNullOrWhiteSpace(tenantCompany))
            {
                return tenantCompany.Trim();
            }

            var companyName = Environment.GetEnvironmentVariable("COMPANY_NAME")
                ?? configuration["COMPANY_NAME"]
                ?? configuration["CompanyName"];

            return string.IsNullOrWhiteSpace(companyName) ? DefaultCompanyName : companyName.Trim();
        }

        /// <summary>
        /// Resolves the active tenant's LocationCode (DB tag) first (from verified JWT tenant context),
        /// falling back to environment/config only if called outside a tenant context.
        /// </summary>
        public static string ResolveLocationCode(IConfiguration configuration)
        {
            var tenantLocation = TenantAmbient.Current?.LocationCode;
            if (!string.IsNullOrWhiteSpace(tenantLocation))
            {
                return tenantLocation.Trim();
            }

            var locCode = Environment.GetEnvironmentVariable("LOCATION_CODE")
                ?? configuration["LOCATION_CODE"]
                ?? configuration["LocationCode"];

            return string.IsNullOrWhiteSpace(locCode) ? DefaultLocationCode : locCode.Trim();
        }
    }
}

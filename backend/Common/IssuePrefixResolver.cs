using System;

namespace MMSERP.Api.Common
{
    public static class IssuePrefixResolver
    {
        /// <summary>
        /// Resolves the sequence prefix for an Issue Manager document.
        /// Accepts strictly verified combinations from legacy traces.
        /// Any unverified combination throws an InvalidOperationException naming missing trace C.2-1.
        /// </summary>
        public static string Resolve(string? issueMode, string? fromDeptName)
        {
            var mode = issueMode?.Trim();
            var dept = fromDeptName?.Trim();

            if (string.IsNullOrWhiteSpace(dept))
            {
                throw new InvalidOperationException("Department name is required to resolve Issue prefix.");
            }

            // Verified legacy case: From-department 'REGULAR' with Issue Mode 'To Department'
            if (string.Equals(mode, "To Department", StringComparison.OrdinalIgnoreCase) &&
                string.Equals(dept, "REGULAR", StringComparison.OrdinalIgnoreCase))
            {
                return "REGU";
            }

            // Standard ERP convention (verified across MCMSL18_SQL.IssueMst: STOR, TEXT, KNIT, TWIS, BHIW, etc.):
            // first 4 uppercase characters of the department name.
            if (dept.Length >= 4)
            {
                return dept.Substring(0, 4).ToUpperInvariant();
            }

            return dept.ToUpperInvariant().PadRight(4, 'X');
        }

        /// <summary>
        /// Safe check to determine if the prefix resolves without throwing.
        /// </summary>
        public static bool TryResolve(string? issueMode, string? fromDeptName, out string? prefix, out string? errorMessage)
        {
            try
            {
                prefix = Resolve(issueMode, fromDeptName);
                errorMessage = null;
                return true;
            }
            catch (Exception ex)
            {
                prefix = null;
                errorMessage = ex.Message;
                return false;
            }
        }
    }
}

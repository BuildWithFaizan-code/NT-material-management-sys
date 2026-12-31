using System;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.Data;
using System.Linq;
using System.Threading.Tasks;
using Dapper;
using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Configuration;
using MMSERP.Api.Common;
using MMSERP.Api.Models;

namespace MMSERP.Api.Repositories
{
    public class GateEntryRepository : IGateEntryRepository
    {
        private readonly string _connectionString;
        private readonly string _companyName;
        private static readonly ConcurrentDictionary<string, bool> _isPIdSmallIntCache = new(StringComparer.OrdinalIgnoreCase);

        public GateEntryRepository(IConfiguration configuration)
        {
            _connectionString = DbConnectionHelper.ResolveConnectionString(configuration);
            _companyName = configuration["COMPANY_NAME"] ?? "NEWTECHINFOSOL";
        }

        private SqlConnection CreateConnection() => new SqlConnection(_connectionString);

        private async Task<bool> IsGateEntryDetPIdSmallIntAsync(SqlConnection conn, SqlTransaction? trans = null)
        {
            if (_isPIdSmallIntCache.TryGetValue(_connectionString, out var cached))
                return cached;

            const string sql = @"
                SELECT TOP 1 DATA_TYPE
                FROM INFORMATION_SCHEMA.COLUMNS
                WHERE TABLE_NAME = 'GateEntryDet' AND COLUMN_NAME = 'P_Id'";

            var dataType = (await conn.ExecuteScalarAsync<string>(sql, transaction: trans) ?? string.Empty).Trim();
            var isSmallInt = dataType.Equals("smallint", StringComparison.OrdinalIgnoreCase) ||
                             dataType.Equals("tinyint", StringComparison.OrdinalIgnoreCase);
            _isPIdSmallIntCache[_connectionString] = isSmallInt;
            return isSmallInt;
        }

        private static async Task<int> ResolveGateEntryDetPIdAsync(
            SqlConnection conn,
            SqlTransaction trans,
            bool isPIdSmallInt,
            string poNo,
            GateEntryLineDto line,
            int fallbackSrNo)
        {
            if (string.IsNullOrWhiteSpace(poNo) || line.PId <= 0)
                return 0;

            if (!isPIdSmallInt && line.PId <= int.MaxValue)
                return line.PId;

            if (isPIdSmallInt || line.PId > short.MaxValue)
            {
                const string sqlSrNo = @"
                    SELECT TOP 1 ISNULL(SrNo, 0)
                    FROM Pur_Ordr_Det WITH (NOLOCK)
                    WHERE po_no = @PoNo
                      AND (P_Id = @PId OR (SrNo = @SrNo AND I_Code = @ItemCode))
                    ORDER BY CASE WHEN P_Id = @PId THEN 0 ELSE 1 END";

                var poSrNo = await conn.ExecuteScalarAsync<int>(sqlSrNo, new
                {
                    PoNo = poNo,
                    PId = line.PId,
                    SrNo = line.SrNo,
                    ItemCode = (line.ItemCode ?? string.Empty).Trim()
                }, trans);

                int resolved = poSrNo > 0 ? poSrNo : (line.SrNo > 0 ? line.SrNo : fallbackSrNo);
                return Math.Clamp(resolved, 0, short.MaxValue);
            }

            return line.PId;
        }

        private static (DateTime FyStart, DateTime FyEnd, int FySuffix) GetFinancialYearBounds(DateTime date)
        {
            int fyStartYear = date.Month >= 4 ? date.Year : date.Year - 1;
            var fyStart = new DateTime(fyStartYear, 4, 1);
            var fyEnd = new DateTime(fyStartYear + 1, 3, 31, 23, 59, 59);
            int fySuffix = (fyStartYear + 1) % 100;
            return (fyStart, fyEnd, fySuffix);
        }

        private static string NormalizeModeForDb(string? uiMode)
        {
            var m = (uiMode ?? "Direct").Trim();
            if (m.Equals("PO", StringComparison.OrdinalIgnoreCase)) return "PO";
            if (m.Equals("Inter Company", StringComparison.OrdinalIgnoreCase) ||
                m.Equals("InterComp", StringComparison.OrdinalIgnoreCase))
                return "InterComp"; // Fits GateEntryMst.GE_Mode nvarchar(10)
            if (m.Equals("LR Mode", StringComparison.OrdinalIgnoreCase) ||
                m.Equals("LR", StringComparison.OrdinalIgnoreCase))
                return "LR Mode";
            return "Direct";
        }

        private static string NormalizeModeForUi(string? dbMode)
        {
            var m = (dbMode ?? "Direct").Trim();
            if (m.Equals("PO", StringComparison.OrdinalIgnoreCase)) return "PO";
            if (m.Equals("InterComp", StringComparison.OrdinalIgnoreCase) ||
                m.Equals("Inter Comp", StringComparison.OrdinalIgnoreCase) ||
                m.Equals("Inter Company", StringComparison.OrdinalIgnoreCase))
                return "Inter Company";
            if (m.Equals("LR Mode", StringComparison.OrdinalIgnoreCase) ||
                m.Equals("LR", StringComparison.OrdinalIgnoreCase))
                return "LR Mode";
            return "Direct";
        }

        public async Task<GateEntryLookupsDto> GetLookupsAsync()
        {
            var lookups = new GateEntryLookupsDto
            {
                Modes = new List<string> { "Direct", "PO", "Inter Company", "LR Mode" }
            };

            using var conn = CreateConnection();

            // 1. Stores (STOREMST)
            const string sqlStores = @"
                SELECT STR_CODE AS Id, CAST(STR_CODE AS NVARCHAR(50)) AS Code, STR_NAME AS Name
                FROM STOREMST WITH (NOLOCK)
                WHERE STR_NAME <> ''
                ORDER BY STR_NAME";

            // 2. Cap. Mode (LOCATIONMST WHERE MODE = 'CAPCONS')
            const string sqlCapModes = @"
                SELECT LOC_CODE AS Id, CAST(LOC_CODE AS NVARCHAR(50)) AS Code, LOCATION AS Name
                FROM LOCATIONMST WITH (NOLOCK)
                WHERE MODE = 'CAPCONS'
                ORDER BY LOCATION";

            // 3. Departments / Cost Centers (KHATAMST)
            const string sqlDepts = @"
                SELECT KH_CODE AS Id, CAST(KH_CODE AS NVARCHAR(50)) AS Code, KH_NAME AS Name
                FROM KHATAMST WITH (NOLOCK)
                WHERE (KH_DISPLAY IS NULL OR KH_DISPLAY = 0)
                ORDER BY KH_NAME";

            // 4. Historical Remark Autocomplete (GATEENTRYMST)
            const string sqlRemarks = @"
                SELECT TOP 100 REMARK
                FROM GATEENTRYMST WITH (NOLOCK)
                WHERE REMARK IS NOT NULL AND LTRIM(RTRIM(REMARK)) <> ''
                GROUP BY REMARK
                ORDER BY REMARK";

            // Execute all 4 lookup queries in a single network round-trip using QueryMultipleAsync
            using var multi = await conn.QueryMultipleAsync($"{sqlStores};{sqlCapModes};{sqlDepts};{sqlRemarks}");
            lookups.Stores = (await multi.ReadAsync<GateEntryLookupItemDto>()).ToList();
            lookups.CapModes = (await multi.ReadAsync<GateEntryLookupItemDto>()).ToList();
            lookups.Departments = (await multi.ReadAsync<GateEntryLookupItemDto>()).ToList();
            lookups.Remarks = (await multi.ReadAsync<string>()).ToList();

            return lookups;
        }

        public async Task<GateEntryNextNumbersDto> GetNextNumbersAsync(DateTime date)
        {
            var (fyStart, fyEnd, fySuffix) = GetFinancialYearBounds(date);
            using var conn = CreateConnection();

            const string sql = @"
                SELECT ISNULL(MAX(DBO.VAL(SUBSTRING(GE_NO, 6, 6))), 0)
                FROM GATEENTRYMST WITH (NOLOCK)
                WHERE GE_DATE >= @FyStart AND GE_DATE <= @FyEnd AND LEFT(GE_NO, 4) = 'GETP';

                SELECT ISNULL(MAX(CAST(ISNULL(GATENO, 0) AS INT)), 0)
                FROM GATEENTRYMST WITH (NOLOCK)
                WHERE GE_DATE >= @FyStart AND GE_DATE <= @FyEnd AND ISNULL(GE_MODE, '') <> 'WORK ORDER';

                SELECT COUNT(1)
                FROM LOCKDATAMST WITH (NOLOCK)
                WHERE LDM_STDT = @CheckDate;

                SELECT DB_NAME();";

            using var multi = await conn.QueryMultipleAsync(sql, new
            {
                FyStart = fyStart,
                FyEnd = fyEnd,
                CheckDate = date.Date
            });

            var maxSeq = await multi.ReadFirstOrDefaultAsync<int>();
            var maxGateNo = await multi.ReadFirstOrDefaultAsync<int>();
            var lockCount = await multi.ReadFirstOrDefaultAsync<int>();
            var dbName = await multi.ReadFirstOrDefaultAsync<string>() ?? "LWHL24_SQL";

            return new GateEntryNextNumbersDto
            {
                GeNo = $"GETP/{(maxSeq + 1):D6}/{fySuffix:D2}",
                GateNo = maxGateNo + 1,
                IsDateLocked = lockCount > 0,
                GemLoc = dbName
            };
        }

        public async Task<GateEntrySupplierPagedResultDto> GetSuppliersAsync(string? search, int page, int pageSize)
        {
            if (page < 1) page = 1;
            if (pageSize < 1) pageSize = 100;
            int offset = (page - 1) * pageSize;

            using var conn = CreateConnection();
            var param = new DynamicParameters();

            var whereExtra = "";
            if (!string.IsNullOrWhiteSpace(search))
            {
                whereExtra = " AND (A.P_NAME LIKE @Search OR ISNULL(A.P_GST_IN, '') LIKE @Search OR ISNULL(A.P_GST_REGADD, '') LIKE @Search OR CAST(A.P_CODE AS NVARCHAR(20)) LIKE @Search)";
                param.Add("Search", $"%{search.Trim()}%");
            }

            // Matches exact Party/Supplier filter from trace (using fast native CHARINDEX equivalent to DBO.INSTR)
            var baseWhere = $@"
                WHERE (CHARINDEX('DEB', UPPER(ISNULL(B.GR_NAME, ''))) > 0 OR A.P_GRCODE = 4 OR CHARINDEX('CRE', UPPER(ISNULL(B.GR_NAME, ''))) > 0)
                  AND B.GR_GPNP = 'BALANCE SHEET'
                  AND (A.P_GRCODE = 4 OR ISNULL(A.P_GST_STATE, '') <> '')
                  AND (A.P_VIEW IS NULL OR A.P_VIEW <> 'UNSEEN')
                  {whereExtra}";

            param.Add("Offset", offset);
            param.Add("PageSize", pageSize);

            var sql = $@"
                SELECT COUNT(1)
                FROM PARTYMST AS A WITH (NOLOCK)
                LEFT JOIN GROUPMST AS B WITH (NOLOCK) ON A.P_GRCODE = B.GR_CODE
                {baseWhere};

                SELECT
                    A.P_CODE AS PartyCode,
                    ISNULL(A.P_NAME, '') AS PartyName,
                    ISNULL(A.P_GST_IN, '') AS Gstin,
                    ISNULL(A.P_GST_REGADD, '') AS Address,
                    ISNULL(A.P_GST_STATE, '') AS State,
                    ISNULL(B.GR_NAME, '') AS GroupName
                FROM PARTYMST AS A WITH (NOLOCK)
                LEFT JOIN GROUPMST AS B WITH (NOLOCK) ON A.P_GRCODE = B.GR_CODE
                {baseWhere}
                ORDER BY A.P_NAME
                OFFSET @Offset ROWS FETCH NEXT @PageSize ROWS ONLY;";

            using var multi = await conn.QueryMultipleAsync(sql, param);
            var totalCount = await multi.ReadFirstOrDefaultAsync<int>();
            var list = (await multi.ReadAsync<GateEntrySupplierDto>()).ToList();

            return new GateEntrySupplierPagedResultDto
            {
                Suppliers = list,
                TotalCount = totalCount
            };
        }

        public async Task<GateEntrySupplierDto?> GetSupplierByIdAsync(int partyCode)
        {
            using var conn = CreateConnection();
            const string sql = @"
                SELECT
                    A.P_CODE AS PartyCode,
                    ISNULL(A.P_NAME, '') AS PartyName,
                    ISNULL(A.P_GST_IN, '') AS Gstin,
                    ISNULL(A.P_GST_REGADD, '') AS Address,
                    ISNULL(A.P_GST_STATE, '') AS State,
                    ISNULL(B.GR_NAME, '') AS GroupName
                FROM PARTYMST AS A WITH (NOLOCK)
                LEFT JOIN GROUPMST AS B WITH (NOLOCK) ON A.P_GRCODE = B.GR_CODE
                WHERE A.P_CODE = @PartyCode";

            return await conn.QueryFirstOrDefaultAsync<GateEntrySupplierDto>(sql, new { PartyCode = partyCode });
        }

        public async Task<List<GateEntryItemCatalogDto>> GetItemCatalogAsync(string? search, int limit)
        {
            if (limit < 1 || limit > 300) limit = 150;
            using var conn = CreateConnection();

            const string sql = @"
                SELECT TOP (@Limit)
                    IM.I_CODE AS ItemCode,
                    ISNULL(IM.I_NAME1, '') AS ItemName,
                    ISNULL(UM.UNIT_CODE, 0) AS UnitCode,
                    ISNULL(UM.UNIT_NAME, '') AS UnitName,
                    ISNULL(IM.I_HSN, '') AS HsnCode
                FROM ITEMMST AS IM WITH (NOLOCK)
                LEFT OUTER JOIN UNITMST AS UM WITH (NOLOCK) ON UM.UNIT_CODE = IM.I_UOM
                WHERE ISNULL(IM.I_HSN, '') <> ''
                  AND (IM.I_BLOCK IS NULL OR IM.I_BLOCK = 0)
                  AND (@Search IS NULL OR (IM.I_CODE + ' ' + ISNULL(IM.I_NAME1, '')) LIKE @Search)
                ORDER BY IM.I_NAME1";

            var searchParam = string.IsNullOrWhiteSpace(search) ? null : $"%{search.Trim()}%";
            var items = await conn.QueryAsync<GateEntryItemCatalogDto>(sql, new { Limit = limit, Search = searchParam });
            return items.ToList();
        }

        public async Task<List<string>> GetRemarkSuggestionsAsync(string? search)
        {
            using var conn = CreateConnection();
            const string sql = @"
                SELECT TOP 30 REMARK
                FROM GATEENTRYMST WITH (NOLOCK)
                WHERE REMARK IS NOT NULL
                  AND LTRIM(RTRIM(REMARK)) <> ''
                  AND (@Search IS NULL OR REMARK LIKE @Search)
                GROUP BY REMARK
                ORDER BY REMARK";

            var searchParam = string.IsNullOrWhiteSpace(search) ? null : $"%{search.Trim()}%";
            var list = await conn.QueryAsync<string>(sql, new { Search = searchParam });
            return list.ToList();
        }

        public async Task<List<GateEntryPendingPoSummaryDto>> GetPendingPosAsync(int? partyCode, string? search)
        {
            using var conn = CreateConnection();
            var param = new DynamicParameters();
            var filters = new List<string>
            {
                "ISNULL(pod.closePO, 0) = 0",
                "ISNULL(pod.IsReject, 0) = 0",
                "ISNULL(pod.IsHold, 0) = 0",
                "(ISNULL(pod.Qty, 0) - ISNULL(ge.GateQty, 0)) > 0.0001"
            };

            if (partyCode.HasValue && partyCode.Value > 0)
            {
                filters.Add("pom.P_Code = @PartyCode");
                param.Add("PartyCode", partyCode.Value);
            }

            if (!string.IsNullOrWhiteSpace(search))
            {
                filters.Add("(pom.Po_No LIKE @Search OR ISNULL(pm.P_NAME, '') LIKE @Search OR ISNULL(pod.I_Code, '') LIKE @Search OR ISNULL(im.I_NAME1, '') LIKE @Search)");
                param.Add("Search", $"%{search.Trim()}%");
            }

            var whereSql = "WHERE " + string.Join(" AND ", filters);

            var sql = $@"
                SELECT TOP 500
                    pom.Po_No AS PoNo,
                    pom.PO_Date AS PoDate,
                    ISNULL(pom.P_Code, 0) AS PartyCode,
                    ISNULL(pm.P_NAME, '') AS PartyName,
                    ISNULL(pm.P_GST_IN, '') AS Gstin,
                    ISNULL(pm.P_GST_REGADD, '') AS Address,
                    ISNULL(pod.P_Id, 0) AS PId,
                    ISNULL(pod.SrNo, 1) AS SrNo,
                    ISNULL(pod.I_Code, '') AS ItemCode,
                    ISNULL(im.I_NAME1, '') AS ItemName,
                    ISNULL(pod.UOM, 0) AS UnitCode,
                    ISNULL(um.UNIT_NAME, '') AS UnitName,
                    ISNULL(pod.Kh_Code, 0) AS KhCode,
                    ISNULL(km.KH_NAME, '') AS DepartmentName,
                    ISNULL(pod.mrgno, '') AS MergeNo,
                    ISNULL(pod.Qty, 0) AS PoQty,
                    ISNULL(ge.GateQty, 0) AS GateQty,
                    (ISNULL(pod.Qty, 0) - ISNULL(ge.GateQty, 0)) AS PendQty
                FROM Pur_Ord_Mst AS pom WITH (NOLOCK)
                INNER JOIN Pur_Ordr_Det AS pod WITH (NOLOCK) ON pom.Po_No = pod.po_no
                LEFT JOIN PARTYMST AS pm WITH (NOLOCK) ON pom.P_Code = pm.P_Code
                LEFT JOIN ITEMMST AS im WITH (NOLOCK) ON pod.I_Code = im.I_Code
                LEFT JOIN UNITMST AS um WITH (NOLOCK) ON pod.UOM = um.UNIT_CODE
                LEFT JOIN KHATAMST AS km WITH (NOLOCK) ON pod.Kh_Code = km.KH_CODE
                OUTER APPLY (
                    SELECT ISNULL(SUM(Qty), 0) AS GateQty
                    FROM GateEntryDet WITH (NOLOCK)
                    WHERE PO_no = pod.po_no
                      AND (
                          P_Id = pod.P_Id
                          OR (P_Id > 0 AND P_Id = pod.SrNo AND I_Code = pod.I_Code)
                      )
                ) AS ge
                {whereSql}
                ORDER BY pom.PO_Date DESC, pom.Po_No DESC, pod.SrNo ASC";

            var lines = (await conn.QueryAsync<GateEntryPendingPoLineDto>(sql, param)).ToList();

            var grouped = lines
                .GroupBy(l => l.PoNo)
                .Select(g =>
                {
                    var first = g.First();
                    var poLines = g.ToList();
                    return new GateEntryPendingPoSummaryDto
                    {
                        PoNo = first.PoNo,
                        PoDate = first.PoDate,
                        PartyCode = first.PartyCode,
                        PartyName = first.PartyName,
                        Gstin = first.Gstin,
                        Address = first.Address,
                        TotalItems = poLines.Count,
                        TotalPoQty = poLines.Sum(x => x.PoQty),
                        TotalGateQty = poLines.Sum(x => x.GateQty),
                        TotalPendQty = poLines.Sum(x => x.PendQty),
                        Lines = poLines
                    };
                })
                .ToList();

            return grouped;
        }

        public async Task<GateEntryPagedListDto> GetRecordsAsync(
            string? search, string? mode, DateTime? fromDate, DateTime? toDate, int page, int pageSize)
        {
            if (page < 1) page = 1;
            if (pageSize < 1) pageSize = 25;
            int offset = (page - 1) * pageSize;

            using var conn = CreateConnection();
            var param = new DynamicParameters();
            var conditions = new List<string> { "ISNULL(GEM.GE_Mode, '') <> 'WORK ORDER'" };

            if (!string.IsNullOrWhiteSpace(search))
            {
                conditions.Add(@"(
                    GEM.GE_no LIKE @Search OR
                    ISNULL(PM.P_NAME, '') LIKE @Search OR
                    ISNULL(GEM.ChNo, '') LIKE @Search OR
                    ISNULL(GEM.Vehi_No, '') LIKE @Search OR
                    ISNULL(GEM.Remark, '') LIKE @Search OR
                    ISNULL(GEM.PersonName, '') LIKE @Search OR
                    CAST(ISNULL(GEM.gateno, 0) AS NVARCHAR(20)) LIKE @Search
                )");
                param.Add("Search", $"%{search.Trim()}%");
            }

            if (!string.IsNullOrWhiteSpace(mode) && !mode.Equals("All", StringComparison.OrdinalIgnoreCase))
            {
                var normalizedDbMode = NormalizeModeForDb(mode);
                if (normalizedDbMode == "InterComp")
                {
                    conditions.Add("(GEM.GE_Mode = 'InterComp' OR GEM.GE_Mode = 'Inter Comp' OR GEM.GE_Mode = 'Inter Company')");
                }
                else
                {
                    conditions.Add("GEM.GE_Mode = @Mode");
                    param.Add("Mode", normalizedDbMode);
                }
            }

            if (fromDate.HasValue)
            {
                conditions.Add("GEM.GE_Date >= @FromDate");
                param.Add("FromDate", fromDate.Value.Date);
            }

            if (toDate.HasValue)
            {
                conditions.Add("GEM.GE_Date <= @ToDate");
                param.Add("ToDate", toDate.Value.Date.AddDays(1).AddSeconds(-1));
            }

            var whereSql = "WHERE " + string.Join(" AND ", conditions);
            param.Add("Offset", offset);
            param.Add("PageSize", pageSize);

            var sql = $@"
                SELECT
                    COUNT(1) AS TotalCount,
                    ISNULL(SUM(ISNULL(GEM.TotQty, 0)), 0) AS KpiTotalQty,
                    ISNULL(SUM(ISNULL(GEM.TotAmt, 0)), 0) AS KpiTotalItems,
                    SUM(CASE WHEN ISNULL(GEM.IsBill, 0) = 1 THEN 1 ELSE 0 END) AS KpiBillCount,
                    SUM(CASE WHEN ISNULL(GEM.IsBill, 0) = 0 THEN 1 ELSE 0 END) AS KpiChallanCount
                FROM GateEntryMst AS GEM WITH (NOLOCK)
                LEFT JOIN PARTYMST AS PM WITH (NOLOCK) ON PM.P_CODE = GEM.P_Code
                {whereSql};

                SELECT
                    GEM.GE_no AS GeNo,
                    GEM.GE_Date AS GeDate,
                    CAST(ISNULL(GEM.gateno, 0) AS INT) AS GateNo,
                    ISNULL(GEM.GE_Mode, 'Direct') AS GeMode,
                    ISNULL(GEM.GE_StrCode, 1) AS StoreCode,
                    ISNULL(SM.STR_NAME, '') AS StoreName,
                    ISNULL(GEM.GE_CapMode, 0) AS CapModeCode,
                    ISNULL(LM.LOCATION, '') AS CapModeName,
                    ISNULL(GEM.P_Code, 0) AS PartyCode,
                    ISNULL(PM.P_NAME, '') AS PartyName,
                    ISNULL(PM.P_GST_IN, '') AS Gstin,
                    ISNULL(PM.P_GST_REGADD, '') AS Address,
                    ISNULL(GEM.PersonName, '') AS PersonName,
                    ISNULL(GEM.ChNo, '') AS ChNo,
                    ISNULL(GEM.Vehi_No, '') AS VehiNo,
                    GEM.GE_Time AS GeTime,
                    ISNULL(GEM.IsBill, 0) AS IsBill,
                    ISNULL(GEM.IsRec, 0) AS IsRec,
                    ISNULL(GEM.TotAmt, 0) AS TotItem,
                    ISNULL(GEM.TotQty, 0) AS TotQty,
                    ISNULL(GEM.Remark, '') AS Remark,
                    ISNULL(GEM.GEM_LOC, '') AS GemLoc,
                    ISNULL(GEM.GEM_UsrName, '') AS CreatedBy,
                    GEM.GEM_EDate AS CreatedDate
                FROM GateEntryMst AS GEM WITH (NOLOCK)
                LEFT JOIN PARTYMST AS PM WITH (NOLOCK) ON PM.P_CODE = GEM.P_Code
                LEFT JOIN STOREMST AS SM WITH (NOLOCK) ON SM.STR_CODE = GEM.GE_StrCode
                LEFT JOIN LOCATIONMST AS LM WITH (NOLOCK) ON LM.LOC_CODE = GEM.GE_CapMode AND LM.MODE = 'CAPCONS'
                {whereSql}
                ORDER BY GEM.GE_Date DESC, GEM.GE_no DESC
                OFFSET @Offset ROWS FETCH NEXT @PageSize ROWS ONLY;";

            using var multi = await conn.QueryMultipleAsync(sql, param);
            var kpi = await multi.ReadFirstOrDefaultAsync<dynamic>();
            var records = (await multi.ReadAsync<GateEntryGridRecordDto>()).ToList();

            foreach (var r in records)
            {
                r.GeMode = NormalizeModeForUi(r.GeMode);
            }

            return new GateEntryPagedListDto
            {
                Records = records,
                TotalCount = (int)(kpi?.TotalCount ?? 0),
                Page = page,
                PageSize = pageSize,
                KpiTotalQty = (double)(kpi?.KpiTotalQty ?? 0.0),
                KpiTotalItems = (double)(kpi?.KpiTotalItems ?? 0.0),
                KpiBillCount = (int)(kpi?.KpiBillCount ?? 0),
                KpiChallanCount = (int)(kpi?.KpiChallanCount ?? 0)
            };
        }

        public async Task<GateEntryDetailDto?> GetByCodeAsync(string geNo)
        {
            using var conn = CreateConnection();
            const string sql = @"
                SELECT
                    GEM.GE_no AS GeNo,
                    GEM.GE_Date AS GeDate,
                    CAST(ISNULL(GEM.gateno, 0) AS INT) AS GateNo,
                    ISNULL(GEM.GE_Mode, 'Direct') AS GeMode,
                    ISNULL(GEM.GE_StrCode, 1) AS StoreCode,
                    ISNULL(SM.STR_NAME, '') AS StoreName,
                    ISNULL(GEM.GE_CapMode, 0) AS CapModeCode,
                    ISNULL(LM.LOCATION, '') AS CapModeName,
                    ISNULL(GEM.P_Code, 0) AS PartyCode,
                    ISNULL(PM.P_NAME, '') AS PartyName,
                    ISNULL(PM.P_GST_IN, '') AS Gstin,
                    ISNULL(PM.P_GST_REGADD, '') AS Address,
                    ISNULL(GEM.PersonName, '') AS PersonName,
                    ISNULL(GEM.ChNo, '') AS ChNo,
                    ISNULL(GEM.Vehi_No, '') AS VehiNo,
                    GEM.GE_Time AS GeTime,
                    ISNULL(GEM.IsBill, 0) AS IsBill,
                    ISNULL(GEM.IsRec, 0) AS IsRec,
                    ISNULL(GEM.TotAmt, 0) AS TotItem,
                    ISNULL(GEM.TotQty, 0) AS TotQty,
                    ISNULL(GEM.Remark, '') AS Remark,
                    ISNULL(GEM.GEM_LOC, '') AS GemLoc,
                    ISNULL(GEM.GEM_UsrName, '') AS CreatedBy,
                    GEM.GEM_EDate AS CreatedDate
                FROM GateEntryMst AS GEM WITH (NOLOCK)
                LEFT JOIN PARTYMST AS PM WITH (NOLOCK) ON PM.P_CODE = GEM.P_Code
                LEFT JOIN STOREMST AS SM WITH (NOLOCK) ON SM.STR_CODE = GEM.GE_StrCode
                LEFT JOIN LOCATIONMST AS LM WITH (NOLOCK) ON LM.LOC_CODE = GEM.GE_CapMode AND LM.MODE = 'CAPCONS'
                WHERE GEM.GE_no = @GeNo;

                SELECT
                    ISNULL(GED.SrNo, 1) AS SrNo,
                    ISNULL(POD.P_Id, ISNULL(GED.P_Id, 0)) AS PId,
                    ISNULL(GED.PO_no, '') AS PoNo,
                    ISNULL(GED.I_Code, '') AS ItemCode,
                    ISNULL(IM.I_NAME1, '') AS ItemName,
                    ISNULL(GED.UOM, 0) AS Uom,
                    ISNULL(UM.UNIT_NAME, '') AS Uqc,
                    ISNULL(GED.KH_Code, 0) AS KhCode,
                    ISNULL(KM.KH_NAME, '') AS DepartmentName,
                    ISNULL(GED.MERGE_NO, '') AS MergeNo,
                    ISNULL(POD.Qty, 0) AS PoQty,
                    CASE
                        WHEN POD.Qty IS NOT NULL THEN (POD.Qty - ISNULL(otherGe.OtherQty, 0))
                        ELSE 0
                    END AS PendQty,
                    ISNULL(GED.Qty, 0) AS Qty,
                    ISNULL(GED.Ex3, 0) AS Ex3
                FROM GateEntryDet AS GED WITH (NOLOCK)
                LEFT JOIN ITEMMST AS IM WITH (NOLOCK) ON IM.I_Code = GED.I_Code
                LEFT JOIN UNITMST AS UM WITH (NOLOCK) ON UM.UNIT_CODE = GED.UOM
                LEFT JOIN KHATAMST AS KM WITH (NOLOCK) ON KM.KH_CODE = GED.KH_Code
                LEFT JOIN Pur_Ordr_Det AS POD WITH (NOLOCK)
                  ON POD.po_no = GED.PO_no
                 AND (POD.P_Id = GED.P_Id OR (GED.P_Id > 0 AND POD.SrNo = GED.P_Id AND POD.I_Code = GED.I_Code))
                OUTER APPLY (
                    SELECT ISNULL(SUM(Qty), 0) AS OtherQty
                    FROM GateEntryDet WITH (NOLOCK)
                    WHERE PO_no = GED.PO_no
                      AND ge_no <> @GeNo
                      AND (
                          P_Id = GED.P_Id
                          OR (POD.P_Id IS NOT NULL AND P_Id = POD.P_Id)
                          OR (POD.SrNo IS NOT NULL AND POD.SrNo > 0 AND P_Id = POD.SrNo AND I_Code = GED.I_Code)
                      )
                ) AS otherGe
                WHERE GED.ge_no = @GeNo
                ORDER BY GED.SrNo ASC;";

            using var multi = await conn.QueryMultipleAsync(sql, new { GeNo = geNo });
            var detail = await multi.ReadFirstOrDefaultAsync<GateEntryDetailDto>();
            if (detail == null) return null;

            detail.GeMode = NormalizeModeForUi(detail.GeMode);
            detail.Lines = (await multi.ReadAsync<GateEntryLineDto>()).ToList();
            return detail;
        }

        public async Task<GateEntryDetailDto> CreateAsync(GateEntryCreateRequestDto request, string userName)
        {
            var (fyStart, fyEnd, fySuffix) = GetFinancialYearBounds(request.GeDate);
            var now = DateTime.Now;
            var dbMode = NormalizeModeForDb(request.GeMode);

            using var conn = CreateConnection();
            await conn.OpenAsync();
            using var trans = conn.BeginTransaction(IsolationLevel.Serializable);

            try
            {
                // 1. Pre-Save Date Lock Check (LOCKDATAMST)
                const string sqlLock = "SELECT COUNT(1) FROM LOCKDATAMST WHERE LDM_STDT = @Date";
                var isLocked = await conn.ExecuteScalarAsync<int>(sqlLock, new { Date = request.GeDate.Date }, trans) > 0;
                if (isLocked)
                    throw new InvalidOperationException($"Transaction date {request.GeDate:dd/MM/yyyy} is locked in system controls.");

                // 2. Auto-Numbering Sequence with UPDLOCK, HOLDLOCK
                const string sqlMaxSeq = @"
                    SELECT ISNULL(MAX(DBO.VAL(SUBSTRING(GE_NO, 6, 6))), 0)
                    FROM GATEENTRYMST WITH (UPDLOCK, HOLDLOCK)
                    WHERE GE_DATE >= @FyStart AND GE_DATE <= @FyEnd AND LEFT(GE_NO, 4) = 'GETP'";
                var maxSeq = await conn.ExecuteScalarAsync<int>(sqlMaxSeq, new { FyStart = fyStart, FyEnd = fyEnd }, trans);
                var geNo = $"GETP/{(maxSeq + 1):D6}/{fySuffix:D2}";

                // 3. Gate No resolution & duplicate check
                int gateNo = request.GateNo;
                if (gateNo <= 0)
                {
                    const string sqlMaxGate = @"
                        SELECT ISNULL(MAX(CAST(ISNULL(GATENO, 0) AS INT)), 0)
                        FROM GATEENTRYMST WITH (UPDLOCK, HOLDLOCK)
                        WHERE GE_DATE >= @FyStart AND GE_DATE <= @FyEnd AND ISNULL(GE_MODE, '') <> 'WORK ORDER'";
                    gateNo = (await conn.ExecuteScalarAsync<int>(sqlMaxGate, new { FyStart = fyStart, FyEnd = fyEnd }, trans)) + 1;
                }
                else
                {
                    const string sqlDupGate = @"
                        SELECT COUNT(1) FROM GATEENTRYMST
                        WHERE GATENO = @GateNo AND ISNULL(GE_MODE, '') <> 'WORK ORDER'
                          AND GE_DATE >= @FyStart AND GE_DATE <= @FyEnd";
                    var dupCount = await conn.ExecuteScalarAsync<int>(sqlDupGate, new { GateNo = gateNo, FyStart = fyStart, FyEnd = fyEnd }, trans);
                    if (dupCount > 0)
                        throw new InvalidOperationException($"Gate No. {gateNo} already exists for the active financial year. Please use a unique Gate No.");
                }

                // 4. Resolve Supplier Name & DB Location
                var partyName = await conn.ExecuteScalarAsync<string>(
                    "SELECT ISNULL(P_NAME, '') FROM PARTYMST WHERE P_CODE = @PartyCode",
                    new { request.PartyCode }, trans) ?? string.Empty;
                var dbLoc = await conn.ExecuteScalarAsync<string>("SELECT DB_NAME()", transaction: trans) ?? "LWHL24_SQL";

                // 5. Compute Totals (TotAmt = Total Items count, TotQty = Sum of Quantities)
                double totItems = request.Lines.Count;
                double totQty = request.Lines.Sum(l => l.Qty > 0 ? l.Qty : l.PendQty);

                // 6. Audit Trail (DAYBOOK - DB_TYP = 'GTE')
                const string sqlDaybook = @"
                    INSERT INTO DAYBOOK (DB_DATE, DB_TYPE, DB_PNAME, DB_AMT, DB_REFNO, DB_ACTION, DB_TYP, DB_DR, DB_COMPNAME)
                    VALUES (@DbDate, @DbType, @DbPName, @DbAmt, @DbRefNo, @DbAction, 'GTE', 1, @CompName)";
                await conn.ExecuteAsync(sqlDaybook, new
                {
                    DbDate = now.ToString("MM/dd/yyyy hh:mm:ss tt"),
                    DbType = string.IsNullOrWhiteSpace(userName) ? "ADMIN" : userName.ToUpperInvariant(),
                    DbPName = partyName.ToUpperInvariant(),
                    DbAmt = totQty,
                    DbRefNo = geNo,
                    DbAction = "NEW",
                    CompName = _companyName
                }, trans);

                // 7. Insert Header (GateEntryMst - exact columns from trace)
                const string sqlInsertMst = @"
                    INSERT INTO GateEntryMst (
                        GE_No, GE_Date, ChNo, Vehi_No, P_Code, PersonName, TotAmt, TotQty, Remark, IsBill,
                        GateNo, GEM_Loc, GEM_EDate, GEM_UsrName, GEM_EMode, GE_Mode, GE_Time, GE_CapMode,
                        GE_GRWT, GE_TRWT, GE_NETWT, GE_LRNO, GE_LRDT, GE_TRANSPORT, GE_EXciseNo, GE_ExciseDt,
                        TypeId, GE_ContNo, GE_BENo, GE_BEDt, GE_GOMODE, GEM_ADDCD,
                        GE_GRWT2, GE_TRWT2, GE_NETWT2, GE_GRWT3, GE_TRWT3, GE_NETWT3,
                        GE_GRWT4, GE_TRWT4, GE_NETWT4, GE_StrCode
                    )
                    VALUES (
                        @GeNo, @GeDate, @ChNo, @VehiNo, @PartyCode, @PersonName, @TotAmt, @TotQty, @Remark, @IsBill,
                        @GateNo, @GemLoc, @GemEDate, @GemUsrName, 'New', @GeMode, @GeTime, @GeCapMode,
                        0, 0, 0, '', '', '', '', '',
                        0, '', '', '', '', 0,
                        0, 0, 0, 0, 0, 0,
                        0, 0, 0, @StrCode
                    )";

                await conn.ExecuteAsync(sqlInsertMst, new
                {
                    GeNo = geNo,
                    GeDate = request.GeDate.Date,
                    ChNo = (request.ChNo ?? string.Empty).Trim(),
                    VehiNo = (request.VehiNo ?? string.Empty).Trim(),
                    PartyCode = request.PartyCode,
                    PersonName = (request.PersonName ?? string.Empty).Trim(),
                    TotAmt = totItems,
                    TotQty = totQty,
                    Remark = (request.Remark ?? string.Empty).Trim(),
                    IsBill = request.IsBill,
                    GateNo = gateNo,
                    GemLoc = dbLoc,
                    GemEDate = now,
                    GemUsrName = string.IsNullOrWhiteSpace(userName) ? "ADMIN" : userName.ToUpperInvariant(),
                    GeMode = dbMode,
                    GeTime = request.GeTime,
                    GeCapMode = (short)Math.Clamp(request.CapModeCode, 0, short.MaxValue),
                    StrCode = request.StoreCode > 0 ? request.StoreCode : 1
                }, trans);

                // 8. Insert Line Details (GateEntryDet)
                var isPIdSmallInt = await IsGateEntryDetPIdSmallIntAsync(conn, trans);
                const string sqlInsertDet = @"
                    INSERT INTO GateEntryDet (PO_No, P_id, GE_No, SrNo, I_Code, Qty, UOM, ex3, kh_code, Merge_No)
                    VALUES (@PoNo, @PId, @GeNo, @SrNo, @ItemCode, @Qty, @Uom, @Ex3, @KhCode, @MergeNo)";

                int srNo = 1;
                foreach (var line in request.Lines)
                {
                    int currentSrNo = srNo++;
                    double effectiveQty = line.Qty > 0 ? line.Qty : line.PendQty;
                    var poNo = (line.PoNo ?? string.Empty).Trim();
                    int storedPId = await ResolveGateEntryDetPIdAsync(conn, trans, isPIdSmallInt, poNo, line, currentSrNo);
                    await conn.ExecuteAsync(sqlInsertDet, new
                    {
                        PoNo = poNo,
                        PId = isPIdSmallInt ? (object)(short)Math.Clamp(storedPId, 0, short.MaxValue) : storedPId,
                        GeNo = geNo,
                        SrNo = (short)Math.Clamp(currentSrNo, 1, short.MaxValue),
                        ItemCode = (line.ItemCode ?? string.Empty).Trim(),
                        Qty = effectiveQty,
                        Uom = (short)Math.Clamp(line.Uom, 0, short.MaxValue),
                        Ex3 = line.Ex3,
                        KhCode = (short)Math.Clamp(line.KhCode, 0, short.MaxValue),
                        MergeNo = (line.MergeNo ?? string.Empty).Trim()
                    }, trans);

                    // Sync Pur_Ordr_Det.GENo & IsGE flag when linked to a PO row
                    if (line.PId > 0 && !string.IsNullOrWhiteSpace(poNo))
                    {
                        await SyncPoDetailGeFlagAsync(conn, trans, poNo, line.PId, geNo);
                    }
                }

                trans.Commit();
                return (await GetByCodeAsync(geNo))!;
            }
            catch
            {
                trans.Rollback();
                throw;
            }
        }

        public async Task<GateEntryDetailDto> UpdateAsync(string geNo, GateEntryCreateRequestDto request, string userName)
        {
            var (fyStart, fyEnd, _) = GetFinancialYearBounds(request.GeDate);
            var now = DateTime.Now;
            var dbMode = NormalizeModeForDb(request.GeMode);

            using var conn = CreateConnection();
            await conn.OpenAsync();
            using var trans = conn.BeginTransaction(IsolationLevel.Serializable);

            try
            {
                // 1. Check existence and receipt status
                const string sqlExists = "SELECT GE_no, GE_Date, ISNULL(IsRec, 0) AS IsRec FROM GateEntryMst WITH (UPDLOCK, HOLDLOCK) WHERE GE_no = @GeNo";
                var existing = await conn.QueryFirstOrDefaultAsync<dynamic>(sqlExists, new { GeNo = geNo }, trans);
                if (existing == null)
                    throw new KeyNotFoundException($"Gate Entry {geNo} not found.");
                if ((bool)existing.IsRec)
                    throw new InvalidOperationException($"Gate Entry {geNo} has already been received into Material Receipt (GRN) and cannot be edited.");

                // 2. Date Lock Check (both existing date and new date)
                const string sqlLock = "SELECT COUNT(1) FROM LOCKDATAMST WHERE LDM_STDT IN (@Date1, @Date2)";
                var isLocked = await conn.ExecuteScalarAsync<int>(sqlLock, new { Date1 = ((DateTime)existing.GE_Date).Date, Date2 = request.GeDate.Date }, trans) > 0;
                if (isLocked)
                    throw new InvalidOperationException($"Transaction date is locked in system controls.");

                // 3. Duplicate GateNo check excluding current record
                const string sqlDupGate = @"
                    SELECT COUNT(1) FROM GATEENTRYMST
                    WHERE GATENO = @GateNo AND GE_no <> @GeNo AND ISNULL(GE_MODE, '') <> 'WORK ORDER'
                      AND GE_DATE >= @FyStart AND GE_DATE <= @FyEnd";
                var dupCount = await conn.ExecuteScalarAsync<int>(sqlDupGate, new { GateNo = request.GateNo, GeNo = geNo, FyStart = fyStart, FyEnd = fyEnd }, trans);
                if (dupCount > 0)
                    throw new InvalidOperationException($"Gate No. {request.GateNo} already exists for the active financial year.");

                // 4. Track old PO links so we can re-sync IsGE flags after replacing lines
                var oldPoLinks = (await conn.QueryAsync<(string PoNo, int PId)>(@"
                    SELECT ISNULL(ged.PO_no, '') AS PoNo,
                           ISNULL(pod.P_Id, ISNULL(ged.P_Id, 0)) AS PId
                    FROM GateEntryDet ged
                    LEFT JOIN Pur_Ordr_Det pod
                      ON pod.po_no = ged.PO_no
                     AND (pod.P_Id = ged.P_Id OR (ged.P_Id > 0 AND pod.SrNo = ged.P_Id AND pod.I_Code = ged.I_Code))
                    WHERE ged.ge_no = @GeNo AND ISNULL(ged.PO_no, '') <> '' AND (ged.P_Id > 0 OR pod.P_Id IS NOT NULL)",
                    new { GeNo = geNo }, trans)).ToList();

                var partyName = await conn.ExecuteScalarAsync<string>(
                    "SELECT ISNULL(P_NAME, '') FROM PARTYMST WHERE P_CODE = @PartyCode",
                    new { request.PartyCode }, trans) ?? string.Empty;

                double totItems = request.Lines.Count;
                double totQty = request.Lines.Sum(l => l.Qty > 0 ? l.Qty : l.PendQty);

                // 5. Update Header
                const string sqlUpdateMst = @"
                    UPDATE GateEntryMst
                    SET GE_Date = @GeDate,
                        ChNo = @ChNo,
                        Vehi_No = @VehiNo,
                        P_Code = @PartyCode,
                        PersonName = @PersonName,
                        TotAmt = @TotAmt,
                        TotQty = @TotQty,
                        Remark = @Remark,
                        IsBill = @IsBill,
                        GateNo = @GateNo,
                        GEM_EDate = @GemEDate,
                        GEM_UsrName = @GemUsrName,
                        GEM_EMode = 'Edit',
                        GE_Mode = @GeMode,
                        GE_Time = @GeTime,
                        GE_CapMode = @GeCapMode,
                        GE_StrCode = @StrCode
                    WHERE GE_no = @GeNo";

                await conn.ExecuteAsync(sqlUpdateMst, new
                {
                    GeNo = geNo,
                    GeDate = request.GeDate.Date,
                    ChNo = (request.ChNo ?? string.Empty).Trim(),
                    VehiNo = (request.VehiNo ?? string.Empty).Trim(),
                    PartyCode = request.PartyCode,
                    PersonName = (request.PersonName ?? string.Empty).Trim(),
                    TotAmt = totItems,
                    TotQty = totQty,
                    Remark = (request.Remark ?? string.Empty).Trim(),
                    IsBill = request.IsBill,
                    GateNo = request.GateNo,
                    GemEDate = now,
                    GemUsrName = string.IsNullOrWhiteSpace(userName) ? "ADMIN" : userName.ToUpperInvariant(),
                    GeMode = dbMode,
                    GeTime = request.GeTime,
                    GeCapMode = (short)Math.Clamp(request.CapModeCode, 0, short.MaxValue),
                    StrCode = request.StoreCode > 0 ? request.StoreCode : 1
                }, trans);

                // 6. Replace Details
                await conn.ExecuteAsync("DELETE FROM GateEntryDet WHERE ge_no = @GeNo", new { GeNo = geNo }, trans);

                var isPIdSmallInt = await IsGateEntryDetPIdSmallIntAsync(conn, trans);
                const string sqlInsertDet = @"
                    INSERT INTO GateEntryDet (PO_No, P_id, GE_No, SrNo, I_Code, Qty, UOM, ex3, kh_code, Merge_No)
                    VALUES (@PoNo, @PId, @GeNo, @SrNo, @ItemCode, @Qty, @Uom, @Ex3, @KhCode, @MergeNo)";

                int srNo = 1;
                var touchedPoLinks = new HashSet<(string PoNo, int PId)>(oldPoLinks);

                foreach (var line in request.Lines)
                {
                    int currentSrNo = srNo++;
                    double effectiveQty = line.Qty > 0 ? line.Qty : line.PendQty;
                    var poNo = (line.PoNo ?? string.Empty).Trim();
                    int storedPId = await ResolveGateEntryDetPIdAsync(conn, trans, isPIdSmallInt, poNo, line, currentSrNo);
                    await conn.ExecuteAsync(sqlInsertDet, new
                    {
                        PoNo = poNo,
                        PId = isPIdSmallInt ? (object)(short)Math.Clamp(storedPId, 0, short.MaxValue) : storedPId,
                        GeNo = geNo,
                        SrNo = (short)Math.Clamp(currentSrNo, 1, short.MaxValue),
                        ItemCode = (line.ItemCode ?? string.Empty).Trim(),
                        Qty = effectiveQty,
                        Uom = (short)Math.Clamp(line.Uom, 0, short.MaxValue),
                        Ex3 = line.Ex3,
                        KhCode = (short)Math.Clamp(line.KhCode, 0, short.MaxValue),
                        MergeNo = (line.MergeNo ?? string.Empty).Trim()
                    }, trans);

                    if (line.PId > 0 && !string.IsNullOrWhiteSpace(poNo))
                    {
                        touchedPoLinks.Add((poNo, line.PId));
                    }
                }

                foreach (var link in touchedPoLinks)
                {
                    await SyncPoDetailGeFlagAsync(conn, trans, link.PoNo, link.PId, geNo);
                }

                // 7. Audit Trail (DAYBOOK - EDIT)
                const string sqlDaybook = @"
                    INSERT INTO DAYBOOK (DB_DATE, DB_TYPE, DB_PNAME, DB_AMT, DB_REFNO, DB_ACTION, DB_TYP, DB_DR, DB_COMPNAME)
                    VALUES (@DbDate, @DbType, @DbPName, @DbAmt, @DbRefNo, 'EDIT', 'GTE', 1, @CompName)";
                await conn.ExecuteAsync(sqlDaybook, new
                {
                    DbDate = now.ToString("MM/dd/yyyy hh:mm:ss tt"),
                    DbType = string.IsNullOrWhiteSpace(userName) ? "ADMIN" : userName.ToUpperInvariant(),
                    DbPName = partyName.ToUpperInvariant(),
                    DbAmt = totQty,
                    DbRefNo = geNo,
                    CompName = _companyName
                }, trans);

                trans.Commit();
                return (await GetByCodeAsync(geNo))!;
            }
            catch
            {
                trans.Rollback();
                throw;
            }
        }

        public async Task DeleteAsync(string geNo, string userName)
        {
            var now = DateTime.Now;
            using var conn = CreateConnection();
            await conn.OpenAsync();
            using var trans = conn.BeginTransaction(IsolationLevel.Serializable);

            try
            {
                const string sqlCheck = @"
                    SELECT GEM.GE_no, GEM.GE_Date, ISNULL(GEM.TotQty, 0) AS TotQty, ISNULL(GEM.IsRec, 0) AS IsRec, ISNULL(PM.P_NAME, '') AS PartyName
                    FROM GateEntryMst GEM WITH (UPDLOCK, HOLDLOCK)
                    LEFT JOIN PARTYMST PM ON PM.P_CODE = GEM.P_Code
                    WHERE GEM.GE_no = @GeNo";

                var existing = await conn.QueryFirstOrDefaultAsync<dynamic>(sqlCheck, new { GeNo = geNo }, trans);
                if (existing == null)
                    throw new KeyNotFoundException($"Gate Entry {geNo} not found.");
                if ((bool)existing.IsRec)
                    throw new InvalidOperationException($"Gate Entry {geNo} is already linked to a Material Receipt (GRN) and cannot be deleted.");

                DateTime geDate = existing.GE_Date;
                double totQty = (double)existing.TotQty;
                string partyName = (string)existing.PartyName;

                // Date lock check
                const string sqlLock = "SELECT COUNT(1) FROM LOCKDATAMST WHERE LDM_STDT = @Date";
                var isLocked = await conn.ExecuteScalarAsync<int>(sqlLock, new { Date = geDate.Date }, trans) > 0;
                if (isLocked)
                    throw new InvalidOperationException($"Transaction date {geDate:dd/MM/yyyy} is locked against financial deletion.");

                // Track PO links to revert IsGE flags
                var oldPoLinks = (await conn.QueryAsync<(string PoNo, int PId)>(@"
                    SELECT ISNULL(ged.PO_no, '') AS PoNo,
                           ISNULL(pod.P_Id, ISNULL(ged.P_Id, 0)) AS PId
                    FROM GateEntryDet ged
                    LEFT JOIN Pur_Ordr_Det pod
                      ON pod.po_no = ged.PO_no
                     AND (pod.P_Id = ged.P_Id OR (ged.P_Id > 0 AND pod.SrNo = ged.P_Id AND pod.I_Code = ged.I_Code))
                    WHERE ged.ge_no = @GeNo AND ISNULL(ged.PO_no, '') <> '' AND (ged.P_Id > 0 OR pod.P_Id IS NOT NULL)",
                    new { GeNo = geNo }, trans)).ToList();

                // Delete details & master
                await conn.ExecuteAsync("DELETE FROM GateEntryDet WHERE ge_no = @GeNo", new { GeNo = geNo }, trans);
                await conn.ExecuteAsync("DELETE FROM GateEntryMst WHERE GE_no = @GeNo", new { GeNo = geNo }, trans);

                foreach (var link in oldPoLinks)
                {
                    await SyncPoDetailGeFlagAsync(conn, trans, link.PoNo, link.PId, "");
                }

                // Audit Trail (DAYBOOK - DELETE)
                const string sqlDaybook = @"
                    INSERT INTO DAYBOOK (DB_DATE, DB_TYPE, DB_PNAME, DB_AMT, DB_REFNO, DB_ACTION, DB_TYP, DB_DR, DB_COMPNAME)
                    VALUES (@DbDate, @DbType, @DbPName, @DbAmt, @DbRefNo, 'DELETE', 'GTE', 1, @CompName)";
                await conn.ExecuteAsync(sqlDaybook, new
                {
                    DbDate = now.ToString("MM/dd/yyyy hh:mm:ss tt"),
                    DbType = string.IsNullOrWhiteSpace(userName) ? "ADMIN" : userName.ToUpperInvariant(),
                    DbPName = partyName.ToUpperInvariant(),
                    DbAmt = totQty,
                    DbRefNo = geNo,
                    CompName = _companyName
                }, trans);

                trans.Commit();
            }
            catch
            {
                trans.Rollback();
                throw;
            }
        }

        private static async Task SyncPoDetailGeFlagAsync(SqlConnection conn, SqlTransaction trans, string poNo, int pId, string latestGeNo)
        {
            const string sqlSync = @"
                DECLARE @PoQty FLOAT = 0, @PoSrNo INT = 0, @PoItem NVARCHAR(50) = '';
                SELECT TOP 1
                    @PoQty = ISNULL(Qty, 0),
                    @PoSrNo = ISNULL(SrNo, 0),
                    @PoItem = ISNULL(I_Code, '')
                FROM Pur_Ordr_Det
                WHERE po_no = @PoNo
                  AND (P_Id = @PId OR (@PId > 0 AND @PId <= 32767 AND SrNo = @PId))
                ORDER BY CASE WHEN P_Id = @PId THEN 0 ELSE 1 END;

                DECLARE @GateQty FLOAT = (
                    SELECT ISNULL(SUM(Qty), 0)
                    FROM GateEntryDet
                    WHERE PO_no = @PoNo
                      AND (
                          P_Id = @PId
                          OR (@PoSrNo > 0 AND P_Id = @PoSrNo AND I_Code = @PoItem)
                      )
                );

                UPDATE Pur_Ordr_Det
                SET IsGE = CASE WHEN @GateQty >= @PoQty AND @PoQty > 0 THEN 1 ELSE 0 END,
                    GENo = CASE WHEN @GateQty > 0 THEN ISNULL(NULLIF(@LatestGeNo, ''), GENo) ELSE '' END
                WHERE po_no = @PoNo
                  AND (P_Id = @PId OR (@PoSrNo > 0 AND SrNo = @PoSrNo AND I_Code = @PoItem));";

            await conn.ExecuteAsync(sqlSync, new { PoNo = poNo, PId = pId, LatestGeNo = latestGeNo }, trans);
        }
    }
}

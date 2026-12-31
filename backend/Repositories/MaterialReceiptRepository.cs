using System;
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
    public class MaterialReceiptRepository : IMaterialReceiptRepository
    {
        private readonly string _connectionString;
        private readonly string _companyName;

        public MaterialReceiptRepository(IConfiguration configuration)
        {
            _connectionString = DbConnectionHelper.ResolveConnectionString(configuration);
            _companyName = configuration["COMPANY_NAME"] ?? "NEWTECHINFOSOL";
        }

        private SqlConnection CreateConnection() => new SqlConnection(_connectionString);

        private static (DateTime FyStart, DateTime FyEnd, int FySuffix) GetFinancialYearBounds(DateTime date)
        {
            int fyStartYear = date.Month >= 4 ? date.Year : date.Year - 1;
            var fyStart = new DateTime(fyStartYear, 4, 1);
            var fyEnd = new DateTime(fyStartYear + 1, 3, 31, 23, 59, 59);
            int fySuffix = (fyStartYear + 1) % 100;
            return (fyStart, fyEnd, fySuffix);
        }

        // =========================================================================
        // 1. Get Books List
        // =========================================================================
        public Task<List<MaterialReceiptBookDto>> GetBooksAsync()
        {
            var books = new List<MaterialReceiptBookDto>
            {
                new MaterialReceiptBookDto
                {
                    BookCode = "ROWM",
                    BookName = "Row Material",
                    Prefix = "ROWM",
                    Description = "Primary raw material inward entries against orders, gate entries, or direct receipts.",
                    IsEnabled = true,
                    StatusBadge = "Active",
                    IconName = "inventory_2_rounded",
                    ColorHex = "#2563EB"
                },
                new MaterialReceiptBookDto
                {
                    BookCode = "CAPG",
                    BookName = "Capital Goods",
                    Prefix = "CAPG",
                    Description = "Capital assets, machinery, and fixed plant equipment inward receipt notes.",
                    IsEnabled = false,
                    StatusBadge = "Under Development",
                    IconName = "precision_manufacturing_rounded",
                    ColorHex = "#64748B"
                },
                new MaterialReceiptBookDto
                {
                    BookCode = "DIRG",
                    BookName = "Direct GRN",
                    Prefix = "DIRG",
                    Description = "Direct spot receipts without prior purchase order or gate tracking.",
                    IsEnabled = false,
                    StatusBadge = "Under Development",
                    IconName = "flash_on_rounded",
                    ColorHex = "#64748B"
                },
                new MaterialReceiptBookDto
                {
                    BookCode = "RETG",
                    BookName = "Return GRN",
                    Prefix = "RETG",
                    Description = "Return inward goods receipt notes from parties, vendors, and job workers.",
                    IsEnabled = false,
                    StatusBadge = "Under Development",
                    IconName = "replay_rounded",
                    ColorHex = "#64748B"
                },
                new MaterialReceiptBookDto
                {
                    BookCode = "INTC",
                    BookName = "Inter Company",
                    Prefix = "INTC",
                    Description = "Inter-branch and inter-company stock transfers and inward receipts.",
                    IsEnabled = false,
                    StatusBadge = "Under Development",
                    IconName = "sync_alt_rounded",
                    ColorHex = "#64748B"
                },
                new MaterialReceiptBookDto
                {
                    BookCode = "JOBM",
                    BookName = "Job Material",
                    Prefix = "JOBM",
                    Description = "Job work material receipts from external processing and dyeing units.",
                    IsEnabled = false,
                    StatusBadge = "Under Development",
                    IconName = "work_outline_rounded",
                    ColorHex = "#64748B"
                },
                new MaterialReceiptBookDto
                {
                    BookCode = "FOCM",
                    BookName = "FOC Material",
                    Prefix = "FOCM",
                    Description = "Free-of-cost promotional materials, lab samples, and replacement items.",
                    IsEnabled = false,
                    StatusBadge = "Under Development",
                    IconName = "card_giftcard_rounded",
                    ColorHex = "#64748B"
                },
                new MaterialReceiptBookDto
                {
                    BookCode = "WIPM",
                    BookName = "WIP",
                    Prefix = "WIPM",
                    Description = "Work in progress material inward movements across manufacturing lines.",
                    IsEnabled = false,
                    StatusBadge = "Under Development",
                    IconName = "engineering_rounded",
                    ColorHex = "#64748B"
                },
                new MaterialReceiptBookDto
                {
                    BookCode = "OTHR",
                    BookName = "Others",
                    Prefix = "OTHR",
                    Description = "Auxiliary consumables, packaging materials, and general inward receipts.",
                    IsEnabled = false,
                    StatusBadge = "Under Development",
                    IconName = "category_rounded",
                    ColorHex = "#64748B"
                }
            };

            return Task.FromResult(books);
        }

        // =========================================================================
        // 2. Paginated Receipts List
        // =========================================================================
        public async Task<MaterialReceiptPagedListDto> GetReceiptListAsync(
            string book,
            int page,
            int pageSize,
            string? search,
            DateTime? fromDate,
            DateTime? toDate)
        {
            using var conn = CreateConnection();
            await conn.OpenAsync();

            var bookFilter = string.IsNullOrWhiteSpace(book) ? "Row Material" : book.Trim();
            var filters = new List<string> { "mrm.gomode = @Book" };
            var param = new DynamicParameters();
            param.Add("Book", bookFilter);

            if (fromDate.HasValue)
            {
                filters.Add("mrm.MRNDate >= @FromDate");
                param.Add("FromDate", fromDate.Value.Date);
            }
            if (toDate.HasValue)
            {
                filters.Add("mrm.MRNDate <= @ToDate");
                param.Add("ToDate", toDate.Value.Date.AddDays(1).AddTicks(-1));
            }
            if (!string.IsNullOrWhiteSpace(search))
            {
                filters.Add("(mrm.mrnno LIKE @Search OR pm.P_NAME LIKE @Search OR ISNULL(mrm.BillNo, '') LIKE @Search OR ISNULL(mrm.ChlnNo, '') LIKE @Search OR ISNULL(mrm.Remark, '') LIKE @Search)");
                param.Add("Search", $"%{search.Trim()}%");
            }

            var whereClause = string.Join(" AND ", filters);

            var offset = (page - 1) * pageSize;
            param.Add("Offset", offset);
            param.Add("PageSize", pageSize);

            var batchSql = $@"
                SELECT 
                    COUNT(1) AS TotalCount,
                    ISNULL(SUM(mrm.TotChln), 0) AS TotalChln,
                    ISNULL(SUM(mrm.TotAcc), 0) AS TotalAcc,
                    ISNULL(SUM(mrm.GRN_Gross), 0) AS TotalGross,
                    ISNULL(SUM(mrm.GRN_Gross - ISNULL(mrm.TotLess, 0) + ISNULL(mrm.TotAdd, 0)), 0) AS TotalNet
                FROM Material_Rec_Mst AS mrm WITH (NOLOCK)
                LEFT JOIN PARTYMST AS pm WITH (NOLOCK) ON mrm.P_Code = pm.P_Code
                WHERE {whereClause};

                WITH PageRows AS (
                    SELECT 
                        mrm.mrnno,
                        mrm.MRNDate,
                        mrm.Dept_Code,
                        mrm.Str_Code,
                        mrm.P_Code,
                        mrm.PO_No,
                        mrm.PODate,
                        mrm.gateno,
                        mrm.BillNo,
                        mrm.BillDate,
                        mrm.ChlnNo,
                        mrm.ChDate,
                        mrm.TotChln,
                        mrm.TotAcc,
                        mrm.TotOrdQty,
                        mrm.TotPnd,
                        mrm.Mode,
                        mrm.gomode,
                        mrm.GRMMode,
                        mrm.TotAdd,
                        mrm.TotLess,
                        mrm.ExVendor,
                        mrm.Remark,
                        mrm.GRN_Vehi,
                        mrm.GRN_Gross,
                        mrm.CGAmt,
                        mrm.SGAmt,
                        mrm.IGAmt,
                        mrm.GRN_UsrName,
                        mrm.GRN_EDate,
                        pm.P_NAME,
                        pm.P_GST_IN
                    FROM Material_Rec_Mst AS mrm WITH (NOLOCK)
                    LEFT JOIN PARTYMST AS pm WITH (NOLOCK) ON mrm.P_Code = pm.P_Code
                    WHERE {whereClause}
                    ORDER BY mrm.MRNDate DESC, mrm.mrnno DESC
                    OFFSET @Offset ROWS FETCH NEXT @PageSize ROWS ONLY
                )
                SELECT 
                    mrm.mrnno AS MrnNo,
                    mrm.MRNDate AS MrnDate,
                    ISNULL(mrm.Dept_Code, 1) AS DeptCode,
                    ISNULL(dm.KH_NAME, 'WEAVING') AS DeptName,
                    ISNULL(mrm.Str_Code, 1) AS StrCode,
                    ISNULL(sm.STR_NAME, 'MAIN STORE') AS StrName,
                    ISNULL(mrm.P_Code, 0) AS PartyCode,
                    ISNULL(mrm.P_NAME, '') AS PartyName,
                    ISNULL(mrm.P_GST_IN, '') AS Gstin,
                    ISNULL(mrm.PO_No, '') AS PoNo,
                    mrm.PODate AS PoDate,
                    mrm.gateno AS GateNo,
                    ISNULL(mrm.BillNo, '') AS BillNo,
                    mrm.BillDate AS BillDate,
                    ISNULL(mrm.ChlnNo, '') AS ChlnNo,
                    mrm.ChDate AS ChDate,
                    ISNULL(mrm.TotChln, 0) AS TotChln,
                    ISNULL(mrm.TotAcc, 0) AS TotAcc,
                    ISNULL(mrm.TotOrdQty, 0) AS TotOrdQty,
                    ISNULL(mrm.TotPnd, 0) AS TotPnd,
                    ISNULL(mrm.Mode, 'DIRECT') AS Mode,
                    ISNULL(mrm.gomode, 'Row Material') AS GoMode,
                    ISNULL(mrm.GRMMode, 'LOCAL') AS GrmMode,
                    ISNULL(mrm.TotAdd, 0) AS TotAdd,
                    ISNULL(mrm.TotLess, 0) AS TotLess,
                    ISNULL(mrm.ExVendor, '') AS ExVendor,
                    ISNULL(mrm.Remark, '') AS Remark,
                    ISNULL(mrm.GRN_Vehi, '') AS VehicleNo,
                    ISNULL(mrm.GRN_Gross, 0) AS GrossAmt,
                    ISNULL(mrm.CGAmt, 0) AS CgAmt,
                    ISNULL(mrm.SGAmt, 0) AS SgAmt,
                    ISNULL(mrm.IGAmt, 0) AS IgAmt,
                    (ISNULL(mrm.GRN_Gross, 0) - ISNULL(mrm.TotLess, 0) + ISNULL(mrm.TotAdd, 0)) AS NetAmt,
                    ISNULL(det.ItemCount, 0) AS TotalItems,
                    ISNULL(mrm.GRN_UsrName, '') AS CreatedBy,
                    mrm.GRN_EDate AS CreatedDate
                FROM PageRows AS mrm
                LEFT JOIN KHATAMST AS dm WITH (NOLOCK) ON mrm.Dept_Code = dm.KH_CODE
                LEFT JOIN STOREMST AS sm WITH (NOLOCK) ON mrm.Str_Code = sm.STR_CODE
                OUTER APPLY (
                    SELECT COUNT(1) AS ItemCount
                    FROM Material_Rec_Det WITH (NOLOCK)
                    WHERE mrnno = mrm.mrnno
                ) AS det
                ORDER BY mrm.MRNDate DESC, mrm.mrnno DESC;";

            using var multi = await conn.QueryMultipleAsync(batchSql, param);
            var kpi = await multi.ReadFirstOrDefaultAsync<dynamic>();
            int totalCount = kpi?.TotalCount != null ? (int)kpi.TotalCount : 0;
            double kpiTotalChln = kpi?.TotalChln != null ? (double)kpi.TotalChln : 0;
            double kpiTotalAcc = kpi?.TotalAcc != null ? (double)kpi.TotalAcc : 0;
            double kpiTotalGross = kpi?.TotalGross != null ? (double)kpi.TotalGross : 0;
            double kpiTotalNet = kpi?.TotalNet != null ? (double)kpi.TotalNet : 0;
            var items = (await multi.ReadAsync<MaterialReceiptSummaryDto>()).ToList();

            return new MaterialReceiptPagedListDto
            {
                Records = items,
                TotalCount = totalCount,
                Page = page,
                PageSize = pageSize,
                KpiTotalChln = kpiTotalChln,
                KpiTotalAcc = kpiTotalAcc,
                KpiTotalGross = kpiTotalGross,
                KpiTotalNet = kpiTotalNet
            };
        }

        // =========================================================================
        // 3. Receipt Detail (Header + Lines + Charges)
        // =========================================================================
        public async Task<MaterialReceiptDetailDto?> GetReceiptDetailAsync(string mrnNo)
        {
            using var conn = CreateConnection();
            await conn.OpenAsync();

            var headerSql = @"
                SELECT 
                    mrm.mrnno AS MrnNo,
                    mrm.MRNDate AS MrnDate,
                    ISNULL(mrm.Dept_Code, 1) AS DeptCode,
                    ISNULL(dm.KH_NAME, 'WEAVING') AS DeptName,
                    ISNULL(mrm.Str_Code, 1) AS StrCode,
                    ISNULL(sm.STR_NAME, 'MAIN STORE') AS StrName,
                    ISNULL(mrm.P_Code, 0) AS PartyCode,
                    ISNULL(pm.P_NAME, '') AS PartyName,
                    ISNULL(pm.P_GST_IN, '') AS Gstin,
                    ISNULL(pm.P_GST_STATE, '') AS State,
                    ISNULL(pm.P_GST_REGADD, '') AS Address,
                    ISNULL(pm.P_FPINCODE, '') AS PartyGroup,
                    pm.P_BRCODE AS BrokerCode,
                    ISNULL(bm.BR_NAME, '') AS AgentName,
                    ISNULL(mrm.PO_No, '') AS PoNo,
                    mrm.PODate AS PoDate,
                    mrm.gateno AS GateNo,
                    mrm.wipdt AS GateDate,
                    ISNULL(mrm.BillNo, '') AS BillNo,
                    mrm.BillDate AS BillDate,
                    ISNULL(mrm.ChlnNo, '') AS ChlnNo,
                    mrm.ChDate AS ChDate,
                    ISNULL(mrm.Mode, 'DIRECT') AS Mode,
                    ISNULL(mrm.gomode, 'Row Material') AS GoMode,
                    ISNULL(mrm.GRMMode, 'LOCAL') AS GrmMode,
                    ISNULL(mrm.GRN_Vehi, '') AS VehicleNo,
                    ISNULL(mrm.ExVendor, '') AS ExVendor,
                    ISNULL(mrm.ModVat, 'No') AS ModVat,
                    ISNULL(mrm.Remark, '') AS Remark,
                    CAST(ISNULL(mrm.GRN_CapMode, 4) AS VARCHAR(10)) AS GrnCapMode,
                    ISNULL(mrm.TotChln, 0) AS TotChln,
                    ISNULL(mrm.TotAcc, 0) AS TotAcc,
                    ISNULL(mrm.TotOrdQty, 0) AS TotOrdQty,
                    ISNULL(mrm.TotPnd, 0) AS TotPnd,
                    ISNULL(mrm.TotAdd, 0) AS TotAdd,
                    ISNULL(mrm.TotLess, 0) AS TotLess,
                    ISNULL(mrm.GRN_Gross, 0) AS GrossAmt,
                    ISNULL(mrm.CGAmt, 0) AS CgAmt,
                    ISNULL(mrm.SGAmt, 0) AS SgAmt,
                    ISNULL(mrm.IGAmt, 0) AS IgAmt,
                    (ISNULL(mrm.GRN_Gross, 0) - ISNULL(mrm.TotLess, 0) + ISNULL(mrm.TotAdd, 0)) AS NetAmt,
                    ISNULL(mrm.GRN_UsrName, '') AS CreatedBy,
                    mrm.GRN_EDate AS CreatedDate
                FROM Material_Rec_Mst AS mrm WITH (NOLOCK)
                LEFT JOIN PARTYMST AS pm WITH (NOLOCK) ON mrm.P_Code = pm.P_Code
                LEFT JOIN BROKERMST AS bm WITH (NOLOCK) ON pm.P_BRCODE = bm.BR_CODE
                LEFT JOIN KHATAMST AS dm WITH (NOLOCK) ON mrm.Dept_Code = dm.KH_CODE
                LEFT JOIN STOREMST AS sm WITH (NOLOCK) ON mrm.Str_Code = sm.STR_CODE
                WHERE mrm.mrnno = @MrnNo;";

            var linesSql = @"
                SELECT 
                    ISNULL(mrd.MRD_SrNo, 1) AS MrdSrNo,
                    ISNULL(mrd.MRD_PID, 0) AS MrdPId,
                    ISNULL(mrd.MRD_GID, 0) AS MrdGId,
                    ISNULL(mrd.I_COde, '') AS ItemCode,
                    ISNULL(im.I_NAME1, '') AS ItemName,
                    ISNULL(mrd.UOM, 0) AS Uom,
                    ISNULL(um.UNIT_NAME, '') AS UnitName,
                    ISNULL(mrd.Mat_HSN, '') AS MatHsn,
                    ISNULL(mrd.OrdQty, 0) AS OrdQty,
                    ISNULL(mrd.PendQty, 0) AS PendQty,
                    ISNULL(mrd.ChlnQty, 0) AS ChlnQty,
                    ISNULL(mrd.ACCPCS, 0) AS AccPcs,
                    ISNULL(mrd.ACCCOPS, 0) AS AccCops,
                    ISNULL(mrd.AccQty, 0) AS AccQty,
                    ISNULL(mrd.MRD_ShortQty, 0) AS ShortQty,
                    ISNULL(mrd.RejQty, 0) AS RejQty,
                    ISNULL(mrd.Rate, 0) AS Rate,
                    ISNULL(mrd.Disc, 0) AS Disc,
                    ISNULL(mrd.Amt, 0) AS Amt,
                    ISNULL(mrd.Freight, 0) AS Freight,
                    ISNULL(mrd.Insurance, 0) AS Insurance,
                    ISNULL(mrd.Oth_Value, 0) AS Others,
                    ISNULL(mrd.TotAssVal, 0) AS TotAssVal,
                    ISNULL(mrd.po_no1, '') AS PoNo1,
                    mrd.Kh_Code AS KhCode,
                    ISNULL(km.KH_NAME, '') AS KhName,
                    ISNULL(mrd.ge_no, '') AS GeNo,
                    ISNULL(mrd.mrgno, '') AS MrgNo,
                    ISNULL(mrd.SHADE, '*') AS Shade,
                    ISNULL(mrd.MRD_Grad, '') AS MrdGrad,
                    ISNULL(mrd.MRD_Remark, '') AS MrdRemark,
                    ISNULL(mrd.MRD_MakeId, 0) AS MrdMakeId,
                    ISNULL(mrd.MRD_DepCode, 1) AS MrdDepCode,
                    ISNULL(dm.KH_NAME, '') AS DepartmentName,
                    ISNULL(mrd.CGPer, 0) AS CgPer,
                    ISNULL(mrd.CGAmt, 0) AS CgAmt,
                    ISNULL(mrd.SGPer, 0) AS SgPer,
                    ISNULL(mrd.SGAmt, 0) AS SgAmt,
                    ISNULL(mrd.IGPer, 0) AS IgPer,
                    ISNULL(mrd.IGAmt, 0) AS IgAmt,
                    ISNULL(mrd.ConvUOM, 0) AS ConvUom,
                    ISNULL(cum.UNIT_NAME, '') AS ConvUnitName,
                    ISNULL(mrd.ConvQty, 0) AS ConvQty,
                    ISNULL(mrd.mrd_tcsper, 0) AS TcsPer,
                    ISNULL(mrd.mrd_tcsamt, 0) AS TcsAmt,
                    ISNULL(mrd.Box_ICode, '') AS BoxICode,
                    ISNULL(mrd.Cops_ICode, '') AS CopsICode
                FROM Material_Rec_Det AS mrd WITH (NOLOCK)
                LEFT JOIN ITEMMST AS im WITH (NOLOCK) ON mrd.I_COde = im.I_CODE
                LEFT JOIN UNITMST AS um WITH (NOLOCK) ON mrd.UOM = um.UNIT_CODE
                LEFT JOIN UNITMST AS cum WITH (NOLOCK) ON mrd.ConvUOM = cum.UNIT_CODE
                LEFT JOIN KHATAMST AS km WITH (NOLOCK) ON mrd.Kh_Code = km.KH_CODE
                LEFT JOIN KHATAMST AS dm WITH (NOLOCK) ON mrd.MRD_DepCode = dm.KH_CODE
                WHERE mrd.mrnno = @MrnNo
                ORDER BY mrd.MRD_SrNo ASC;";

            var chargesSql = @"
                SELECT 
                    CM.PRIORITY AS Priority,
                    ISNULL(CD.ID, 0) AS Id,
                    CM.CHG_ID AS ChgId,
                    CM.CHG_NAME AS ChgName,
                    ISNULL(CD.PER, 0) AS Per,
                    ISNULL(CD.AMT, 0) AS Amt,
                    ISNULL(CM.ADDLESS, '+') AS AddLess,
                    CM.EXP AS Exp
                FROM CHARGESMST AS CM WITH (NOLOCK)
                LEFT OUTER JOIN CHARGESDET AS CD WITH (NOLOCK) 
                    ON CM.CHG_ID = CD.CHG_ID AND CD.CODE = @MrnNo AND CD.MODE = 'MRN' AND CD.IST <> 0
                WHERE CM.LOC <> 0 AND (CM.CHG_GRN <> 0 OR CD.ID IS NOT NULL)
                ORDER BY CM.PRIORITY ASC, CM.CHG_ID ASC;";

            using var multi = await conn.QueryMultipleAsync($"{headerSql}\n{linesSql}\n{chargesSql}", new { MrnNo = mrnNo.Trim() });
            var detail = await multi.ReadFirstOrDefaultAsync<MaterialReceiptDetailDto>();
            if (detail == null) return null;

            detail.Items = (await multi.ReadAsync<MaterialReceiptLineItemDto>()).ToList();
            detail.Charges = (await multi.ReadAsync<MaterialReceiptChargeDto>()).ToList();

            return detail;
        }

        // =========================================================================
        // 4. Lookups & Screen Defaults (Single Round-Trip QueryMultipleAsync)
        // =========================================================================
        public async Task<MaterialReceiptLookupsDto> GetLookupsAsync(string book, DateTime? targetDate)
        {
            using var conn = CreateConnection();
            await conn.OpenAsync();

            var date = targetDate ?? DateTime.Today;
            var (fyStart, _, fySuffix) = GetFinancialYearBounds(date);

            const string batchSql = @"
                SELECT ISNULL(MAX(DBO.VAL(SUBSTRING(MRNNO,6,6))), 0)
                FROM MATERIAL_REC_MST WITH (NOLOCK)
                WHERE GOMODE = 'ROW MATERIAL' 
                  AND MRNDATE >= @FyStart 
                  AND LEFT(MRNNO,4) = 'ROWM';

                SELECT COUNT(1) FROM LOCKDATAMST WITH (NOLOCK) WHERE @TargetDate = LDM_STDT;

                SELECT STR_CODE AS Code, STR_NAME AS Name FROM STOREMST WITH (NOLOCK) WHERE STR_NAME <> '' ORDER BY STR_NAME;

                SELECT LAB_CODE AS Code, LAB_NAME AS Name FROM LABOURMST WITH (NOLOCK) WHERE (LAB_STATUS = '' OR LAB_STATUS IS NULL OR LAB_STATUS = 'YES') ORDER BY LAB_NAME;

                SELECT LOC_CODE AS Code, LOCATION AS Name FROM LOCATIONMST WITH (NOLOCK) WHERE MODE = 'CAPCONS';

                SELECT KH_CODE AS Code, KH_NAME AS Name 
                FROM KHATAMST WITH (NOLOCK)
                CROSS APPLY DBO.FNSPLITSTRING(KH_BRANCH,',') 
                WHERE KH_NAME <> '' AND (KH_DISPLAY IS NULL OR KH_DISPLAY = 0) AND SPLITDATA = '1' 
                ORDER BY KH_NAME;

                SELECT KH_CODE AS Code, KH_NAME AS Name FROM KHATAMST WITH (NOLOCK) WHERE (KH_DISPLAY IS NULL OR KH_DISPLAY = 0) ORDER BY KH_NAME;

                SELECT 
                    CM.PRIORITY AS Priority,
                    ISNULL(CD.ID, 0) AS Id,
                    CM.CHG_ID AS ChgId,
                    CM.CHG_NAME AS ChgName,
                    ISNULL(CD.PER, 0) AS Per,
                    ISNULL(CD.AMT, 0) AS Amt,
                    ISNULL(CM.ADDLESS, '+') AS AddLess,
                    CM.EXP AS Exp
                FROM CHARGESMST AS CM WITH (NOLOCK)
                LEFT OUTER JOIN CHARGESDET AS CD WITH (NOLOCK) 
                    ON CM.CHG_ID = CD.CHG_ID AND CD.CODE = 'DEFAULT' AND CD.MODE = 'MRN' AND CD.IST <> 0
                WHERE CM.LOC <> 0 AND (CM.CHG_GRN <> 0 OR CD.ID IS NOT NULL)
                ORDER BY CM.PRIORITY ASC, CM.CHG_ID ASC;";

            using var multi = await conn.QueryMultipleAsync(batchSql, new { FyStart = fyStart, TargetDate = date.Date });
            var maxSeq = await multi.ReadFirstOrDefaultAsync<int>();
            var lockCount = await multi.ReadFirstOrDefaultAsync<int>();
            var stores = (await multi.ReadAsync<LookupItemDto>()).ToList();
            var labours = (await multi.ReadAsync<LookupItemDto>()).ToList();
            var capLocations = (await multi.ReadAsync<LookupItemDto>()).ToList();
            var costCenters = (await multi.ReadAsync<LookupItemDto>()).ToList();
            var depts = (await multi.ReadAsync<LookupItemDto>()).ToList();
            var defaultCharges = (await multi.ReadAsync<MaterialReceiptChargeDto>()).ToList();

            var nextMrnNo = $"ROWM/{(maxSeq + 1):D6}/{fySuffix:D2}";
            var isLocked = lockCount > 0;

            return new MaterialReceiptLookupsDto
            {
                NextMrnNo = nextMrnNo,
                IsDateLocked = isLocked,
                LockMessage = isLocked ? $"Transaction date {date:yyyy-MM-dd} is locked by system administrator." : null,
                Stores = stores,
                Departments = depts,
                Labours = labours,
                CostCenters = costCenters,
                CapLocations = capLocations,
                Modes = new List<string> { "DIRECT", "AGAINST PO", "GATE ENTRY" },
                DefaultCharges = defaultCharges
            };
        }

        // =========================================================================
        // 5. Party Search (Line 7)
        // =========================================================================
        public async Task<List<MaterialReceiptPartyLookupDto>> SearchPartiesAsync(string? query)
        {
            using var conn = CreateConnection();
            await conn.OpenAsync();

            var sql = @"
                SELECT TOP 100
                    A.P_CODE AS PartyCode,
                    A.P_NAME AS PartyName,
                    A.P_FCONTACT AS ContactPerson,
                    A.P_GST_IN AS Gstin,
                    A.P_GST_STATE AS State,
                    A.P_GST_REGADD AS Address,
                    A.P_FPINCODE AS PartyGroup,
                    A.P_BRCODE AS BrokerCode,
                    C.BR_NAME AS AgentName
                FROM PARTYMST AS A WITH (NOLOCK)
                LEFT JOIN GROUPMST AS B WITH (NOLOCK) ON A.P_GRCODE = B.GR_CODE
                LEFT JOIN BROKERMST AS C WITH (NOLOCK) ON A.P_BRCODE = C.BR_CODE
                WHERE (DBO.INSTR(1, B.GR_NAME, 'DEB') <> 0 OR A.P_GRCODE = 4 OR DBO.INSTR(1, B.GR_NAME, 'CRE') <> 0)
                  AND B.GR_GPNP = 'BALANCE SHEET'
                  AND (A.P_GRCODE = 4 OR A.P_GST_STATE <> '')
                  AND (A.P_VIEW IS NULL OR A.P_VIEW <> 'UNSEEN')
                  AND (@Query IS NULL OR A.P_NAME LIKE @Query OR ISNULL(A.P_GST_IN, '') LIKE @Query)
                ORDER BY A.P_NAME";

            var param = new { Query = string.IsNullOrWhiteSpace(query) ? null : $"%{query.Trim()}%" };
            return (await conn.QueryAsync<MaterialReceiptPartyLookupDto>(sql, param)).ToList();
        }

        // =========================================================================
        // 6. Item Catalog Search (Line 14 TOP 150)
        // =========================================================================
        public async Task<List<MaterialReceiptItemLookupDto>> SearchItemsAsync(string? query)
        {
            using var conn = CreateConnection();
            await conn.OpenAsync();

            var sql = @"
                SELECT TOP 150 
                    IM.I_CODE AS ItemCode,
                    IM.I_NAME1 AS ItemName,
                    ISNULL(UM.UNIT_CODE, 0) AS UnitCode,
                    ISNULL(UM.UNIT_NAME, '') AS UnitName,
                    ISNULL(IM.I_HSN, '') AS Hsn,
                    LOC.LOCATION AS Location,
                    CAST(ISNULL(IM.I_PNET, 0) AS DECIMAL(18,3)) AS Mrp,
                    D.SKU_QNAME AS Design,
                    D.SKU_BRAND AS Brand,
                    D.SKU_SHADENM AS Shade,
                    D.SKU_GRADE AS Grade,
                    CAT.CAT_SHORT AS GoodsType,
                    ISNULL(E.TAX_IGPER, 0) AS TaxSlab,
                    '24' AS State,
                    CASE WHEN J.UNIT_CODE IS NULL OR J.UNIT_CODE = 0 THEN ISNULL(UM.UNIT_CODE, 0) ELSE J.UNIT_CODE END AS SecUCode,
                    CASE WHEN J.UNIT_CODE IS NULL OR J.UNIT_CODE = 0 THEN ISNULL(UM.UNIT_NAME, '') ELSE J.UNIT_NAME END AS SecUnit,
                    ISNULL(C.SIM_CONVQTY, 1) AS Conversion
                FROM ITEMMST AS IM WITH (NOLOCK)
                LEFT OUTER JOIN UNITMST AS UM WITH (NOLOCK) ON UM.UNIT_CODE = IM.I_UOM
                LEFT JOIN LOCATIONMST AS LOC WITH (NOLOCK) ON IM.I_YARN7 = LOC.LOC_CODE
                LEFT JOIN CATEGORYMST AS CAT WITH (NOLOCK) ON IM.I_CID = CAT.CAT_CODE
                LEFT JOIN SKUMST AS D WITH (NOLOCK) ON IM.I_CODE = D.SKU_CODE
                LEFT JOIN TAX_SLAB_MST AS E WITH (NOLOCK) ON IM.I_TAXSLAB = E.TAX_CODE
                LEFT JOIN SUBITEMMST AS C WITH (NOLOCK) ON IM.I_CODE = C.SIM_CODE
                LEFT JOIN UNITMST AS J WITH (NOLOCK) ON C.SIM_SECUNIT = J.UNIT_CODE
                LEFT JOIN WIPMST AS W1 WITH (NOLOCK) ON IM.I_PREFIX = W1.WIP_CODE
                WHERE (@Query IS NULL OR IM.I_CODE LIKE @Query OR IM.I_NAME1 LIKE @Query)
                ORDER BY IM.I_NAME1";

            var param = new { Query = string.IsNullOrWhiteSpace(query) ? null : $"%{query.Trim()}%" };
            return (await conn.QueryAsync<MaterialReceiptItemLookupDto>(sql, param)).ToList();
        }

        // =========================================================================
        // 7. Merge Numbers (Line 17) & Shades (Lines 18-20)
        // =========================================================================
        public async Task<List<string>> GetMergeNumbersAsync(string itemCode)
        {
            using var conn = CreateConnection();
            await conn.OpenAsync();

            var sql = @"
                SELECT DISTINCT PLI_LOT 
                FROM WIP_MERGE_NO_LIST WITH (NOLOCK)
                WHERE CODE <> PLI_LOT AND CODE = @ItemCode 
                ORDER BY PLI_LOT";

            return (await conn.QueryAsync<string>(sql, new { ItemCode = itemCode.Trim() })).ToList();
        }

        public async Task<List<string>> GetShadesAsync()
        {
            using var conn = CreateConnection();
            await conn.OpenAsync();

            var sql = @"
                SELECT DISTINCT PSHADE_CODE 
                FROM PKSHADE WITH (NOLOCK)
                WHERE (PSHADE_ACTIVE = 0 OR PSHADE_ACTIVE IS NULL) 
                ORDER BY PSHADE_CODE";

            return (await conn.QueryAsync<string>(sql)).ToList();
        }

        // =========================================================================
        // 8. Remark Autocomplete Suggestions (Lines 24-26)
        // =========================================================================
        public async Task<List<string>> GetRemarkSuggestionsAsync(string? query)
        {
            using var conn = CreateConnection();
            await conn.OpenAsync();

            string sql;
            object param;
            if (string.IsNullOrWhiteSpace(query))
            {
                sql = "SELECT TOP 30 REMARK FROM MATERIAL_REC_MST WITH (NOLOCK) WHERE REMARK IS NOT NULL AND REMARK <> '' GROUP BY REMARK ORDER BY REMARK";
                param = new { };
            }
            else
            {
                sql = "SELECT TOP 30 REMARK FROM MATERIAL_REC_MST WITH (NOLOCK) WHERE REMARK IS NOT NULL AND REMARK LIKE @Query GROUP BY REMARK ORDER BY REMARK";
                param = new { Query = $"%{query.Trim()}%" };
            }

            return (await conn.QueryAsync<string>(sql, param)).ToList();
        }

        // =========================================================================
        // 9. Pending PO Selection (for AGAINST PO Mode)
        // =========================================================================
        public async Task<List<MaterialReceiptPendingPoSummaryDto>> GetPendingPosAsync(int? partyCode, string? search)
        {
            using var conn = CreateConnection();
            await conn.OpenAsync();

            var filters = new List<string>
            {
                "ISNULL(pod.closePO, 0) = 0",
                "ISNULL(pod.IsReject, 0) = 0",
                "ISNULL(pod.IsHold, 0) = 0",
                "(ISNULL(pod.Qty, 0) - ISNULL(mr.MrnQty, 0)) > 0.0001"
            };

            var param = new DynamicParameters();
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

            var whereClause = string.Join(" AND ", filters);

            var sql = $@"
                SELECT 
                    pom.Po_No AS PoNo,
                    pom.PO_Date AS PoDate,
                    ISNULL(pom.P_Code, 0) AS PartyCode,
                    ISNULL(pm.P_NAME, '') AS PartyName,
                    ISNULL(pod.P_Id, 0) AS PId,
                    ISNULL(pod.SrNo, 1) AS SrNo,
                    ISNULL(pod.I_Code, '') AS ItemCode,
                    ISNULL(im.I_NAME1, '') AS ItemName,
                    ISNULL(pod.UOM, 0) AS UnitCode,
                    ISNULL(um.UNIT_NAME, '') AS UnitName,
                    ISNULL(pod.Kh_Code, 0) AS KhCode,
                    ISNULL(km.KH_NAME, '') AS KhName,
                    ISNULL(pod.mrgno, '') AS MergeNo,
                    ISNULL(im.I_HSN, '') AS Hsn,
                    ISNULL(pod.Qty, 0) AS PoQty,
                    (ISNULL(pod.Qty, 0) - ISNULL(mr.MrnQty, 0)) AS PendQty,
                    ISNULL(pod.Rate, 0) AS Rate,
                    ISNULL(pod.disc, 0) AS Disc,
                    (ISNULL(pod.Qty, 0) * ISNULL(pod.Rate, 0)) AS Amount
                FROM Pur_Ord_Mst AS pom WITH (NOLOCK)
                INNER JOIN Pur_Ordr_Det AS pod WITH (NOLOCK) ON pom.Po_No = pod.po_no
                LEFT JOIN PARTYMST AS pm WITH (NOLOCK) ON pom.P_Code = pm.P_Code
                LEFT JOIN ITEMMST AS im WITH (NOLOCK) ON pod.I_Code = im.I_Code
                LEFT JOIN UNITMST AS um WITH (NOLOCK) ON pod.UOM = um.UNIT_CODE
                LEFT JOIN KHATAMST AS km WITH (NOLOCK) ON pod.Kh_Code = km.KH_CODE
                OUTER APPLY (
                    SELECT SUM(AccQty) AS MrnQty 
                    FROM Material_Rec_Det WITH (NOLOCK)
                    WHERE PO_No1 = pod.po_no AND MRD_PID = pod.P_Id
                ) AS mr
                WHERE {whereClause}
                ORDER BY pom.PO_Date DESC, pom.Po_No DESC, pod.SrNo ASC";

            var lines = (await conn.QueryAsync<MaterialReceiptPendingPoLineDto>(sql, param)).ToList();

            var groups = lines
                .GroupBy(l => l.PoNo)
                .Select(g =>
                {
                    var first = g.First();
                    var poLines = g.ToList();
                    return new MaterialReceiptPendingPoSummaryDto
                    {
                        PoNo = first.PoNo,
                        PoDate = first.PoDate,
                        PartyCode = first.PartyCode,
                        PartyName = first.PartyName,
                        TotalItems = poLines.Count,
                        TotalPoQty = poLines.Sum(x => x.PoQty),
                        TotalPendQty = poLines.Sum(x => x.PendQty),
                        Lines = poLines
                    };
                })
                .ToList();

            return groups;
        }

        // =========================================================================
        // 10. Pending Gate Entry Selection (for GATE ENTRY Mode)
        // =========================================================================
        public async Task<List<MaterialReceiptPendingGeSummaryDto>> GetPendingGateEntriesAsync(int? partyCode, string? search)
        {
            using var conn = CreateConnection();
            await conn.OpenAsync();

            var filters = new List<string>
            {
                "ISNULL(gem.GE_Mode, '') <> 'CANCEL'"
            };

            var param = new DynamicParameters();
            if (partyCode.HasValue && partyCode.Value > 0)
            {
                filters.Add("gem.P_Code = @PartyCode");
                param.Add("PartyCode", partyCode.Value);
            }
            if (!string.IsNullOrWhiteSpace(search))
            {
                filters.Add("(gem.GE_no LIKE @Search OR ISNULL(pm.P_NAME, '') LIKE @Search OR ISNULL(gem.ChNo, '') LIKE @Search)");
                param.Add("Search", $"%{search.Trim()}%");
            }

            var whereClause = string.Join(" AND ", filters);

            var sql = $@"
                SELECT TOP 100
                    gem.GE_no AS GeNo,
                    gem.GE_Date AS GeDate,
                    ISNULL(gem.gateno, 0) AS GateNo,
                    ISNULL(gem.P_Code, 0) AS PartyCode,
                    ISNULL(pm.P_NAME, '') AS PartyName,
                    ISNULL(gem.Vehi_No, '') AS VehicleNo,
                    ISNULL(gem.ChNo, '') AS ChlnNo,
                    gem.GE_Date AS ChlnDate,
                    ISNULL(ged.SrNo, 1) AS SrNo,
                    ISNULL(pod.P_Id, ISNULL(ged.P_id, 0)) AS PId,
                    ISNULL(ged.PO_No, '') AS PoNo,
                    ISNULL(ged.I_Code, '') AS ItemCode,
                    ISNULL(im.I_NAME1, '') AS ItemName,
                    ISNULL(ged.UOM, 0) AS UnitCode,
                    ISNULL(um.UNIT_NAME, '') AS UnitName,
                    ISNULL(ged.kh_code, 0) AS KhCode,
                    ISNULL(km.KH_NAME, '') AS KhName,
                    ISNULL(ged.MERGE_NO, '') AS MergeNo,
                    ISNULL(ged.Qty, 0) AS GateQty,
                    ISNULL(pod.Qty, 0) AS PoQty,
                    (ISNULL(ged.Qty, 0) - ISNULL(mr.MrnQty, 0)) AS PendQty
                FROM GateEntryMst AS gem WITH (NOLOCK)
                INNER JOIN GateEntryDet AS ged WITH (NOLOCK) ON gem.GE_no = ged.ge_no
                LEFT JOIN PARTYMST AS pm WITH (NOLOCK) ON gem.P_Code = pm.P_Code
                LEFT JOIN ITEMMST AS im WITH (NOLOCK) ON ged.I_Code = im.I_Code
                LEFT JOIN UNITMST AS um WITH (NOLOCK) ON ged.UOM = um.UNIT_CODE
                LEFT JOIN KHATAMST AS km WITH (NOLOCK) ON ged.kh_code = km.KH_CODE
                LEFT JOIN Pur_Ordr_Det AS pod WITH (NOLOCK)
                  ON pod.po_no = ged.PO_no
                 AND (pod.P_Id = ged.P_Id OR (ged.P_Id > 0 AND pod.SrNo = ged.P_Id AND pod.I_Code = ged.I_Code))
                OUTER APPLY (
                    SELECT SUM(AccQty) AS MrnQty 
                    FROM Material_Rec_Det WITH (NOLOCK)
                    WHERE ge_no = gem.GE_no AND MRD_GID = ged.SrNo
                ) AS mr
                WHERE {whereClause} AND (ISNULL(ged.Qty, 0) - ISNULL(mr.MrnQty, 0)) > 0.0001
                ORDER BY gem.GE_Date DESC, gem.GE_no DESC, ged.SrNo ASC";

            var rows = (await conn.QueryAsync<MaterialReceiptPendingGeFlatRow>(sql, param)).ToList();

            var groups = rows
                .GroupBy(r => r.GeNo)
                .Select(g =>
                {
                    var first = g.First();
                    var lines = g.Select(r => new MaterialReceiptPendingGeLineDto
                    {
                        GeNo = r.GeNo,
                        GId = r.SrNo,
                        SrNo = r.SrNo,
                        PoNo = r.PoNo,
                        PId = r.PId,
                        ItemCode = r.ItemCode,
                        ItemName = r.ItemName,
                        UnitCode = r.UnitCode,
                        UnitName = r.UnitName,
                        KhCode = r.KhCode,
                        KhName = r.KhName,
                        MergeNo = r.MergeNo,
                        GateQty = r.GateQty,
                        PoQty = r.PoQty,
                        PendQty = r.PendQty
                    }).ToList();

                    return new MaterialReceiptPendingGeSummaryDto
                    {
                        GeNo = first.GeNo,
                        GeDate = first.GeDate,
                        GateNo = first.GateNo,
                        PartyCode = first.PartyCode,
                        PartyName = first.PartyName,
                        VehicleNo = first.VehicleNo,
                        ChlnNo = first.ChlnNo,
                        ChlnDate = first.ChlnDate,
                        TotalItems = lines.Count,
                        TotalQty = lines.Sum(x => x.GateQty),
                        Lines = lines
                    };
                })
                .ToList();

            return groups;
        }

        // =========================================================================
        // 11. Charges Breakdown (Line 28)
        // =========================================================================
        public async Task<List<MaterialReceiptChargeDto>> GetChargesAsync(string? mrnNo)
        {
            using var conn = CreateConnection();
            await conn.OpenAsync();

            var codeParam = string.IsNullOrWhiteSpace(mrnNo) ? "DEFAULT" : mrnNo.Trim();

            var sql = @"
                SELECT 
                    CM.PRIORITY AS Priority,
                    ISNULL(CD.ID, 0) AS Id,
                    CM.CHG_ID AS ChgId,
                    CM.CHG_NAME AS ChgName,
                    ISNULL(CD.PER, 0) AS Per,
                    ISNULL(CD.AMT, 0) AS Amt,
                    ISNULL(CM.ADDLESS, '+') AS AddLess,
                    CM.EXP AS Exp
                FROM CHARGESMST AS CM WITH (NOLOCK)
                LEFT OUTER JOIN CHARGESDET AS CD WITH (NOLOCK) 
                    ON CM.CHG_ID = CD.CHG_ID AND CD.CODE = @Code AND CD.MODE = 'MRN' AND CD.IST <> 0
                WHERE CM.LOC <> 0 AND (CM.CHG_GRN <> 0 OR CD.ID IS NOT NULL)
                ORDER BY CM.PRIORITY ASC, CM.CHG_ID ASC";

            var charges = (await conn.QueryAsync<MaterialReceiptChargeDto>(sql, new { Code = codeParam })).ToList();
            return charges;
        }

        // =========================================================================
        // 12. Full Save / Update Atomic Transaction
        // =========================================================================
        public async Task<string> SaveReceiptAsync(MaterialReceiptSaveRequestDto request, string username, string workstationLocation)
        {
            using var conn = CreateConnection();
            await conn.OpenAsync();
            using var trans = conn.BeginTransaction();

            try
            {
                var targetDate = request.MrnDate.Date;

                // 1. Period lock validation
                var lockCheck = await conn.ExecuteScalarAsync<int>(
                    "SELECT COUNT(1) FROM LOCKDATAMST WITH (NOLOCK) WHERE @TargetDate = LDM_STDT",
                    new { TargetDate = targetDate }, trans);

                if (lockCheck > 0)
                {
                    throw new InvalidOperationException($"Posting on {targetDate:yyyy-MM-dd} is locked by system administrator.");
                }

                // 2. Auto-Sequence Number if new
                string mrnNo = request.MrnNo?.Trim() ?? string.Empty;
                var (fyStart, _, fySuffix) = GetFinancialYearBounds(targetDate);

                if (string.IsNullOrWhiteSpace(mrnNo) || mrnNo.Contains("NEW", StringComparison.OrdinalIgnoreCase))
                {
                    var seqSql = @"
                        SELECT ISNULL(MAX(DBO.VAL(SUBSTRING(MRNNO,6,6))), 0)
                        FROM MATERIAL_REC_MST WITH (UPDLOCK, HOLDLOCK)
                        WHERE GOMODE = 'ROW MATERIAL' 
                          AND MRNDATE >= @FyStart 
                          AND LEFT(MRNNO,4) = 'ROWM'";

                    var maxSeq = await conn.ExecuteScalarAsync<int>(seqSql, new { FyStart = fyStart }, trans);
                    mrnNo = $"ROWM/{(maxSeq + 1):D6}/{fySuffix:D2}";
                }

                // 3. Idempotent cleanup of prior child records (Lines 38-41, 53-54)
                await conn.ExecuteAsync("DELETE FROM Size_Trans WHERE mode = 'MRN' AND Code = @MrnNo", new { MrnNo = mrnNo }, trans);
                await conn.ExecuteAsync("DELETE FROM ChargesDet WHERE mode = 'MRN' AND Code = @MrnNo", new { MrnNo = mrnNo }, trans);
                await conn.ExecuteAsync("DELETE FROM PALLETMST WHERE PLT_VOUNO = @MrnNo", new { MrnNo = mrnNo }, trans);
                await conn.ExecuteAsync("DELETE FROM PALLETDESC WHERE PLD_BOXNO = @MrnNo", new { MrnNo = mrnNo }, trans);
                await conn.ExecuteAsync("DELETE FROM ConditionDet WHERE code = @MrnNo", new { MrnNo = mrnNo }, trans);
                await conn.ExecuteAsync("DELETE FROM stockregnew WHERE SR_Code = @MrnNo AND mode in ('GRN','Short','GRNREJ','Ret.GRN','GRNACC')", new { MrnNo = mrnNo }, trans);
                await conn.ExecuteAsync("DELETE FROM Material_Rec_Det WHERE mrnno = @MrnNo", new { MrnNo = mrnNo }, trans);
                await conn.ExecuteAsync("DELETE FROM Material_Rec_Mst WHERE mrnno = @MrnNo", new { MrnNo = mrnNo }, trans);

                // 4. Insert Header (Line 42)
                var insertHeaderSql = @"
                    INSERT INTO Material_Rec_Mst (
                        MRNNo, MRNDate, Dept_Code, Str_Code, P_Code, PO_NO, PODate, GateNo, 
                        BillNo, BillDate, ChlnNo, ChDate, TotPnd, TotOrdQty, TotChln, TotAcc, 
                        Mode, GRMMODE, totadd, ModVat, curr, exvendor, Remark, gomode, totless, 
                        GRN_Vehi, GRN_Gross, GRN_LOC, GRN_EDate, GRN_Usrname, GRN_EMode, 
                        GRN_CapMode, TypeID, isINSP, isImport, FromPO, isGP, GRN_BillNo, 
                        cgamt, sgamt, igamt, MRM_ADDCD, MRM_BrCode
                    ) VALUES (
                        @MrnNo, @MrnDate, @DeptCode, @StrCode, @PartyCode, @PoNo, @PoDate, @GateNo,
                        @BillNo, @BillDate, @ChlnNo, @ChDate, @TotPnd, @TotOrdQty, @TotChln, @TotAcc,
                        @Mode, @GrmMode, @TotAdd, @ModVat, '', @ExVendor, @Remark, @GoMode, @TotLess,
                        @VehicleNo, @GrossAmt, @WorkstationLocation, GETDATE(), @Username, 'New',
                        @GrnCapMode, 0, 0, 0, 0, 0, '',
                        @CgAmt, @SgAmt, @IgAmt, 0, 1
                    )";

                await conn.ExecuteAsync(insertHeaderSql, new
                {
                    MrnNo = mrnNo,
                    MrnDate = targetDate,
                    DeptCode = request.DeptCode <= 0 ? 1 : request.DeptCode,
                    StrCode = request.StrCode <= 0 ? 1 : request.StrCode,
                    PartyCode = request.PartyCode,
                    PoNo = request.PoNo ?? "Y",
                    PoDate = request.PoDate ?? targetDate,
                    GateNo = request.GateNo ?? 0,
                    BillNo = request.BillNo ?? string.Empty,
                    BillDate = request.BillDate ?? targetDate,
                    ChlnNo = request.ChlnNo ?? string.Empty,
                    ChDate = request.ChDate ?? targetDate,
                    TotPnd = request.TotPnd,
                    TotOrdQty = request.TotOrdQty,
                    TotChln = request.TotChln,
                    TotAcc = request.TotAcc,
                    Mode = request.Mode ?? "DIRECT",
                    GrmMode = request.GrmMode ?? "LOCAL",
                    TotAdd = request.TotAdd,
                    ModVat = request.ModVat ?? "No",
                    ExVendor = request.ExVendor ?? request.PartyCode.ToString(),
                    Remark = request.Remark ?? string.Empty,
                    GoMode = request.GoMode ?? "Row Material",
                    TotLess = request.TotLess,
                    VehicleNo = request.VehicleNo ?? string.Empty,
                    GrossAmt = request.GrossAmt,
                    WorkstationLocation = workstationLocation,
                    Username = username,
                    GrnCapMode = short.TryParse(request.GrnCapMode, out var cMode) ? cMode : (short)4,
                    CgAmt = request.CgAmt,
                    SgAmt = request.SgAmt,
                    IgAmt = request.IgAmt
                }, trans);

                // 5. Insert Charges (Lines 43-52)
                var maxChgId = await conn.ExecuteScalarAsync<int>("SELECT ISNULL(MAX(Id), 3000) FROM ChargesDet WITH (UPDLOCK, HOLDLOCK)", transaction: trans);

                if (request.Charges != null && request.Charges.Count > 0)
                {
                    var chgInsertSql = @"
                        INSERT INTO ChargesDet (Id, Chg_Id, Code, Per, Amt, Mode, IST)
                        VALUES (@Id, @ChgId, @Code, @Per, @Amt, 'MRN', -1)";

                    foreach (var c in request.Charges)
                    {
                        maxChgId++;
                        await conn.ExecuteAsync(chgInsertSql, new
                        {
                            Id = maxChgId,
                            ChgId = c.ChgId,
                            Code = mrnNo,
                            Per = c.Per,
                            Amt = c.Amt
                        }, trans);
                    }
                }

                // 6. Insert Line Items (Line 55)
                if (request.Items != null && request.Items.Count > 0)
                {
                    var itemInsertSql = @"
                        INSERT INTO Material_Rec_Det (
                            MRNNo, MRD_Pid, MRD_GID, MRD_SrNo, I_COde, UOM, Mat_HSN, 
                            OrdQty, PendQty, ChlnQty, AccPcs, AccCops, AccQty, Rate, Disc, 
                            Amt, ExRate, TotValue, Bed_Value, Oth_Value, Freight, TotConsi, 
                            Insurance, [Leading], TotAssVal, PO_No1, Kh_Code, RejQty, GE_No, 
                            sndrate, SndAmt, mrgno, shade, GRN_ChlnAmt, mrd_shortQty, mrd_grad, 
                            MRD_Remark, Mrd_MakeId, MRD_DepCode, isinsp, isclose, isgp, 
                            CGPer, CGAmt, SGPer, SGAmt, IGPer, IGAmt, ConvUOM, ConvQty, 
                            Disp_Iss_Qty, mrd_tcsper, mrd_tcsamt, Box_ICode, Cops_ICode
                        ) VALUES (
                            @MRNNo, @MRD_Pid, @MRD_GID, @MRD_SrNo, @I_COde, @UOM, @Mat_HSN,
                            @OrdQty, @PendQty, @ChlnQty, @AccPcs, @AccCops, @AccQty, @Rate, @Disc,
                            @Amt, 0, 0, 0, @Others, @Freight, 0,
                            @Insurance, 0, @TotAssVal, @PO_No1, @Kh_Code, @RejQty, @GE_No,
                            0, 0, @mrgno, @shade, @GRN_ChlnAmt, @mrd_shortQty, @mrd_grad,
                            @MRD_Remark, @Mrd_MakeId, @MRD_DepCode, 0, 0, 0,
                            @CGPer, @CGAmt, @SGPer, @SGAmt, @IGPer, @IGAmt, @ConvUOM, @ConvQty,
                            0, @mrd_tcsper, @mrd_tcsamt, @Box_ICode, @Cops_ICode
                        )";

                    int srNo = 1;
                    foreach (var itm in request.Items)
                    {
                        await conn.ExecuteAsync(itemInsertSql, new
                        {
                            MRNNo = mrnNo,
                            MRD_Pid = itm.MrdPId,
                            MRD_GID = itm.MrdGId,
                            MRD_SrNo = srNo++,
                            I_COde = itm.ItemCode,
                            UOM = itm.Uom,
                            Mat_HSN = itm.MatHsn ?? string.Empty,
                            OrdQty = itm.OrdQty,
                            PendQty = itm.PendQty,
                            ChlnQty = itm.ChlnQty,
                            AccPcs = itm.AccPcs,
                            AccCops = itm.AccCops,
                            AccQty = itm.AccQty,
                            Rate = itm.Rate,
                            Disc = itm.Disc,
                            Amt = itm.Amt > 0 ? itm.Amt : (itm.AccQty * itm.Rate),
                            Others = itm.Others,
                            Freight = itm.Freight,
                            Insurance = itm.Insurance,
                            TotAssVal = itm.TotAssVal,
                            PO_No1 = itm.PoNo1 ?? string.Empty,
                            Kh_Code = itm.KhCode ?? request.KhCode ?? 0,
                            RejQty = itm.RejQty,
                            GE_No = itm.GeNo ?? string.Empty,
                            mrgno = itm.MrgNo ?? string.Empty,
                            shade = string.IsNullOrWhiteSpace(itm.Shade) ? "*" : itm.Shade,
                            GRN_ChlnAmt = itm.ChlnQty * itm.Rate,
                            mrd_shortQty = itm.ShortQty,
                            mrd_grad = itm.MrdGrad ?? string.Empty,
                            MRD_Remark = itm.MrdRemark ?? string.Empty,
                            Mrd_MakeId = itm.MrdMakeId,
                            MRD_DepCode = itm.MrdDepCode <= 0 ? request.DeptCode : itm.MrdDepCode,
                            CGPer = itm.CgPer,
                            CGAmt = itm.CgAmt,
                            SGPer = itm.SgPer,
                            SGAmt = itm.SgAmt,
                            IGPer = itm.IgPer,
                            IGAmt = itm.IgAmt,
                            ConvUOM = itm.ConvUom <= 0 ? itm.Uom : itm.ConvUom,
                            ConvQty = itm.ConvQty,
                            mrd_tcsper = itm.TcsPer,
                            mrd_tcsamt = itm.TcsAmt,
                            Box_ICode = itm.BoxICode ?? string.Empty,
                            Cops_ICode = itm.CopsICode ?? string.Empty
                        }, trans);
                    }
                }

                // 7. Update Job Master if JobId is specified (Line 56)
                if (!string.IsNullOrWhiteSpace(request.JobId))
                {
                    await conn.ExecuteAsync(
                        "UPDATE JOBMST SET JOB_GRNNO = @MrnNo WHERE JOBID = @JobId",
                        new { MrnNo = mrnNo, JobId = request.JobId.Trim() }, trans);
                }

                // 8. Stock Ledger Posting (Lines 57-58)
                var stockSql = @"
                    INSERT INTO stockregnew (
                        dt, I_Code, StkPcs, StkCops, I_Qty, MrgNo, Mat_Shade, Priority, 
                        SR_Code, P_Name, Amt, SR_Stk, Mode, kh_Code, SR_chg, SR_Srno, 
                        PO_NO, stk_qty, STORE_ID, TYPEID, Mat_Grade, PR_ID, mat_unit, mat_other, Stk_DivID
                    ) 
                    SELECT 
                        mrm.MRNDate, 
                        mrd.I_COde, 
                        mrd.AccPcs, 
                        mrd.AccCops, 
                        CASE WHEN mrd.ConvQty = 0 OR mrd.ConvQty IS NULL THEN mrd.AccQty - mrd.MRD_ShortQty ELSE mrd.ConvQty END,
                        mrd.mrgno, 
                        mrd.shade, 
                        -1 AS Priority,
                        mrm.mrnno AS Code, 
                        pm.P_Name, 
                        mrd.Amt + mrd.TotAssVal AS amt, 
                        'Y' AS SR_stk, 
                        'GRNACC' AS Mode, 
                        mrd.MRD_DepCode,
                        CASE WHEN mrm.GRN_Gross = 0 THEN 0 ELSE mrd.CGAmt + mrd.SGAmt + mrd.IGAmt + mrd.Freight + mrd.Insurance END AS SR_chg,
                        mrd.MRNID, 
                        mrd.PO_No1 AS PO_NO, 
                        mrd.AccQty - mrd.MRD_ShortQty, 
                        mrm.Str_Code, 
                        mrm.TypeID, 
                        mrd.MRD_Grad, 
                        mrm.P_Code, 
                        CASE WHEN mrd.ConvQty = 0 OR mrd.ConvQty IS NULL THEN mrd.UOM ELSE mrd.ConvUOM END, 
                        '', 
                        mrd.Kh_Code
                    FROM Material_Rec_Mst AS mrm WITH (NOLOCK)
                    INNER JOIN Material_Rec_Det AS mrd WITH (NOLOCK) ON mrm.mrnno = mrd.mrnno 
                    LEFT JOIN PARTYMST AS pm WITH (NOLOCK) ON pm.P_Code = mrm.P_Code 
                    WHERE mrm.mrnno = @MrnNo AND mrm.gomode <> 'Return'";

                await conn.ExecuteAsync(stockSql, new { MrnNo = mrnNo }, trans);

                // 9. Daybook Audit Trail Entries (Lines 37, 59)
                var partyName = await conn.ExecuteScalarAsync<string>(
                    "SELECT ISNULL(P_NAME, '') FROM PARTYMST WITH (NOLOCK) WHERE P_Code = @PCode",
                    new { PCode = request.PartyCode }, trans) ?? "PARTY";

                var firstItemName = request.Items?.FirstOrDefault()?.ItemName ?? "MATERIAL ITEM";

                // Item inward action
                var daybookItemSql = @"
                    INSERT INTO DAYBOOK (DB_DATE, DB_TYPE, DB_PNAME, DB_AMT, DB_REFNO, DB_ACTION, DB_TYP, DB_DR, DB_COMPNAME)
                    VALUES (GETDATE(), @Username, @ItemName, @Amt, @MrnNo, 'INSERT', 'INW', 1, @CompanyName)";

                await conn.ExecuteAsync(daybookItemSql, new
                {
                    Username = username,
                    ItemName = firstItemName,
                    Amt = request.TotAcc,
                    MrnNo = mrnNo,
                    CompanyName = _companyName
                }, trans);

                // Party inward action
                var daybookPartySql = @"
                    INSERT INTO DAYBOOK (DB_DATE, DB_TYPE, DB_PNAME, DB_AMT, DB_REFNO, DB_ACTION, DB_TYP, DB_DR, DB_COMPNAME)
                    VALUES (GETDATE(), @Username, @PartyName, @Amt, @MrnNo, 'NEW', 'INW', 1, @CompanyName)";

                await conn.ExecuteAsync(daybookPartySql, new
                {
                    Username = username,
                    PartyName = partyName,
                    Amt = request.TotAcc,
                    MrnNo = mrnNo,
                    CompanyName = _companyName
                }, trans);

                trans.Commit();
                return mrnNo;
            }
            catch
            {
                trans.Rollback();
                throw;
            }
        }

        // =========================================================================
        // 13. Delete Receipt
        // =========================================================================
        public async Task<bool> DeleteReceiptAsync(string mrnNo, string username)
        {
            using var conn = CreateConnection();
            await conn.OpenAsync();
            using var trans = conn.BeginTransaction();

            try
            {
                await conn.ExecuteAsync("DELETE FROM Size_Trans WHERE mode = 'MRN' AND Code = @MrnNo", new { MrnNo = mrnNo }, trans);
                await conn.ExecuteAsync("DELETE FROM ChargesDet WHERE mode = 'MRN' AND Code = @MrnNo", new { MrnNo = mrnNo }, trans);
                await conn.ExecuteAsync("DELETE FROM PALLETMST WHERE PLT_VOUNO = @MrnNo", new { MrnNo = mrnNo }, trans);
                await conn.ExecuteAsync("DELETE FROM PALLETDESC WHERE PLD_BOXNO = @MrnNo", new { MrnNo = mrnNo }, trans);
                await conn.ExecuteAsync("DELETE FROM ConditionDet WHERE code = @MrnNo", new { MrnNo = mrnNo }, trans);
                await conn.ExecuteAsync("DELETE FROM stockregnew WHERE SR_Code = @MrnNo AND mode in ('GRN','Short','GRNREJ','Ret.GRN','GRNACC')", new { MrnNo = mrnNo }, trans);
                await conn.ExecuteAsync("DELETE FROM Material_Rec_Det WHERE mrnno = @MrnNo", new { MrnNo = mrnNo }, trans);
                var affected = await conn.ExecuteAsync("DELETE FROM Material_Rec_Mst WHERE mrnno = @MrnNo", new { MrnNo = mrnNo }, trans);

                // Audit delete
                await conn.ExecuteAsync(@"
                    INSERT INTO DAYBOOK (DB_DATE, DB_TYPE, DB_PNAME, DB_AMT, DB_REFNO, DB_ACTION, DB_TYP, DB_DR, DB_COMPNAME)
                    VALUES (GETDATE(), @Username, 'MATERIAL RECEIPT DELETED', 0, @MrnNo, 'DELETE', 'INW', 0, @CompanyName)",
                    new { Username = username, MrnNo = mrnNo, CompanyName = _companyName }, trans);

                trans.Commit();
                return affected > 0;
            }
            catch
            {
                trans.Rollback();
                throw;
            }
        }
    }
}

using System;
using System.Collections.Generic;

namespace MMSERP.Api.Models
{
    // =========================================================================
    // 1. Book Selection DTO
    // =========================================================================
    public class MaterialReceiptBookDto
    {
        public string BookCode { get; set; } = string.Empty;
        public string BookName { get; set; } = string.Empty;
        public string Prefix { get; set; } = string.Empty;
        public string Description { get; set; } = string.Empty;
        public bool IsEnabled { get; set; } = false;
        public string StatusBadge { get; set; } = "Under Development";
        public string IconName { get; set; } = "inventory_2_rounded";
        public string ColorHex { get; set; } = "#2563EB";
    }

    // =========================================================================
    // 2. Main Grid Summary / Record List DTO
    // =========================================================================
    public class MaterialReceiptPagedListDto
    {
        public List<MaterialReceiptSummaryDto> Records { get; set; } = new();
        public int TotalCount { get; set; }
        public int Page { get; set; }
        public int PageSize { get; set; }
        public double KpiTotalChln { get; set; }
        public double KpiTotalAcc { get; set; }
        public double KpiTotalGross { get; set; }
        public double KpiTotalNet { get; set; }
    }

    public class MaterialReceiptSummaryDto
    {
        public string MrnNo { get; set; } = string.Empty;
        public DateTime MrnDate { get; set; }
        public int DeptCode { get; set; }
        public string DeptName { get; set; } = string.Empty;
        public int StrCode { get; set; }
        public string StrName { get; set; } = string.Empty;
        public int PartyCode { get; set; }
        public string PartyName { get; set; } = string.Empty;
        public string? Gstin { get; set; }
        public string? PoNo { get; set; }
        public DateTime? PoDate { get; set; }
        public int? GateNo { get; set; }
        public string? BillNo { get; set; }
        public DateTime? BillDate { get; set; }
        public string? ChlnNo { get; set; }
        public DateTime? ChDate { get; set; }
        public double TotChln { get; set; }
        public double TotAcc { get; set; }
        public double TotOrdQty { get; set; }
        public double TotPnd { get; set; }
        public string Mode { get; set; } = "DIRECT";
        public string GoMode { get; set; } = "Row Material";
        public string? GrmMode { get; set; } = "LOCAL";
        public double TotAdd { get; set; }
        public double TotLess { get; set; }
        public string? ExVendor { get; set; }
        public string? Remark { get; set; }
        public string? VehicleNo { get; set; }
        public double GrossAmt { get; set; }
        public double CgAmt { get; set; }
        public double SgAmt { get; set; }
        public double IgAmt { get; set; }
        public double NetAmt { get; set; }
        public int TotalItems { get; set; }
        public string? CreatedBy { get; set; }
        public DateTime? CreatedDate { get; set; }
    }

    // =========================================================================
    // 3. Line-Item Detail DTO
    // =========================================================================
    public class MaterialReceiptLineItemDto
    {
        public int MrdSrNo { get; set; } = 1;
        public int MrdPId { get; set; } = 0;
        public int MrdGId { get; set; } = 0;
        public string ItemCode { get; set; } = string.Empty;
        public string ItemName { get; set; } = string.Empty;
        public int Uom { get; set; }
        public string UnitName { get; set; } = string.Empty;
        public string MatHsn { get; set; } = string.Empty;
        public double OrdQty { get; set; } = 0;
        public double PendQty { get; set; } = 0;
        public double ChlnQty { get; set; } = 0;
        public double AccPcs { get; set; } = 0;
        public double AccCops { get; set; } = 0;
        public double AccQty { get; set; } = 0;
        public double ShortQty { get; set; } = 0;
        public double RejQty { get; set; } = 0;
        public double Rate { get; set; } = 0;
        public double Disc { get; set; } = 0;
        public double Amt { get; set; } = 0;
        public double Others { get; set; } = 0;
        public double Freight { get; set; } = 0;
        public double Insurance { get; set; } = 0;
        public double TotAssVal { get; set; } = 0;
        public string PoNo1 { get; set; } = string.Empty;
        public int? KhCode { get; set; }
        public string? KhName { get; set; }
        public string GeNo { get; set; } = string.Empty;
        public string MrgNo { get; set; } = string.Empty;
        public string Shade { get; set; } = "*";
        public string MrdGrad { get; set; } = string.Empty;
        public string MrdRemark { get; set; } = string.Empty;
        public int MrdMakeId { get; set; } = 0;
        public string? MakeName { get; set; }
        public int MrdDepCode { get; set; } = 1;
        public string? DepartmentName { get; set; }
        public double CgPer { get; set; } = 0;
        public double CgAmt { get; set; } = 0;
        public double SgPer { get; set; } = 0;
        public double SgAmt { get; set; } = 0;
        public double IgPer { get; set; } = 0;
        public double IgAmt { get; set; } = 0;
        public int ConvUom { get; set; } = 0;
        public string? ConvUnitName { get; set; }
        public double ConvQty { get; set; } = 0;
        public double TcsPer { get; set; } = 0;
        public double TcsAmt { get; set; } = 0;
        public string? GoodsType { get; set; }
        public double TolPer { get; set; } = 0;
        public string BoxICode { get; set; } = string.Empty;
        public string CopsICode { get; set; } = string.Empty;
    }

    // =========================================================================
    // 4. Landed Charges DTO
    // =========================================================================
    public class MaterialReceiptChargeDto
    {
        public int Id { get; set; } = 0;
        public int ChgId { get; set; }
        public string ChgName { get; set; } = string.Empty;
        public double Per { get; set; } = 0;
        public double Amt { get; set; } = 0;
        public string AddLess { get; set; } = "+"; // + or -
        public string? Exp { get; set; }
        public int Priority { get; set; } = 0;
    }

    // =========================================================================
    // 5. Full Material Receipt Detail (Header + Lines + Charges)
    // =========================================================================
    public class MaterialReceiptDetailDto
    {
        public string MrnNo { get; set; } = string.Empty;
        public DateTime MrnDate { get; set; } = DateTime.Today;
        public int DeptCode { get; set; } = 1;
        public string DeptName { get; set; } = string.Empty;
        public int StrCode { get; set; } = 1;
        public string StrName { get; set; } = string.Empty;
        public int PartyCode { get; set; }
        public string PartyName { get; set; } = string.Empty;
        public string? Gstin { get; set; }
        public string? State { get; set; }
        public string? Address { get; set; }
        public string? PartyGroup { get; set; }
        public int? BrokerCode { get; set; }
        public string? AgentName { get; set; }
        public string? PoNo { get; set; }
        public DateTime? PoDate { get; set; }
        public int? GateNo { get; set; }
        public DateTime? GateDate { get; set; }
        public string? BillNo { get; set; }
        public DateTime? BillDate { get; set; }
        public string? ChlnNo { get; set; }
        public DateTime? ChDate { get; set; }
        public string? LrNo { get; set; }
        public string Mode { get; set; } = "DIRECT"; // DIRECT, AGAINST PO, GATE ENTRY
        public string GoMode { get; set; } = "Row Material";
        public string GrmMode { get; set; } = "LOCAL";
        public string FromLocation { get; set; } = string.Empty;
        public string SecondaryMode { get; set; } = string.Empty;
        public string? VehicleNo { get; set; }
        public string? ExVendor { get; set; }
        public string ModVat { get; set; } = "No";
        public string? Remark { get; set; }
        public string GrnCapMode { get; set; } = "4";
        public int? LabourCode { get; set; }
        public string? LabourName { get; set; }
        public int? KhCode { get; set; }
        public string? KhName { get; set; }
        public double TotChln { get; set; } = 0;
        public double TotAcc { get; set; } = 0;
        public double TotOrdQty { get; set; } = 0;
        public double TotPnd { get; set; } = 0;
        public double TotAdd { get; set; } = 0;
        public double TotLess { get; set; } = 0;
        public double GrossAmt { get; set; } = 0;
        public double CgAmt { get; set; } = 0;
        public double SgAmt { get; set; } = 0;
        public double IgAmt { get; set; } = 0;
        public double NetAmt { get; set; } = 0;
        public string? CreatedBy { get; set; }
        public DateTime? CreatedDate { get; set; }

        public List<MaterialReceiptLineItemDto> Items { get; set; } = new();
        public List<MaterialReceiptChargeDto> Charges { get; set; } = new();
    }

    // =========================================================================
    // 6. Save / Update Request Payload
    // =========================================================================
    public class MaterialReceiptSaveRequestDto
    {
        public string? MrnNo { get; set; }
        public DateTime MrnDate { get; set; } = DateTime.Today;
        public int DeptCode { get; set; } = 1;
        public int StrCode { get; set; } = 1;
        public int PartyCode { get; set; }
        public string? PoNo { get; set; }
        public DateTime? PoDate { get; set; }
        public int? GateNo { get; set; }
        public DateTime? GateDate { get; set; }
        public string? BillNo { get; set; }
        public DateTime? BillDate { get; set; }
        public string? ChlnNo { get; set; }
        public DateTime? ChDate { get; set; }
        public string? LrNo { get; set; }
        public string Mode { get; set; } = "DIRECT"; // DIRECT, AGAINST PO, GATE ENTRY
        public string GoMode { get; set; } = "Row Material";
        public string GrmMode { get; set; } = "LOCAL";
        public string? VehicleNo { get; set; }
        public string? ExVendor { get; set; }
        public string ModVat { get; set; } = "No";
        public string? Remark { get; set; }
        public string GrnCapMode { get; set; } = "4";
        public int? LabourCode { get; set; }
        public int? KhCode { get; set; }
        public double TotChln { get; set; } = 0;
        public double TotAcc { get; set; } = 0;
        public double TotOrdQty { get; set; } = 0;
        public double TotPnd { get; set; } = 0;
        public double TotAdd { get; set; } = 0;
        public double TotLess { get; set; } = 0;
        public double GrossAmt { get; set; } = 0;
        public double CgAmt { get; set; } = 0;
        public double SgAmt { get; set; } = 0;
        public double IgAmt { get; set; } = 0;
        public double NetAmt { get; set; } = 0;
        public string? JobId { get; set; }

        public List<MaterialReceiptLineItemDto> Items { get; set; } = new();
        public List<MaterialReceiptChargeDto> Charges { get; set; } = new();
    }

    // =========================================================================
    // 7. Lookups DTO (Stores, Labours, Cap Locations, Khata, Next Sequence)
    // =========================================================================
    public class MaterialReceiptLookupsDto
    {
        public string NextMrnNo { get; set; } = string.Empty;
        public bool IsDateLocked { get; set; } = false;
        public string? LockMessage { get; set; }
        public List<LookupItemDto> Stores { get; set; } = new();
        public List<LookupItemDto> Departments { get; set; } = new();
        public List<LookupItemDto> Labours { get; set; } = new();
        public List<LookupItemDto> CostCenters { get; set; } = new();
        public List<LookupItemDto> CapLocations { get; set; } = new();
        public List<string> Modes { get; set; } = new() { "DIRECT", "AGAINST PO", "GATE ENTRY" };
        public List<MaterialReceiptChargeDto> DefaultCharges { get; set; } = new();
    }

    public class LookupItemDto
    {
        public int Code { get; set; }
        public string Name { get; set; } = string.Empty;
        public string? Extra { get; set; }
    }

    // =========================================================================
    // 8. Party Lookup Search DTO
    // =========================================================================
    public class MaterialReceiptPartyLookupDto
    {
        public int PartyCode { get; set; }
        public string PartyName { get; set; } = string.Empty;
        public string? ContactPerson { get; set; }
        public string? Gstin { get; set; }
        public string? State { get; set; }
        public string? Address { get; set; }
        public string? PartyGroup { get; set; }
        public int? BrokerCode { get; set; }
        public string? AgentName { get; set; }
    }

    // =========================================================================
    // 9. Item Catalog Lookup Search DTO (Matches TOP 150 query)
    // =========================================================================
    public class MaterialReceiptItemLookupDto
    {
        public string ItemCode { get; set; } = string.Empty;
        public string ItemName { get; set; } = string.Empty;
        public int UnitCode { get; set; }
        public string UnitName { get; set; } = string.Empty;
        public string Hsn { get; set; } = string.Empty;
        public string? Location { get; set; }
        public decimal Mrp { get; set; }
        public string? Design { get; set; }
        public string? Brand { get; set; }
        public string? Shade { get; set; }
        public string? Grade { get; set; }
        public string? GoodsType { get; set; }
        public decimal TaxSlab { get; set; }
        public string State { get; set; } = "24";
        public int SecUCode { get; set; }
        public string SecUnit { get; set; } = string.Empty;
        public decimal Conversion { get; set; } = 1;
    }

    // =========================================================================
    // 10. Pending PO Selection DTOs
    // =========================================================================
    public class MaterialReceiptPendingPoSummaryDto
    {
        public string PoNo { get; set; } = string.Empty;
        public DateTime PoDate { get; set; }
        public int PartyCode { get; set; }
        public string PartyName { get; set; } = string.Empty;
        public int TotalItems { get; set; }
        public double TotalPoQty { get; set; }
        public double TotalPendQty { get; set; }
        public List<MaterialReceiptPendingPoLineDto> Lines { get; set; } = new();
    }

    public class MaterialReceiptPendingPoLineDto
    {
        public string PoNo { get; set; } = string.Empty;
        public DateTime PoDate { get; set; }
        public int PartyCode { get; set; }
        public string PartyName { get; set; } = string.Empty;
        public int PId { get; set; }
        public int SrNo { get; set; }
        public string ItemCode { get; set; } = string.Empty;
        public string ItemName { get; set; } = string.Empty;
        public int UnitCode { get; set; }
        public string UnitName { get; set; } = string.Empty;
        public int KhCode { get; set; }
        public string KhName { get; set; } = string.Empty;
        public string MergeNo { get; set; } = string.Empty;
        public string Shade { get; set; } = string.Empty;
        public string Grade { get; set; } = string.Empty;
        public string Hsn { get; set; } = string.Empty;
        public double PoQty { get; set; }
        public double PendQty { get; set; }
        public double Rate { get; set; }
        public double Disc { get; set; }
        public double Amount { get; set; }
        public double CgPer { get; set; }
        public double SgPer { get; set; }
        public double IgPer { get; set; }
    }

    // =========================================================================
    // 11. Pending Gate Entry Selection DTOs
    // =========================================================================
    public class MaterialReceiptPendingGeSummaryDto
    {
        public string GeNo { get; set; } = string.Empty;
        public DateTime GeDate { get; set; }
        public int GateNo { get; set; }
        public int PartyCode { get; set; }
        public string PartyName { get; set; } = string.Empty;
        public string? VehicleNo { get; set; }
        public string? ChlnNo { get; set; }
        public DateTime? ChlnDate { get; set; }
        public int TotalItems { get; set; }
        public double TotalQty { get; set; }
        public List<MaterialReceiptPendingGeLineDto> Lines { get; set; } = new();
    }

    public class MaterialReceiptPendingGeLineDto
    {
        public string GeNo { get; set; } = string.Empty;
        public int GId { get; set; }
        public int SrNo { get; set; }
        public string? PoNo { get; set; }
        public int PId { get; set; }
        public string ItemCode { get; set; } = string.Empty;
        public string ItemName { get; set; } = string.Empty;
        public int UnitCode { get; set; }
        public string UnitName { get; set; } = string.Empty;
        public int KhCode { get; set; }
        public string KhName { get; set; } = string.Empty;
        public string MergeNo { get; set; } = string.Empty;
        public double GateQty { get; set; }
        public double PoQty { get; set; }
        public double PendQty { get; set; }
    }

    public class MaterialReceiptPendingGeFlatRow
    {
        public string GeNo { get; set; } = string.Empty;
        public DateTime GeDate { get; set; }
        public int GateNo { get; set; }
        public int PartyCode { get; set; }
        public string PartyName { get; set; } = string.Empty;
        public string? VehicleNo { get; set; }
        public string? ChlnNo { get; set; }
        public DateTime? ChlnDate { get; set; }
        public int SrNo { get; set; }
        public int PId { get; set; }
        public string? PoNo { get; set; }
        public string ItemCode { get; set; } = string.Empty;
        public string ItemName { get; set; } = string.Empty;
        public int UnitCode { get; set; }
        public string UnitName { get; set; } = string.Empty;
        public int KhCode { get; set; }
        public string KhName { get; set; } = string.Empty;
        public string MergeNo { get; set; } = string.Empty;
        public double GateQty { get; set; }
        public double PoQty { get; set; }
        public double PendQty { get; set; }
    }
}

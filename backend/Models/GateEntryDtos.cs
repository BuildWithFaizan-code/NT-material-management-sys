using System;
using System.Collections.Generic;

namespace MMSERP.Api.Models
{
    public class GateEntryLookupItemDto
    {
        public int Id { get; set; }
        public string Code { get; set; } = string.Empty;
        public string Name { get; set; } = string.Empty;
    }

    public class GateEntrySupplierDto
    {
        public int PartyCode { get; set; }
        public string PartyName { get; set; } = string.Empty;
        public string Gstin { get; set; } = string.Empty;
        public string Address { get; set; } = string.Empty;
        public string State { get; set; } = string.Empty;
        public string GroupName { get; set; } = string.Empty;
    }

    public class GateEntrySupplierPagedResultDto
    {
        public List<GateEntrySupplierDto> Suppliers { get; set; } = new();
        public int TotalCount { get; set; }
    }

    public class GateEntryItemCatalogDto
    {
        public string ItemCode { get; set; } = string.Empty;
        public string ItemName { get; set; } = string.Empty;
        public int UnitCode { get; set; }
        public string UnitName { get; set; } = string.Empty;
        public string HsnCode { get; set; } = string.Empty;
    }

    public class GateEntryLookupsDto
    {
        public List<GateEntryLookupItemDto> Stores { get; set; } = new();
        public List<GateEntryLookupItemDto> CapModes { get; set; } = new();
        public List<GateEntryLookupItemDto> Departments { get; set; } = new();
        public List<string> Modes { get; set; } = new();
        public List<string> Remarks { get; set; } = new();
    }

    public class GateEntryNextNumbersDto
    {
        public string GeNo { get; set; } = string.Empty;
        public int GateNo { get; set; }
        public bool IsDateLocked { get; set; }
        public string GemLoc { get; set; } = string.Empty;
    }

    public class GateEntryPendingPoLineDto
    {
        public string PoNo { get; set; } = string.Empty;
        public DateTime PoDate { get; set; }
        public int PartyCode { get; set; }
        public string PartyName { get; set; } = string.Empty;
        public string Gstin { get; set; } = string.Empty;
        public string Address { get; set; } = string.Empty;
        public int PId { get; set; }
        public int SrNo { get; set; }
        public string ItemCode { get; set; } = string.Empty;
        public string ItemName { get; set; } = string.Empty;
        public int UnitCode { get; set; }
        public string UnitName { get; set; } = string.Empty;
        public int KhCode { get; set; }
        public string DepartmentName { get; set; } = string.Empty;
        public string MergeNo { get; set; } = string.Empty;
        public double PoQty { get; set; }
        public double GateQty { get; set; }
        public double PendQty { get; set; }
    }

    public class GateEntryPendingPoSummaryDto
    {
        public string PoNo { get; set; } = string.Empty;
        public DateTime PoDate { get; set; }
        public int PartyCode { get; set; }
        public string PartyName { get; set; } = string.Empty;
        public string Gstin { get; set; } = string.Empty;
        public string Address { get; set; } = string.Empty;
        public int TotalItems { get; set; }
        public double TotalPoQty { get; set; }
        public double TotalGateQty { get; set; }
        public double TotalPendQty { get; set; }
        public List<GateEntryPendingPoLineDto> Lines { get; set; } = new();
    }

    public class GateEntryGridRecordDto
    {
        public string GeNo { get; set; } = string.Empty;
        public DateTime GeDate { get; set; }
        public int GateNo { get; set; }
        public string GeMode { get; set; } = "Direct";
        public int StoreCode { get; set; }
        public string StoreName { get; set; } = string.Empty;
        public int CapModeCode { get; set; }
        public string CapModeName { get; set; } = string.Empty;
        public int PartyCode { get; set; }
        public string PartyName { get; set; } = string.Empty;
        public string Gstin { get; set; } = string.Empty;
        public string Address { get; set; } = string.Empty;
        public string PersonName { get; set; } = string.Empty;
        public string ChNo { get; set; } = string.Empty;
        public string VehiNo { get; set; } = string.Empty;
        public DateTime? GeTime { get; set; }
        public bool IsBill { get; set; }
        public bool IsRec { get; set; }
        public double TotItem { get; set; }
        public double TotQty { get; set; }
        public string Remark { get; set; } = string.Empty;
        public string GemLoc { get; set; } = string.Empty;
        public string CreatedBy { get; set; } = string.Empty;
        public DateTime? CreatedDate { get; set; }
    }

    public class GateEntryPagedListDto
    {
        public List<GateEntryGridRecordDto> Records { get; set; } = new();
        public int TotalCount { get; set; }
        public int Page { get; set; }
        public int PageSize { get; set; }
        public double KpiTotalQty { get; set; }
        public double KpiTotalItems { get; set; }
        public int KpiBillCount { get; set; }
        public int KpiChallanCount { get; set; }
    }

    public class GateEntryLineDto
    {
        public int SrNo { get; set; }
        public int PId { get; set; }
        public string PoNo { get; set; } = string.Empty;
        public string ItemCode { get; set; } = string.Empty;
        public string ItemName { get; set; } = string.Empty;
        public int Uom { get; set; }
        public string Uqc { get; set; } = string.Empty;
        public int KhCode { get; set; }
        public string DepartmentName { get; set; } = string.Empty;
        public string MergeNo { get; set; } = string.Empty;
        public double PoQty { get; set; }
        public double PendQty { get; set; }
        public double Qty { get; set; }
        public double Ex3 { get; set; }
    }

    public class GateEntryDetailDto
    {
        public string GeNo { get; set; } = string.Empty;
        public DateTime GeDate { get; set; }
        public int GateNo { get; set; }
        public string GeMode { get; set; } = "Direct";
        public int StoreCode { get; set; }
        public string StoreName { get; set; } = string.Empty;
        public int CapModeCode { get; set; }
        public string CapModeName { get; set; } = string.Empty;
        public int PartyCode { get; set; }
        public string PartyName { get; set; } = string.Empty;
        public string Gstin { get; set; } = string.Empty;
        public string Address { get; set; } = string.Empty;
        public string PersonName { get; set; } = string.Empty;
        public string ChNo { get; set; } = string.Empty;
        public string VehiNo { get; set; } = string.Empty;
        public DateTime? GeTime { get; set; }
        public bool IsBill { get; set; }
        public bool IsRec { get; set; }
        public double TotItem { get; set; }
        public double TotQty { get; set; }
        public string Remark { get; set; } = string.Empty;
        public string GemLoc { get; set; } = string.Empty;
        public string CreatedBy { get; set; } = string.Empty;
        public DateTime? CreatedDate { get; set; }
        public List<GateEntryLineDto> Lines { get; set; } = new();
    }

    public class GateEntryCreateRequestDto
    {
        public string? GeNo { get; set; }
        public DateTime GeDate { get; set; }
        public int GateNo { get; set; }
        public string GeMode { get; set; } = "Direct";
        public int StoreCode { get; set; }
        public int CapModeCode { get; set; }
        public int PartyCode { get; set; }
        public string? PersonName { get; set; }
        public string? ChNo { get; set; }
        public string? VehiNo { get; set; }
        public DateTime? GeTime { get; set; }
        public bool IsBill { get; set; } = true;
        public string? Remark { get; set; }
        public List<GateEntryLineDto> Lines { get; set; } = new();
    }
}

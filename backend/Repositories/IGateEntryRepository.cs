using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using MMSERP.Api.Models;

namespace MMSERP.Api.Repositories
{
    public interface IGateEntryRepository
    {
        Task<GateEntryLookupsDto> GetLookupsAsync();
        Task<GateEntryNextNumbersDto> GetNextNumbersAsync(DateTime date);
        Task<GateEntrySupplierPagedResultDto> GetSuppliersAsync(string? search, int page, int pageSize);
        Task<GateEntrySupplierDto?> GetSupplierByIdAsync(int partyCode);
        Task<List<GateEntryItemCatalogDto>> GetItemCatalogAsync(string? search, int limit);
        Task<List<string>> GetRemarkSuggestionsAsync(string? search);
        Task<List<GateEntryPendingPoSummaryDto>> GetPendingPosAsync(int? partyCode, string? search);
        Task<GateEntryPagedListDto> GetRecordsAsync(string? search, string? mode, DateTime? fromDate, DateTime? toDate, int page, int pageSize);
        Task<GateEntryDetailDto?> GetByCodeAsync(string geNo);
        Task<GateEntryDetailDto> CreateAsync(GateEntryCreateRequestDto request, string userName);
        Task<GateEntryDetailDto> UpdateAsync(string geNo, GateEntryCreateRequestDto request, string userName);
        Task DeleteAsync(string geNo, string userName);
    }
}

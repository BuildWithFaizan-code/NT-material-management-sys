using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using MMSERP.Api.Models;

namespace MMSERP.Api.Repositories
{
    public interface IMaterialReceiptRepository
    {
        Task<List<MaterialReceiptBookDto>> GetBooksAsync();
        Task<MaterialReceiptPagedListDto> GetReceiptListAsync(
            string book,
            int page,
            int pageSize,
            string? search,
            DateTime? fromDate,
            DateTime? toDate);

        Task<MaterialReceiptDetailDto?> GetReceiptDetailAsync(string mrnNo);
        Task<MaterialReceiptLookupsDto> GetLookupsAsync(string book, DateTime? targetDate);
        Task<List<MaterialReceiptPartyLookupDto>> SearchPartiesAsync(string? query);
        Task<List<MaterialReceiptItemLookupDto>> SearchItemsAsync(string? query);
        Task<List<string>> GetMergeNumbersAsync(string itemCode);
        Task<List<string>> GetShadesAsync();
        Task<List<string>> GetRemarkSuggestionsAsync(string? query);
        Task<List<MaterialReceiptPendingPoSummaryDto>> GetPendingPosAsync(int? partyCode, string? search);
        Task<List<MaterialReceiptPendingGeSummaryDto>> GetPendingGateEntriesAsync(int? partyCode, string? search);
        Task<List<MaterialReceiptChargeDto>> GetChargesAsync(string? mrnNo);
        Task<string> SaveReceiptAsync(MaterialReceiptSaveRequestDto request, string username, string workstationLocation);
        Task<bool> DeleteReceiptAsync(string mrnNo, string username);
    }
}

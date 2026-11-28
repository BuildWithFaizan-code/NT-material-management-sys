using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using MMSERP.Api.Models;
using MMSERP.Api.Repositories;

namespace MMSERP.Api.Services
{
    public class MaterialReceiptService : IMaterialReceiptService
    {
        private readonly IMaterialReceiptRepository _repository;

        public MaterialReceiptService(IMaterialReceiptRepository repository)
        {
            _repository = repository;
        }

        public Task<List<MaterialReceiptBookDto>> GetBooksAsync() =>
            _repository.GetBooksAsync();

        public Task<MaterialReceiptPagedListDto> GetReceiptListAsync(
            string book, int page, int pageSize, string? search, DateTime? fromDate, DateTime? toDate) =>
            _repository.GetReceiptListAsync(book, page, pageSize, search, fromDate, toDate);

        public Task<MaterialReceiptDetailDto?> GetReceiptDetailAsync(string mrnNo) =>
            _repository.GetReceiptDetailAsync(mrnNo);

        public Task<MaterialReceiptLookupsDto> GetLookupsAsync(string book, DateTime? targetDate) =>
            _repository.GetLookupsAsync(book, targetDate);

        public Task<List<MaterialReceiptPartyLookupDto>> SearchPartiesAsync(string? query) =>
            _repository.SearchPartiesAsync(query);

        public Task<List<MaterialReceiptItemLookupDto>> SearchItemsAsync(string? query) =>
            _repository.SearchItemsAsync(query);

        public Task<List<string>> GetMergeNumbersAsync(string itemCode) =>
            _repository.GetMergeNumbersAsync(itemCode);

        public Task<List<string>> GetShadesAsync() =>
            _repository.GetShadesAsync();

        public Task<List<string>> GetRemarkSuggestionsAsync(string? query) =>
            _repository.GetRemarkSuggestionsAsync(query);

        public Task<List<MaterialReceiptPendingPoSummaryDto>> GetPendingPosAsync(int? partyCode, string? search) =>
            _repository.GetPendingPosAsync(partyCode, search);

        public Task<List<MaterialReceiptPendingGeSummaryDto>> GetPendingGateEntriesAsync(int? partyCode, string? search) =>
            _repository.GetPendingGateEntriesAsync(partyCode, search);

        public Task<List<MaterialReceiptChargeDto>> GetChargesAsync(string? mrnNo) =>
            _repository.GetChargesAsync(mrnNo);

        public Task<string> SaveReceiptAsync(MaterialReceiptSaveRequestDto request, string username, string workstationLocation)
        {
            if (request.PartyCode <= 0)
                throw new ArgumentException("Supplier / Party selection is compulsory.");

            if (request.Items == null || request.Items.Count == 0)
                throw new ArgumentException("At least one line item is required to save a Material Receipt.");

            return _repository.SaveReceiptAsync(request, username, workstationLocation);
        }

        public Task<bool> DeleteReceiptAsync(string mrnNo, string username)
        {
            if (string.IsNullOrWhiteSpace(mrnNo))
                throw new ArgumentException("Valid MRN No is required to delete.");

            return _repository.DeleteReceiptAsync(mrnNo, username);
        }
    }
}

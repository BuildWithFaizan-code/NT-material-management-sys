using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using MMSERP.Api.Models;
using MMSERP.Api.Repositories;

namespace MMSERP.Api.Services
{
    public class GateEntryService : IGateEntryService
    {
        private readonly IGateEntryRepository _repository;

        public GateEntryService(IGateEntryRepository repository)
        {
            _repository = repository;
        }

        public Task<GateEntryLookupsDto> GetLookupsAsync() => _repository.GetLookupsAsync();

        public Task<GateEntryNextNumbersDto> GetNextNumbersAsync(DateTime date) => _repository.GetNextNumbersAsync(date);

        public Task<GateEntrySupplierPagedResultDto> GetSuppliersAsync(string? search, int page, int pageSize)
            => _repository.GetSuppliersAsync(search, page, pageSize);

        public Task<GateEntrySupplierDto?> GetSupplierByIdAsync(int partyCode)
            => _repository.GetSupplierByIdAsync(partyCode);

        public Task<List<GateEntryItemCatalogDto>> GetItemCatalogAsync(string? search, int limit)
            => _repository.GetItemCatalogAsync(search, limit);

        public Task<List<string>> GetRemarkSuggestionsAsync(string? search)
            => _repository.GetRemarkSuggestionsAsync(search);

        public Task<List<GateEntryPendingPoSummaryDto>> GetPendingPosAsync(int? partyCode, string? search)
            => _repository.GetPendingPosAsync(partyCode, search);

        public Task<GateEntryPagedListDto> GetRecordsAsync(string? search, string? mode, DateTime? fromDate, DateTime? toDate, int page, int pageSize)
            => _repository.GetRecordsAsync(search, mode, fromDate, toDate, page, pageSize);

        public Task<GateEntryDetailDto?> GetByCodeAsync(string geNo)
            => _repository.GetByCodeAsync(geNo);

        public Task<GateEntryDetailDto> CreateAsync(GateEntryCreateRequestDto request, string userName)
        {
            ValidateRequest(request);
            return _repository.CreateAsync(request, userName);
        }

        public Task<GateEntryDetailDto> UpdateAsync(string geNo, GateEntryCreateRequestDto request, string userName)
        {
            if (string.IsNullOrWhiteSpace(geNo))
                throw new ArgumentException("Gate Ref No. is required for update.");
            ValidateRequest(request);
            return _repository.UpdateAsync(geNo.Trim(), request, userName);
        }

        public Task DeleteAsync(string geNo, string userName)
        {
            if (string.IsNullOrWhiteSpace(geNo))
                throw new ArgumentException("Gate Ref No. is required for deletion.");
            return _repository.DeleteAsync(geNo.Trim(), userName);
        }

        private static void ValidateRequest(GateEntryCreateRequestDto request)
        {
            if (request == null)
                throw new ArgumentException("Request body cannot be null.");
            if (request.PartyCode <= 0)
                throw new ArgumentException("Please select a valid Supplier.");
            if (request.Lines == null || !request.Lines.Any())
                throw new ArgumentException("Please add at least one line item before saving.");

            var isInterCompany = (request.GeMode ?? "").Equals("Inter Company", StringComparison.OrdinalIgnoreCase);

            for (int i = 0; i < request.Lines.Count; i++)
            {
                var line = request.Lines[i];
                if (string.IsNullOrWhiteSpace(line.ItemCode))
                    throw new ArgumentException($"Line #{i + 1}: Item Code is required.");

                double effectiveQty = isInterCompany ? (line.Qty > 0 ? line.Qty : line.PendQty) : line.Qty;
                if (effectiveQty <= 0)
                    throw new ArgumentException($"Line #{i + 1} ({line.ItemCode}): Quantity must be greater than 0.");
            }
        }
    }
}

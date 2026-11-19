using System;
using System.Collections.Generic;
using System.Security.Claims;
using System.Threading.Tasks;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Extensions.Logging;
using MMSERP.Api.Models;
using MMSERP.Api.Services;

namespace MMSERP.Api.Controllers
{
    [ApiController]
    [Route("api/[controller]")]
    [Authorize]
    public class GateEntryController : ControllerBase
    {
        private readonly IGateEntryService _service;
        private readonly ILogger<GateEntryController> _logger;

        public GateEntryController(IGateEntryService service, ILogger<GateEntryController> logger)
        {
            _service = service ?? throw new ArgumentNullException(nameof(service));
            _logger = logger ?? throw new ArgumentNullException(nameof(logger));
        }

        private string GetCurrentUsername()
        {
            return User.FindFirst(ClaimTypes.Name)?.Value
                ?? User.FindFirst("name")?.Value
                ?? User.FindFirst(ClaimTypes.NameIdentifier)?.Value
                ?? "ADMIN";
        }

        [HttpGet("lookups")]
        public async Task<ActionResult<ApiResponse<GateEntryLookupsDto>>> GetLookups()
        {
            try
            {
                var data = await _service.GetLookupsAsync();
                return Ok(ApiResponse<GateEntryLookupsDto>.Ok(data));
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Failed to load Gate Entry lookups.");
                return StatusCode(StatusCodes.Status500InternalServerError,
                    ApiResponse<GateEntryLookupsDto>.Fail("Failed to load Gate Entry master lookups."));
            }
        }

        [HttpGet("next-numbers")]
        public async Task<ActionResult<ApiResponse<GateEntryNextNumbersDto>>> GetNextNumbers([FromQuery] DateTime? date)
        {
            try
            {
                var targetDate = date ?? DateTime.Today;
                var data = await _service.GetNextNumbersAsync(targetDate);
                return Ok(ApiResponse<GateEntryNextNumbersDto>.Ok(data));
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Failed to compute next Gate Entry numbers.");
                return StatusCode(StatusCodes.Status500InternalServerError,
                    ApiResponse<GateEntryNextNumbersDto>.Fail("Failed to generate next Gate Entry reference numbers."));
            }
        }

        [HttpGet("suppliers")]
        public async Task<ActionResult<ApiResponse<GateEntrySupplierPagedResultDto>>> GetSuppliers(
            [FromQuery] string? search, [FromQuery] int page = 1, [FromQuery] int pageSize = 100)
        {
            try
            {
                var data = await _service.GetSuppliersAsync(search, page, pageSize);
                return Ok(ApiResponse<GateEntrySupplierPagedResultDto>.Ok(data));
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Failed to fetch Gate Entry suppliers.");
                return StatusCode(StatusCodes.Status500InternalServerError,
                    ApiResponse<GateEntrySupplierPagedResultDto>.Fail("Failed to load suppliers."));
            }
        }

        [HttpGet("suppliers/{partyCode:int}")]
        public async Task<ActionResult<ApiResponse<GateEntrySupplierDto>>> GetSupplierById(int partyCode)
        {
            try
            {
                var data = await _service.GetSupplierByIdAsync(partyCode);
                if (data == null)
                    return NotFound(ApiResponse<GateEntrySupplierDto>.Fail($"Supplier #{partyCode} not found."));
                return Ok(ApiResponse<GateEntrySupplierDto>.Ok(data));
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Failed to load supplier {PartyCode}.", partyCode);
                return StatusCode(StatusCodes.Status500InternalServerError,
                    ApiResponse<GateEntrySupplierDto>.Fail("Failed to load supplier details."));
            }
        }

        [HttpGet("items")]
        public async Task<ActionResult<ApiResponse<List<GateEntryItemCatalogDto>>>> GetItems(
            [FromQuery] string? search, [FromQuery] int limit = 150)
        {
            try
            {
                var data = await _service.GetItemCatalogAsync(search, limit);
                return Ok(ApiResponse<List<GateEntryItemCatalogDto>>.Ok(data));
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Failed to load Gate Entry item catalog.");
                return StatusCode(StatusCodes.Status500InternalServerError,
                    ApiResponse<List<GateEntryItemCatalogDto>>.Fail("Failed to load item catalog."));
            }
        }

        [HttpGet("remarks")]
        public async Task<ActionResult<ApiResponse<List<string>>>> GetRemarks([FromQuery] string? search)
        {
            try
            {
                var data = await _service.GetRemarkSuggestionsAsync(search);
                return Ok(ApiResponse<List<string>>.Ok(data));
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Failed to load Gate Entry remark suggestions.");
                return StatusCode(StatusCodes.Status500InternalServerError,
                    ApiResponse<List<string>>.Fail("Failed to load remark suggestions."));
            }
        }

        [HttpGet("pending-pos")]
        public async Task<ActionResult<ApiResponse<List<GateEntryPendingPoSummaryDto>>>> GetPendingPos(
            [FromQuery] int? partyCode, [FromQuery] string? search)
        {
            try
            {
                var data = await _service.GetPendingPosAsync(partyCode, search);
                return Ok(ApiResponse<List<GateEntryPendingPoSummaryDto>>.Ok(data));
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Failed to load Pending Purchase Orders.");
                return StatusCode(StatusCodes.Status500InternalServerError,
                    ApiResponse<List<GateEntryPendingPoSummaryDto>>.Fail("Failed to load pending Purchase Orders."));
            }
        }

        [HttpGet]
        public async Task<ActionResult<ApiResponse<GateEntryPagedListDto>>> GetRecords(
            [FromQuery] string? search,
            [FromQuery] string? mode,
            [FromQuery] DateTime? fromDate,
            [FromQuery] DateTime? toDate,
            [FromQuery] int page = 1,
            [FromQuery] int pageSize = 25)
        {
            try
            {
                var data = await _service.GetRecordsAsync(search, mode, fromDate, toDate, page, pageSize);
                return Ok(ApiResponse<GateEntryPagedListDto>.Ok(data));
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Failed to list Gate Entry records.");
                return StatusCode(StatusCodes.Status500InternalServerError,
                    ApiResponse<GateEntryPagedListDto>.Fail("Failed to load Gate Entry records."));
            }
        }

        [HttpGet("detail")]
        public async Task<ActionResult<ApiResponse<GateEntryDetailDto>>> GetByCode([FromQuery] string code)
        {
            try
            {
                if (string.IsNullOrWhiteSpace(code))
                    return BadRequest(ApiResponse<GateEntryDetailDto>.Fail("Gate Ref No. is required."));

                var data = await _service.GetByCodeAsync(code.Trim());
                if (data == null)
                    return NotFound(ApiResponse<GateEntryDetailDto>.Fail($"Gate Entry {code} not found."));

                return Ok(ApiResponse<GateEntryDetailDto>.Ok(data));
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Failed to load Gate Entry detail {Code}.", code);
                return StatusCode(StatusCodes.Status500InternalServerError,
                    ApiResponse<GateEntryDetailDto>.Fail("Failed to load Gate Entry details."));
            }
        }

        [HttpPost]
        public async Task<ActionResult<ApiResponse<GateEntryDetailDto>>> Create([FromBody] GateEntryCreateRequestDto request)
        {
            try
            {
                var user = GetCurrentUsername();
                var created = await _service.CreateAsync(request, user);
                return Ok(ApiResponse<GateEntryDetailDto>.Ok(created, $"Gate Entry {created.GeNo} saved successfully."));
            }
            catch (ArgumentException ex)
            {
                return BadRequest(ApiResponse<GateEntryDetailDto>.Fail(ex.Message));
            }
            catch (InvalidOperationException ex)
            {
                return Conflict(ApiResponse<GateEntryDetailDto>.Fail(ex.Message));
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Failed to create Gate Entry.");
                return StatusCode(StatusCodes.Status500InternalServerError,
                    ApiResponse<GateEntryDetailDto>.Fail($"Failed to save Gate Entry: {ex.Message}"));
            }
        }

        [HttpPut]
        public async Task<ActionResult<ApiResponse<GateEntryDetailDto>>> Update(
            [FromQuery] string code, [FromBody] GateEntryCreateRequestDto request)
        {
            try
            {
                var user = GetCurrentUsername();
                var updated = await _service.UpdateAsync(code, request, user);
                return Ok(ApiResponse<GateEntryDetailDto>.Ok(updated, $"Gate Entry {updated.GeNo} updated successfully."));
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(ApiResponse<GateEntryDetailDto>.Fail(ex.Message));
            }
            catch (ArgumentException ex)
            {
                return BadRequest(ApiResponse<GateEntryDetailDto>.Fail(ex.Message));
            }
            catch (InvalidOperationException ex)
            {
                return Conflict(ApiResponse<GateEntryDetailDto>.Fail(ex.Message));
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Failed to update Gate Entry {Code}.", code);
                return StatusCode(StatusCodes.Status500InternalServerError,
                    ApiResponse<GateEntryDetailDto>.Fail($"Failed to update Gate Entry: {ex.Message}"));
            }
        }

        [HttpDelete]
        public async Task<ActionResult<ApiResponse<string>>> Delete([FromQuery] string code)
        {
            try
            {
                var user = GetCurrentUsername();
                await _service.DeleteAsync(code, user);
                return Ok(ApiResponse<string>.Ok(code, $"Gate Entry {code} deleted successfully."));
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(ApiResponse<string>.Fail(ex.Message));
            }
            catch (ArgumentException ex)
            {
                return BadRequest(ApiResponse<string>.Fail(ex.Message));
            }
            catch (InvalidOperationException ex)
            {
                return Conflict(ApiResponse<string>.Fail(ex.Message));
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Failed to delete Gate Entry {Code}.", code);
                return StatusCode(StatusCodes.Status500InternalServerError,
                    ApiResponse<string>.Fail($"Failed to delete Gate Entry: {ex.Message}"));
            }
        }
    }
}

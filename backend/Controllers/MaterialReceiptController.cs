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
    public class MaterialReceiptController : ControllerBase
    {
        private readonly IMaterialReceiptService _service;
        private readonly ILogger<MaterialReceiptController> _logger;

        public MaterialReceiptController(IMaterialReceiptService service, ILogger<MaterialReceiptController> logger)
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

        private string GetWorkstationLocation()
        {
            return User.FindFirst("location")?.Value ?? "LWHL26_SQL";
        }

        [HttpGet("books")]
        public async Task<ActionResult<ApiResponse<List<MaterialReceiptBookDto>>>> GetBooks()
        {
            try
            {
                var books = await _service.GetBooksAsync();
                return Ok(ApiResponse<List<MaterialReceiptBookDto>>.Ok(books));
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Failed to load Material Receipt books.");
                return StatusCode(StatusCodes.Status500InternalServerError,
                    ApiResponse<List<MaterialReceiptBookDto>>.Fail("Failed to load Material Receipt books."));
            }
        }

        [HttpGet("list")]
        public async Task<ActionResult<ApiResponse<MaterialReceiptPagedListDto>>> GetList(
            [FromQuery] string? book = "Row Material",
            [FromQuery] int page = 1,
            [FromQuery] int pageSize = 50,
            [FromQuery] string? search = null,
            [FromQuery] DateTime? fromDate = null,
            [FromQuery] DateTime? toDate = null)
        {
            try
            {
                var safePage = page < 1 ? 1 : page;
                var safePageSize = pageSize < 1 ? 50 : Math.Min(pageSize, 500);

                var result = await _service.GetReceiptListAsync(
                    book ?? "Row Material", safePage, safePageSize, search, fromDate, toDate);

                return Ok(ApiResponse<MaterialReceiptPagedListDto>.Ok(result));
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Failed to fetch Material Receipt list.");
                return StatusCode(StatusCodes.Status500InternalServerError,
                    ApiResponse<MaterialReceiptPagedListDto>.Fail("Failed to fetch Material Receipt records."));
            }
        }

        [HttpGet("detail")]
        public async Task<ActionResult<ApiResponse<MaterialReceiptDetailDto>>> GetDetail([FromQuery] string mrnNo)
        {
            try
            {
                if (string.IsNullOrWhiteSpace(mrnNo))
                    return BadRequest(ApiResponse<MaterialReceiptDetailDto>.Fail("MRN No is required."));

                var detail = await _service.GetReceiptDetailAsync(mrnNo.Trim());
                if (detail == null)
                    return NotFound(ApiResponse<MaterialReceiptDetailDto>.Fail($"Material Receipt '{mrnNo}' not found."));

                return Ok(ApiResponse<MaterialReceiptDetailDto>.Ok(detail));
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Failed to fetch Material Receipt detail for {MrnNo}.", mrnNo);
                return StatusCode(StatusCodes.Status500InternalServerError,
                    ApiResponse<MaterialReceiptDetailDto>.Fail("Failed to fetch Material Receipt detail."));
            }
        }

        [HttpGet("lookups")]
        public async Task<ActionResult<ApiResponse<MaterialReceiptLookupsDto>>> GetLookups(
            [FromQuery] string? book = "Row Material",
            [FromQuery] DateTime? targetDate = null)
        {
            try
            {
                var lookups = await _service.GetLookupsAsync(book ?? "Row Material", targetDate);
                return Ok(ApiResponse<MaterialReceiptLookupsDto>.Ok(lookups));
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Failed to fetch Material Receipt lookups.");
                return StatusCode(StatusCodes.Status500InternalServerError,
                    ApiResponse<MaterialReceiptLookupsDto>.Fail("Failed to fetch Material Receipt master lookups."));
            }
        }

        [HttpGet("parties")]
        public async Task<ActionResult<ApiResponse<List<MaterialReceiptPartyLookupDto>>>> SearchParties([FromQuery] string? query = null)
        {
            try
            {
                var parties = await _service.SearchPartiesAsync(query);
                return Ok(ApiResponse<List<MaterialReceiptPartyLookupDto>>.Ok(parties));
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Failed to search parties.");
                return StatusCode(StatusCodes.Status500InternalServerError,
                    ApiResponse<List<MaterialReceiptPartyLookupDto>>.Fail("Failed to search parties."));
            }
        }

        [HttpGet("items")]
        public async Task<ActionResult<ApiResponse<List<MaterialReceiptItemLookupDto>>>> SearchItems([FromQuery] string? query = null)
        {
            try
            {
                var items = await _service.SearchItemsAsync(query);
                return Ok(ApiResponse<List<MaterialReceiptItemLookupDto>>.Ok(items));
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Failed to search items.");
                return StatusCode(StatusCodes.Status500InternalServerError,
                    ApiResponse<List<MaterialReceiptItemLookupDto>>.Fail("Failed to search items."));
            }
        }

        [HttpGet("merge-numbers")]
        public async Task<ActionResult<ApiResponse<List<string>>>> GetMergeNumbers([FromQuery] string itemCode)
        {
            try
            {
                if (string.IsNullOrWhiteSpace(itemCode))
                    return Ok(ApiResponse<List<string>>.Ok(new List<string>()));

                var lots = await _service.GetMergeNumbersAsync(itemCode);
                return Ok(ApiResponse<List<string>>.Ok(lots));
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Failed to fetch merge numbers for {ItemCode}.", itemCode);
                return StatusCode(StatusCodes.Status500InternalServerError,
                    ApiResponse<List<string>>.Fail("Failed to fetch merge numbers."));
            }
        }

        [HttpGet("shades")]
        public async Task<ActionResult<ApiResponse<List<string>>>> GetShades()
        {
            try
            {
                var shades = await _service.GetShadesAsync();
                return Ok(ApiResponse<List<string>>.Ok(shades));
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Failed to fetch shades.");
                return StatusCode(StatusCodes.Status500InternalServerError,
                    ApiResponse<List<string>>.Fail("Failed to fetch shades."));
            }
        }

        [HttpGet("remarks")]
        public async Task<ActionResult<ApiResponse<List<string>>>> GetRemarks([FromQuery] string? query = null)
        {
            try
            {
                var remarks = await _service.GetRemarkSuggestionsAsync(query);
                return Ok(ApiResponse<List<string>>.Ok(remarks));
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Failed to fetch remark suggestions.");
                return StatusCode(StatusCodes.Status500InternalServerError,
                    ApiResponse<List<string>>.Fail("Failed to fetch remark suggestions."));
            }
        }

        [HttpGet("pending-pos")]
        public async Task<ActionResult<ApiResponse<List<MaterialReceiptPendingPoSummaryDto>>>> GetPendingPos(
            [FromQuery] int? partyCode = null,
            [FromQuery] string? search = null)
        {
            try
            {
                var pos = await _service.GetPendingPosAsync(partyCode, search);
                return Ok(ApiResponse<List<MaterialReceiptPendingPoSummaryDto>>.Ok(pos));
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Failed to fetch pending POs.");
                return StatusCode(StatusCodes.Status500InternalServerError,
                    ApiResponse<List<MaterialReceiptPendingPoSummaryDto>>.Fail("Failed to fetch pending Purchase Orders."));
            }
        }

        [HttpGet("pending-ges")]
        public async Task<ActionResult<ApiResponse<List<MaterialReceiptPendingGeSummaryDto>>>> GetPendingGateEntries(
            [FromQuery] int? partyCode = null,
            [FromQuery] string? search = null)
        {
            try
            {
                var ges = await _service.GetPendingGateEntriesAsync(partyCode, search);
                return Ok(ApiResponse<List<MaterialReceiptPendingGeSummaryDto>>.Ok(ges));
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Failed to fetch pending Gate Entries.");
                return StatusCode(StatusCodes.Status500InternalServerError,
                    ApiResponse<List<MaterialReceiptPendingGeSummaryDto>>.Fail("Failed to fetch pending Gate Entries."));
            }
        }

        [HttpGet("charges")]
        public async Task<ActionResult<ApiResponse<List<MaterialReceiptChargeDto>>>> GetCharges([FromQuery] string? mrnNo = null)
        {
            try
            {
                var charges = await _service.GetChargesAsync(mrnNo);
                return Ok(ApiResponse<List<MaterialReceiptChargeDto>>.Ok(charges));
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Failed to fetch charges.");
                return StatusCode(StatusCodes.Status500InternalServerError,
                    ApiResponse<List<MaterialReceiptChargeDto>>.Fail("Failed to fetch charges."));
            }
        }

        [HttpPost("save")]
        public async Task<ActionResult<ApiResponse<string>>> Save([FromBody] MaterialReceiptSaveRequestDto request)
        {
            try
            {
                if (request == null)
                    return BadRequest(ApiResponse<string>.Fail("Request body cannot be null."));

                var username = GetCurrentUsername();
                var loc = GetWorkstationLocation();

                var savedMrnNo = await _service.SaveReceiptAsync(request, username, loc);
                return Ok(ApiResponse<string>.Ok(savedMrnNo, $"Material Receipt {savedMrnNo} saved successfully."));
            }
            catch (ArgumentException aex)
            {
                return BadRequest(ApiResponse<string>.Fail(aex.Message));
            }
            catch (InvalidOperationException ioex)
            {
                return BadRequest(ApiResponse<string>.Fail(ioex.Message));
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Failed to save Material Receipt.");
                return StatusCode(StatusCodes.Status500InternalServerError,
                    ApiResponse<string>.Fail($"Failed to save Material Receipt: {ex.Message}"));
            }
        }

        [HttpDelete]
        public async Task<ActionResult<ApiResponse<bool>>> Delete([FromQuery] string mrnNo)
        {
            try
            {
                if (string.IsNullOrWhiteSpace(mrnNo))
                    return BadRequest(ApiResponse<bool>.Fail("MRN No is required."));

                var username = GetCurrentUsername();
                var success = await _service.DeleteReceiptAsync(mrnNo.Trim(), username);
                if (!success)
                    return NotFound(ApiResponse<bool>.Fail($"Material Receipt '{mrnNo}' not found or could not be deleted."));

                return Ok(ApiResponse<bool>.Ok(true, $"Material Receipt '{mrnNo}' deleted successfully."));
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Failed to delete Material Receipt {MrnNo}.", mrnNo);
                return StatusCode(StatusCodes.Status500InternalServerError,
                    ApiResponse<bool>.Fail($"Failed to delete Material Receipt: {ex.Message}"));
            }
        }
    }
}

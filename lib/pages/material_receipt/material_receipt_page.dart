import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../design/app_colors.dart';
import 'material_receipt_models.dart';
import 'material_receipt_service.dart';
import 'widgets/material_receipt_export_modal_dialog.dart';
import 'widgets/material_receipt_wizard_dialog.dart';

String _fmtDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

class MaterialReceiptPage extends StatefulWidget {
  final String bookName;
  final VoidCallback onBackToBooks;

  const MaterialReceiptPage({
    super.key,
    this.bookName = 'Row Material',
    required this.onBackToBooks,
  });

  @override
  State<MaterialReceiptPage> createState() => _MaterialReceiptPageState();
}

class _MaterialReceiptPageState extends State<MaterialReceiptPage> {
  final MaterialReceiptService _service = MaterialReceiptService();
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _horizontalScrollCtrl = ScrollController();
  final ScrollController _verticalScrollCtrl = ScrollController();

  DateTime? _fromDate;
  DateTime? _toDate;
  String _selectedModeFilter = 'All';

  // Project Master 4-Second Glow Strategy
  String? _recentlySavedCode;
  String? _recentlyUpdatedCode;
  Timer? _glowTimer;

  // Selection & In-Page Notification Banner
  String? _selectedRowCode;
  String? _notificationMessage;
  bool _notificationIsError = false;
  Timer? _notificationTimer;

  // Horizontal scroll navigation controls
  bool _canScrollLeft = false;
  bool _canScrollRight = true;

  // Data state
  bool _isLoading = true;
  String? _errorMessage;
  MaterialReceiptLookups? _lookups;
  List<MaterialReceiptSummaryRecord> _records = [];
  int _totalCount = 0;
  int _currentPage = 1;
  final int _pageSize = 25;

  // KPI Aggregates
  double _kpiTotalChln = 0;
  double _kpiTotalAcc = 0;
  double _kpiTotalGross = 0;
  double _kpiTotalNet = 0;

  Timer? _debounce;

  static const List<String> _modeFilters = [
    'All',
    'DIRECT',
    'AGAINST PO',
    'GATE ENTRY',
  ];

  @override
  void initState() {
    super.initState();
    _horizontalScrollCtrl.addListener(_updateScrollButtons);
    _initLoad();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _glowTimer?.cancel();
    _notificationTimer?.cancel();
    _searchCtrl.dispose();
    _horizontalScrollCtrl.removeListener(_updateScrollButtons);
    _horizontalScrollCtrl.dispose();
    _verticalScrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _initLoad() async {
    await Future.wait([
      _loadLookups(),
      _loadRecords(page: 1),
    ]);
  }

  Future<void> _loadLookups() async {
    try {
      final l = await _service.fetchLookups(book: widget.bookName);
      if (mounted) setState(() => _lookups = l);
    } catch (_) {}
  }

  Future<void> _loadRecords({int page = 1}) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _currentPage = page;
    });

    try {
      final res = await _service.fetchReceipts(
        book: widget.bookName,
        page: page,
        pageSize: _pageSize,
        search: _searchCtrl.text.trim().isEmpty ? null : _searchCtrl.text.trim(),
        fromDate: _fromDate,
        toDate: _toDate,
      );

      if (mounted) {
        setState(() {
          _records = _selectedModeFilter == 'All'
              ? res.records
              : res.records.where((r) => r.mode.toUpperCase() == _selectedModeFilter.toUpperCase()).toList();
          _totalCount = res.totalCount;
          _kpiTotalChln = res.kpiTotalChln;
          _kpiTotalAcc = res.kpiTotalAcc;
          _kpiTotalGross = res.kpiTotalGross;
          _kpiTotalNet = res.kpiTotalNet;
          _isLoading = false;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) => _updateScrollButtons());
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  void _onSearchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 280), () {
      if (mounted) _loadRecords(page: 1);
    });
  }

  void _showNotification(String msg, {bool isError = false}) {
    setState(() {
      _notificationMessage = msg;
      _notificationIsError = isError;
    });
    _notificationTimer?.cancel();
    _notificationTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _notificationMessage = null);
    });
  }

  void _triggerRowGlow(String code, {bool isEdit = false}) {
    setState(() {
      if (isEdit) {
        _recentlyUpdatedCode = code;
        _recentlySavedCode = null;
      } else {
        _recentlySavedCode = code;
        _recentlyUpdatedCode = null;
      }
    });
    _glowTimer?.cancel();
    _glowTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) {
        setState(() {
          _recentlySavedCode = null;
          _recentlyUpdatedCode = null;
        });
      }
    });
  }

  void _updateScrollButtons() {
    if (!_horizontalScrollCtrl.hasClients) return;
    final maxScroll = _horizontalScrollCtrl.position.maxScrollExtent;
    final offset = _horizontalScrollCtrl.offset;
    final canLeft = offset > 10;
    final canRight = offset < maxScroll - 10;
    if (canLeft != _canScrollLeft || canRight != _canScrollRight) {
      setState(() {
        _canScrollLeft = canLeft;
        _canScrollRight = canRight;
      });
    }
  }

  void _scrollLeft() {
    if (!_horizontalScrollCtrl.hasClients) return;
    final target = (_horizontalScrollCtrl.offset - 350.0).clamp(0.0, _horizontalScrollCtrl.position.maxScrollExtent);
    _horizontalScrollCtrl.animateTo(target, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);
  }

  void _scrollRight() {
    if (!_horizontalScrollCtrl.hasClients) return;
    final target = (_horizontalScrollCtrl.offset + 350.0).clamp(0.0, _horizontalScrollCtrl.position.maxScrollExtent);
    _horizontalScrollCtrl.animateTo(target, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);
  }

  Future<void> _openNewEntryWizard() async {
    if (_lookups == null) await _loadLookups();
    if (!mounted || _lookups == null) {
      _showNotification('Unable to load master lookups. Please retry.', isError: true);
      return;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => MaterialReceiptWizardDialog(
        service: _service,
        lookups: _lookups!,
        bookName: widget.bookName,
        onSaved: () {
          _loadLookups();
          _loadRecords(page: 1).then((_) {
            if (_records.isNotEmpty) _triggerRowGlow(_records.first.mrnNo, isEdit: false);
          });
          _showNotification('Material Receipt saved successfully.');
        },
      ),
    );
  }

  Future<void> _openEditEntryWizard(String mrnNo) async {
    try {
      if (_lookups == null) await _loadLookups();
      final detail = await _service.fetchReceiptDetail(mrnNo);
      if (!mounted || _lookups == null) return;

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => MaterialReceiptWizardDialog(
          service: _service,
          lookups: _lookups!,
          bookName: widget.bookName,
          editDetail: detail,
          onSaved: () {
            _loadRecords(page: _currentPage).then((_) => _triggerRowGlow(mrnNo, isEdit: true));
            _showNotification('Material Receipt $mrnNo updated successfully.');
          },
        ),
      );
    } catch (e) {
      if (mounted) _showNotification(e.toString().replaceFirst('Exception: ', ''), isError: true);
    }
  }

  Future<void> _openViewDetailModal(String mrnNo) async {
    try {
      final detail = await _service.fetchReceiptDetail(mrnNo);
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (_) => _MaterialReceiptViewModal(detail: detail),
      );
    } catch (e) {
      if (mounted) _showNotification(e.toString().replaceFirst('Exception: ', ''), isError: true);
    }
  }

  Future<void> _handleDelete(String mrnNo) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _MaterialReceiptDeleteConfirmDialog(code: mrnNo),
    );

    if (confirmed == true) {
      try {
        await _service.deleteReceipt(mrnNo);
        if (mounted) {
          _showNotification('Material Receipt $mrnNo deleted successfully.');
          _loadRecords(page: _currentPage);
        }
      } catch (e) {
        if (mounted) _showNotification(e.toString().replaceFirst('Exception: ', ''), isError: true);
      }
    }
  }

  void _openExportModal() {
    showDialog(
      context: context,
      builder: (_) => MaterialReceiptExportModalDialog(
        title: 'Export Material Receipt Records',
        reportHeading: 'NT-MMS ERP — MATERIAL RECEIPT NOTE (${widget.bookName.toUpperCase()})',
        filePrefix: 'Material_Receipt_${widget.bookName.replaceAll(' ', '_')}',
        headers: const [
          'GRN No.',
          'Date',
          'Mode',
          'Store',
          'Department',
          'Supplier',
          'GSTIN',
          'PO No.',
          'Gate No.',
          'Chln No.',
          'Bill No.',
          'Chln Qty',
          'Acc Qty',
          'Gross Amt',
          'Net Amt',
          'Vehicle',
          'Remark',
        ],
        rows: _records
            .map(
              (r) => MaterialReceiptExportRow(
                id: r.mrnNo,
                primaryCode: r.mrnNo,
                title: r.partyName.isEmpty ? 'Supplier #${r.partyCode}' : r.partyName,
                subtitle: '${r.formattedDate} • ${r.mode} • ${r.strName} • ${r.deptName}',
                badgeText: 'Net: ₹ ${r.netAmt.toStringAsFixed(2)}',
                cells: [
                  r.mrnNo,
                  r.formattedDate,
                  r.mode,
                  r.strName,
                  r.deptName,
                  r.partyName,
                  r.gstin,
                  r.poNo,
                  '${r.gateNo}',
                  r.chlnNo,
                  r.billNo,
                  r.totChln.toStringAsFixed(2),
                  r.totAcc.toStringAsFixed(2),
                  r.grossAmt.toStringAsFixed(2),
                  r.netAmt.toStringAsFixed(2),
                  r.vehicleNo,
                  r.remark,
                ],
              ),
            )
            .toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.transparent,
      padding: const EdgeInsets.fromLTRB(22, 16, 22, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Top Corporate Action Bar
          _buildTopActionBar(),
          const SizedBox(height: 16),

          // 2. KPI Summary Cards
          _buildKpiRow(),
          const SizedBox(height: 16),

          // 3. In-Page Feedback Banner
          if (_notificationMessage != null) ...[
            _buildNotificationBanner(),
            const SizedBox(height: 12),
          ],

          // 4. Filter & Search Toolbar
          _buildFilterToolbar(),
          const SizedBox(height: 14),

          // 5. Main Corporate Table Card
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.96),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Column(
                  children: [
                    Expanded(
                      child: _isLoading
                          ? const Center(child: CircularProgressIndicator(color: AppColors.secondaryColor))
                          : _errorMessage != null
                              ? Center(
                                  child: Text(_errorMessage!, style: const TextStyle(color: AppColors.error, fontSize: 13)),
                                )
                              : _records.isEmpty
                                  ? const Center(
                                      child: Text(
                                        'No material receipts found for this filter.',
                                        style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13.5),
                                      ),
                                    )
                                  : Stack(
                                      children: [
                                        LayoutBuilder(
                                          builder: (context, constraints) {
                                            final double tableWidth = math.max(constraints.maxWidth, 1850.0);

                                            return Scrollbar(
                                              controller: _horizontalScrollCtrl,
                                              thumbVisibility: true,
                                              child: SingleChildScrollView(
                                                controller: _horizontalScrollCtrl,
                                                scrollDirection: Axis.horizontal,
                                                child: SizedBox(
                                                  width: tableWidth,
                                                  child: Column(
                                                    children: [
                                                      _buildTableHeader(),
                                                      Expanded(
                                                        child: Scrollbar(
                                                          controller: _verticalScrollCtrl,
                                                          thumbVisibility: true,
                                                          child: ListView.separated(
                                                            controller: _verticalScrollCtrl,
                                                            physics: const AlwaysScrollableScrollPhysics(),
                                                            cacheExtent: 400,
                                                            padding: const EdgeInsets.symmetric(vertical: 4),
                                                            itemCount: _records.length,
                                                            separatorBuilder: (ctx, idx) => const SizedBox(height: 2),
                                                            itemBuilder: (_, idx) {
                                                              final r = _records[idx];
                                                              final isGlowing = r.mrnNo == _recentlySavedCode ||
                                                                  r.mrnNo == _recentlyUpdatedCode;
                                                              final isSelected = r.mrnNo == _selectedRowCode;

                                                              return _AnimatedReceiptRow(
                                                                key: ValueKey<String>(r.mrnNo),
                                                                r: r,
                                                                idx: ((_currentPage - 1) * _pageSize) + idx,
                                                                isGlowing: isGlowing,
                                                                isSelected: isSelected,
                                                                onTap: () => setState(() => _selectedRowCode = r.mrnNo),
                                                                onView: () => _openViewDetailModal(r.mrnNo),
                                                                onEdit: () => _openEditEntryWizard(r.mrnNo),
                                                                onDelete: () => _handleDelete(r.mrnNo),
                                                              );
                                                            },
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            );
                                          },
                                        ),

                                        if (_canScrollLeft)
                                          Positioned(
                                            left: 12,
                                            top: 60,
                                            bottom: 40,
                                            child: Center(
                                              child: _buildFloatingScrollButton(Icons.arrow_back_ios_new_rounded, _scrollLeft),
                                            ),
                                          ),
                                        if (_canScrollRight)
                                          Positioned(
                                            right: 12,
                                            top: 60,
                                            bottom: 40,
                                            child: Center(
                                              child: _buildFloatingScrollButton(Icons.arrow_forward_ios_rounded, _scrollRight),
                                            ),
                                          ),
                                      ],
                                    ),
                    ),
                    _buildPaginationBar(),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopActionBar() {
    return Row(
      children: [
        // Back to Books selection button
        IconButton(
          onPressed: widget.onBackToBooks,
          icon: const Icon(Icons.arrow_back_rounded, color: AppColors.primaryColor, size: 22),
          tooltip: 'Back to Books Selection',
          style: IconButton.styleFrom(
            backgroundColor: AppColors.primaryColor.withValues(alpha: 0.08),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
        const SizedBox(width: 12),

        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: AppColors.secondaryColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.inventory_2_rounded, color: AppColors.secondaryColor, size: 24),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Material Receipt Note (${widget.bookName})',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                  letterSpacing: -0.3,
                ),
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              const Text(
                'Transaction → Material Inward → Material Receipt Note • Active Book: ROWM',
                style: TextStyle(fontSize: 12, color: AppColors.slateMuted),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: 14),

        // Export Button
        MaterialReceiptAnimatedExportButton(onPressed: _openExportModal),
        const SizedBox(width: 14),

        // "+ New Entry" Button
        ElevatedButton.icon(
          onPressed: _openNewEntryWizard,
          icon: const Icon(Icons.add_rounded, size: 18, color: Colors.white),
          label: const Text(
            'New Entry',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryColor,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            elevation: 2,
          ),
        ),
      ],
    );
  }

  Widget _buildKpiRow() {
    return Row(
      children: [
        _buildKpiCard('Total Receipts Logged', '$_totalCount Receipts', Icons.inventory_2_outlined, const Color(0xFF0C3B2E)),
        const SizedBox(width: 14),
        _buildKpiCard('Total Challan Quantity', '${_kpiTotalChln.toStringAsFixed(2)} Units', Icons.local_shipping_outlined, const Color(0xFF2563EB)),
        const SizedBox(width: 14),
        _buildKpiCard('Total Accepted Quantity', '${_kpiTotalAcc.toStringAsFixed(2)} Units', Icons.task_alt_rounded, const Color(0xFF059669)),
        const SizedBox(width: 14),
        _buildKpiCard('Total Gross Value', '₹ ${_kpiTotalGross.toStringAsFixed(2)}', Icons.account_balance_wallet_outlined, const Color(0xFF7C3AED)),
        const SizedBox(width: 14),
        _buildKpiCard('Total Net Value', '₹ ${_kpiTotalNet.toStringAsFixed(2)}', Icons.payments_outlined, const Color(0xFFD97706)),
      ],
    );
  }

  Widget _buildKpiCard(String title, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 11, color: AppColors.slateMuted, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: color),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterToolbar() {
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: SizedBox(
            height: 40,
            child: TextField(
              controller: _searchCtrl,
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search, size: 18, color: Color(0xFF64748B)),
                hintText: 'Search by GRN No., Party, PO No., Gate No., Chln No., Bill No., Vehicle, Remark...',
                hintStyle: const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.secondaryColor, width: 1.5),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 14),

        // Mode Filter Dropdown
        Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _selectedModeFilter,
              items: _modeFilters
                  .map(
                    (m) => DropdownMenuItem(
                      value: m,
                      child: Text(
                        m == 'All' ? 'All Receipt Modes' : m,
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (val) {
                if (val != null) {
                  setState(() => _selectedModeFilter = val);
                  _loadRecords(page: 1);
                }
              },
            ),
          ),
        ),
        const SizedBox(width: 14),

        // Date Range Filter
        OutlinedButton.icon(
          onPressed: () async {
            final picked = await showDateRangePicker(
              context: context,
              firstDate: DateTime(2020),
              lastDate: DateTime(2035),
              initialDateRange: _fromDate != null && _toDate != null
                  ? DateTimeRange(start: _fromDate!, end: _toDate!)
                  : null,
            );
            if (picked != null) {
              setState(() {
                _fromDate = picked.start;
                _toDate = picked.end;
              });
              _loadRecords(page: 1);
            }
          },
          icon: const Icon(Icons.date_range_outlined, size: 16, color: Color(0xFF475569)),
          label: Text(
            _fromDate != null && _toDate != null
                ? '${_fmtDate(_fromDate!)} - ${_fmtDate(_toDate!)}'
                : 'Filter by Date',
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
          ),
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white,
            side: const BorderSide(color: Color(0xFFE2E8F0)),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),

        if (_fromDate != null || _toDate != null) ...[
          const SizedBox(width: 6),
          IconButton(
            icon: const Icon(Icons.close, size: 16, color: Color(0xFF64748B)),
            tooltip: 'Clear Date Filter',
            onPressed: () {
              setState(() {
                _fromDate = null;
                _toDate = null;
              });
              _loadRecords(page: 1);
            },
          ),
        ],

        const Spacer(),

        IconButton(
          icon: const Icon(Icons.refresh_rounded, color: AppColors.secondaryColor, size: 20),
          tooltip: 'Refresh Records',
          onPressed: () => _loadRecords(page: _currentPage),
        ),
      ],
    );
  }

  Widget _buildNotificationBanner() {
    final isError = _notificationIsError;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: isError ? const Color(0xFFFEF2F2) : const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isError ? const Color(0xFFFCA5A5) : const Color(0xFF86EFAC)),
      ),
      child: Row(
        children: [
          Icon(
            isError ? Icons.error_outline_rounded : Icons.check_circle_rounded,
            size: 18,
            color: isError ? const Color(0xFFDC2626) : const Color(0xFF16A34A),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _notificationMessage!,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: isError ? const Color(0xFF991B1B) : const Color(0xFF166534),
              ),
            ),
          ),
          IconButton(
            icon: Icon(Icons.close_rounded, size: 16, color: isError ? const Color(0xFF991B1B) : const Color(0xFF166534)),
            onPressed: () => setState(() => _notificationMessage = null),
            constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
            padding: EdgeInsets.zero,
          ),
        ],
      ),
    );
  }

  Widget _buildTableHeader() {
    return Container(
      height: 38,
      decoration: const BoxDecoration(
        color: Color(0xFFF1F5F9),
        border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0), width: 1.2)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: const Row(
        children: [
          SizedBox(
            width: 44,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.tag_rounded, size: 12, color: Color(0xFF6366F1)),
                SizedBox(width: 2),
                Text('#', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569))),
              ],
            ),
          ),
          SizedBox(width: 10),
          SizedBox(width: 125, child: Text('GRN No.', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569)))),
          SizedBox(width: 10),
          SizedBox(width: 80, child: Text('Date', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569)))),
          SizedBox(width: 10),
          SizedBox(width: 90, child: Text('Mode', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569)))),
          SizedBox(width: 10),
          SizedBox(width: 100, child: Text('Store', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569)))),
          SizedBox(width: 10),
          Expanded(flex: 3, child: Text('Supplier / Party', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569)))),
          SizedBox(width: 10),
          SizedBox(width: 105, child: Text('GSTIN', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569)))),
          SizedBox(width: 10),
          SizedBox(width: 100, child: Text('PO No.', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569)))),
          SizedBox(width: 10),
          SizedBox(width: 65, child: Text('Gate No.', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569)))),
          SizedBox(width: 10),
          SizedBox(width: 85, child: Text('Chln No.', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569)))),
          SizedBox(width: 10),
          SizedBox(width: 85, child: Text('Bill No.', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569)))),
          SizedBox(width: 10),
          SizedBox(width: 75, child: Center(child: Text('Chln Qty', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569))))),
          SizedBox(width: 10),
          SizedBox(width: 75, child: Center(child: Text('Acc Qty', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569))))),
          SizedBox(width: 10),
          SizedBox(width: 95, child: Center(child: Text('Gross Amt (₹)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569))))),
          SizedBox(width: 10),
          SizedBox(width: 100, child: Center(child: Text('Net Amt (₹)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569))))),
          SizedBox(width: 10),
          SizedBox(width: 100, child: Text('Vehicle No.', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569)))),
          SizedBox(width: 10),
          SizedBox(width: 85, child: Center(child: Text('Actions', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569))))),
        ],
      ),
    );
  }

  Widget _buildFloatingScrollButton(IconData icon, VoidCallback onTap) {
    return Material(
      color: Colors.white,
      elevation: 6,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFCBD5E1)),
          ),
          child: Icon(icon, size: 16, color: AppColors.primaryColor),
        ),
      ),
    );
  }

  Widget _buildPaginationBar() {
    final totalPages = (_totalCount / _pageSize).ceil();
    final canPrev = _currentPage > 1;
    final canNext = _currentPage < totalPages;

    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: Color(0xFFF8FAFC),
        border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: Row(
        children: [
          Text(
            'Showing ${((_currentPage - 1) * _pageSize) + 1} to ${math.min(_currentPage * _pageSize, _totalCount)} of $_totalCount records',
            style: const TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
          ),
          const Spacer(),
          IconButton(
            icon: const Icon(Icons.chevron_left_rounded, size: 20),
            onPressed: canPrev ? () => _loadRecords(page: _currentPage - 1) : null,
            splashRadius: 18,
          ),
          Text(
            'Page $_currentPage of ${math.max(1, totalPages)}',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right_rounded, size: 20),
            onPressed: canNext ? () => _loadRecords(page: _currentPage + 1) : null,
            splashRadius: 18,
          ),
        ],
      ),
    );
  }
}

class _AnimatedReceiptRow extends StatelessWidget {
  final MaterialReceiptSummaryRecord r;
  final int idx;
  final bool isGlowing;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onView;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _AnimatedReceiptRow({
    super.key,
    required this.r,
    required this.idx,
    required this.isGlowing,
    required this.isSelected,
    required this.onTap,
    required this.onView,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    Color rowBg = idx % 2 == 0 ? Colors.white : const Color(0xFFFAFAFC);
    if (isSelected) {
      rowBg = const Color(0xFFEEF2FF);
    } else if (isGlowing) {
      rowBg = const Color(0xFFECFDF5);
    }

    return InkWell(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        height: 38,
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: rowBg,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isGlowing
                ? const Color(0xFF34D399)
                : (isSelected ? const Color(0xFF818CF8) : const Color(0xFFE2E8F0)),
            width: isGlowing || isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 44,
              child: Center(
                child: Text('${idx + 1}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF64748B))),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 125,
              child: Text(
                r.mrnNo,
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: AppColors.secondaryColor),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 80,
              child: Text(r.formattedDate, style: const TextStyle(fontSize: 11, color: Color(0xFF334155))),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 90,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.primaryColor.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  r.mode,
                  style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: AppColors.primaryColor),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 100,
              child: Text(r.strName, style: const TextStyle(fontSize: 11, color: Color(0xFF475569)), overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 3,
              child: Text(
                r.partyName.isEmpty ? 'Party #${r.partyCode}' : r.partyName,
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 105,
              child: Text(r.gstin.isEmpty ? '-' : r.gstin, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)), overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 100,
              child: Text(r.poNo.isEmpty ? '-' : r.poNo, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primaryColor), overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 65,
              child: Text(r.gateNo > 0 ? '${r.gateNo}' : '-', style: const TextStyle(fontSize: 11, color: Color(0xFF475569))),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 85,
              child: Text(r.chlnNo.isEmpty ? '-' : r.chlnNo, style: const TextStyle(fontSize: 11, color: Color(0xFF334155)), overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 85,
              child: Text(r.billNo.isEmpty ? '-' : r.billNo, style: const TextStyle(fontSize: 11, color: Color(0xFF334155)), overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 75,
              child: Center(
                child: Text(r.totChln.toStringAsFixed(2), style: const TextStyle(fontSize: 11, color: Color(0xFF475569))),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 75,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: const Color(0xFFECFDF5), borderRadius: BorderRadius.circular(4)),
                  child: Text(r.totAcc.toStringAsFixed(2), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF047857))),
                ),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 95,
              child: Center(
                child: Text(r.grossAmt.toStringAsFixed(2), style: const TextStyle(fontSize: 11, color: Color(0xFF475569))),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 100,
              child: Center(
                child: Text('₹ ${r.netAmt.toStringAsFixed(2)}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: AppColors.primaryColor)),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 100,
              child: Text(r.vehicleNo.isEmpty ? '-' : r.vehicleNo, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)), overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 85,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    icon: const Icon(Icons.visibility_outlined, size: 15, color: Color(0xFF2563EB)),
                    tooltip: 'View Details',
                    onPressed: onView,
                    constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                    padding: EdgeInsets.zero,
                  ),
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 15, color: Color(0xFFD97706)),
                    tooltip: 'Edit Entry',
                    onPressed: onEdit,
                    constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                    padding: EdgeInsets.zero,
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, size: 15, color: Color(0xFFDC2626)),
                    tooltip: 'Delete',
                    onPressed: onDelete,
                    constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                    padding: EdgeInsets.zero,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MaterialReceiptViewModal extends StatelessWidget {
  final Map<String, dynamic> detail;

  const _MaterialReceiptViewModal({required this.detail});

  @override
  Widget build(BuildContext context) {
    final items = (detail['items'] as List<dynamic>?) ?? [];
    final charges = (detail['charges'] as List<dynamic>?) ?? [];

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      child: Container(
        width: 1050,
        constraints: const BoxConstraints(maxHeight: 700),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 30,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: const BoxDecoration(
                color: Color(0xFFF1F5F9),
                borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
              ),
              child: Row(
                children: [
                  const Icon(Icons.inventory_2_rounded, color: AppColors.primaryColor, size: 20),
                  const SizedBox(width: 10),
                  Text(
                    'Material Receipt Detail — ${detail['mrnNo']}',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header metadata
                    Wrap(
                      spacing: 24,
                      runSpacing: 10,
                      children: [
                        _buildInfoChip('Supplier', detail['partyName']?.toString() ?? ''),
                        _buildInfoChip('Store', detail['strName']?.toString() ?? ''),
                        _buildInfoChip('Department', detail['deptName']?.toString() ?? ''),
                        _buildInfoChip('Mode', detail['mode']?.toString() ?? ''),
                        _buildInfoChip('Vehicle', detail['vehicleNo']?.toString() ?? '-'),
                        _buildInfoChip('Challan No.', detail['chlnNo']?.toString() ?? '-'),
                        _buildInfoChip('Bill No.', detail['billNo']?.toString() ?? '-'),
                        _buildInfoChip('Gross Amount', '₹ ${(detail['grossAmt'] as num?)?.toStringAsFixed(2) ?? "0.00"}'),
                        _buildInfoChip('Net Amount', '₹ ${(detail['netAmt'] as num?)?.toStringAsFixed(2) ?? "0.00"}'),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Items table
                    const Text('Line Items', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        children: [
                          Container(
                            height: 32,
                            color: const Color(0xFFF8FAFC),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: const Row(
                              children: [
                                SizedBox(width: 40, child: Text('Sr', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold))),
                                SizedBox(width: 110, child: Text('Item Code', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold))),
                                Expanded(child: Text('Description', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold))),
                                SizedBox(width: 60, child: Text('UQC', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold))),
                                SizedBox(width: 80, child: Text('Chln Qty', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold))),
                                SizedBox(width: 80, child: Text('Acc Qty', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold))),
                                SizedBox(width: 80, child: Text('Rate', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold))),
                                SizedBox(width: 90, child: Text('Amount', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold))),
                              ],
                            ),
                          ),
                          ...items.map((item) {
                            final m = item as Map<String, dynamic>;
                            return Container(
                              height: 34,
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              decoration: const BoxDecoration(
                                border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
                              ),
                              child: Row(
                                children: [
                                  SizedBox(width: 40, child: Text('${m['mrdSrNo'] ?? 1}', style: const TextStyle(fontSize: 11))),
                                  SizedBox(width: 110, child: Text('${m['itemCode'] ?? ''}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold))),
                                  Expanded(child: Text('${m['itemName'] ?? ''}', style: const TextStyle(fontSize: 11), overflow: TextOverflow.ellipsis)),
                                  SizedBox(width: 60, child: Text('${m['unitName'] ?? ''}', style: const TextStyle(fontSize: 11))),
                                  SizedBox(width: 80, child: Text('${m['chlnQty'] ?? 0.0}', style: const TextStyle(fontSize: 11))),
                                  SizedBox(width: 80, child: Text('${m['accQty'] ?? 0.0}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF047857)))),
                                  SizedBox(width: 80, child: Text('${m['rate'] ?? 0.0}', style: const TextStyle(fontSize: 11))),
                                  SizedBox(width: 90, child: Text('₹ ${m['amt'] ?? 0.0}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primaryColor))),
                                ],
                              ),
                            );
                          }),
                        ],
                      ),
                    ),

                    if (charges.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      const Text('Landed Charges', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        children: charges.map((c) {
                          final cm = c as Map<String, dynamic>;
                          final addLess = cm['addLess']?.toString() ?? '+';
                          final isAdd = addLess == '+';
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: isAdd ? const Color(0xFFECFDF5) : const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: isAdd ? const Color(0xFF86EFAC) : const Color(0xFFFCA5A5)),
                            ),
                            child: Text(
                              '${cm['chgName']}: ${isAdd ? "+" : "-"} ₹ ${(cm['amt'] as num?)?.toStringAsFixed(2) ?? "0.00"}',
                              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: isAdd ? const Color(0xFF047857) : const Color(0xFFDC2626)),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoChip(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.slateMuted)),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF0F172A))),
      ],
    );
  }
}

class _MaterialReceiptDeleteConfirmDialog extends StatelessWidget {
  final String code;

  const _MaterialReceiptDeleteConfirmDialog({required this.code});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 22),
          SizedBox(width: 8),
          Text('Confirm Deletion', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        ],
      ),
      content: Text(
        'Are you sure you want to delete Material Receipt Note "$code"? This will reverse stock updates and cannot be undone.',
        style: const TextStyle(fontSize: 12.5),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel', style: TextStyle(color: Color(0xFF64748B))),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.error,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          child: const Text('Delete'),
        ),
      ],
    );
  }
}

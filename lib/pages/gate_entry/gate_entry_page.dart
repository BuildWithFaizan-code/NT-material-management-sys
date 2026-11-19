import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../design/app_colors.dart';
import 'gate_entry_models.dart';
import 'gate_entry_service.dart';
import 'widgets/gate_entry_export_modal_dialog.dart';
import 'widgets/gate_entry_wizard_dialog.dart';

String _fmtDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

class GateEntryPage extends StatefulWidget {
  const GateEntryPage({super.key});

  @override
  State<GateEntryPage> createState() => _GateEntryPageState();
}

class _GateEntryPageState extends State<GateEntryPage> {
  final GateEntryService _service = GateEntryService();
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

  // Selection & In-Page Notification Banner (No raw SnackBars)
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
  GateEntryLookups? _lookups;
  List<GateEntryGridRecord> _records = [];
  int _totalCount = 0;
  int _currentPage = 1;
  final int _pageSize = 25;

  // KPI Aggregates
  double _kpiTotalQty = 0;
  int _kpiBillCount = 0;
  int _kpiChallanCount = 0;

  Timer? _debounce;

  static const List<String> _modeFilters = [
    'All',
    'Direct',
    'PO',
    'Inter Company',
    'LR Mode',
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
      final l = await _service.fetchLookups();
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
      final res = await _service.fetchRecords(
        search: _searchCtrl.text.trim().isEmpty ? null : _searchCtrl.text.trim(),
        mode: _selectedModeFilter,
        fromDate: _fromDate,
        toDate: _toDate,
        page: page,
        pageSize: _pageSize,
      );

      if (mounted) {
        setState(() {
          _records = res.records;
          _totalCount = res.totalCount;
          _kpiTotalQty = res.kpiTotalQty;
          _kpiBillCount = res.kpiBillCount;
          _kpiChallanCount = res.kpiChallanCount;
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
    if (_lookups == null) {
      await _loadLookups();
    }
    if (!mounted || _lookups == null) {
      _showNotification('Unable to load master lookups. Please retry.', isError: true);
      return;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => GateEntryWizardDialog(
        service: _service,
        lookups: _lookups!,
        onSaved: (created) {
          _loadLookups();
          _loadRecords(page: 1).then((_) => _triggerRowGlow(created.geNo, isEdit: false));
          _showNotification('Gate Entry ${created.geNo} saved successfully.');
        },
      ),
    );
  }

  Future<void> _openEditEntryWizard(String geNo) async {
    try {
      if (_lookups == null) await _loadLookups();
      final detail = await _service.fetchByCode(geNo);
      if (!mounted || _lookups == null) return;

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => GateEntryWizardDialog(
          service: _service,
          lookups: _lookups!,
          editDetail: detail,
          onSaved: (updated) {
            _loadRecords(page: _currentPage).then((_) => _triggerRowGlow(updated.geNo, isEdit: true));
            _showNotification('Gate Entry ${updated.geNo} updated successfully.');
          },
        ),
      );
    } catch (e) {
      if (mounted) _showNotification(e.toString().replaceFirst('Exception: ', ''), isError: true);
    }
  }

  Future<void> _openViewDetailModal(String geNo) async {
    try {
      final detail = await _service.fetchByCode(geNo);
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (_) => _GateEntryViewModal(detail: detail),
      );
    } catch (e) {
      if (mounted) _showNotification(e.toString().replaceFirst('Exception: ', ''), isError: true);
    }
  }

  Future<void> _handleDelete(String geNo) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _GateEntryDeleteConfirmDialog(code: geNo),
    );

    if (confirmed == true) {
      try {
        await _service.deleteEntry(geNo);
        if (mounted) {
          _showNotification('Gate Entry $geNo deleted successfully.');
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
      builder: (_) => GateEntryExportModalDialog(
        title: 'Export Gate Entry Records',
        reportHeading: 'NT-MMS ERP — GATE ENTRY MANAGER REPORT',
        filePrefix: 'Gate_Entry_Manager',
        headers: const [
          'Gate Ref No.',
          'Gate No.',
          'Date',
          'Mode',
          'Store',
          'Supplier',
          'Ch./Bill No.',
          'Type',
          'Vehicle No.',
          'Items',
          'Total Qty',
          'Remark',
        ],
        rows: _records
            .map(
              (r) => GateEntryExportRow(
                id: r.geNo,
                primaryCode: r.geNo,
                title: r.partyName.isEmpty ? 'Supplier #${r.partyCode}' : r.partyName,
                subtitle: 'Gate #${r.gateNo} • ${_fmtDate(r.geDate)} • ${r.geMode} • ${r.storeName}',
                badgeText: 'Qty: ${r.totQty.toStringAsFixed(2)}',
                cells: [
                  r.geNo,
                  '${r.gateNo}',
                  _fmtDate(r.geDate),
                  r.geMode,
                  r.storeName,
                  r.partyName,
                  r.chNo,
                  r.isBill ? 'Bill' : 'Challan',
                  r.vehiNo,
                  '${r.totItem.toInt()}',
                  r.totQty.toStringAsFixed(2),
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

          // 3. In-Page Feedback Banner (No raw SnackBars)
          if (_notificationMessage != null) ...[
            _buildNotificationBanner(),
            const SizedBox(height: 12),
          ],

          // 4. Filter & Search Toolbar
          _buildFilterToolbar(),
          const SizedBox(height: 14),

          // 5. Main Corporate Table Card (Department Master Design)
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
                    // Table Viewport
                    Expanded(
                      child: _isLoading
                          ? const Center(child: CircularProgressIndicator(color: AppColors.secondaryColor))
                          : _errorMessage != null
                              ? Center(
                                  child: Text(
                                    _errorMessage!,
                                    style: const TextStyle(color: AppColors.error, fontSize: 13),
                                  ),
                                )
                              : _records.isEmpty
                                  ? const Center(
                                      child: Text(
                                        'No gate entry records found for this filter.',
                                        style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13.5),
                                      ),
                                    )
                                  : Stack(
                                      children: [
                                        LayoutBuilder(
                                          builder: (context, constraints) {
                                            final double tableWidth = math.max(constraints.maxWidth, 1380.0);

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
                                                              final isGlowing = r.geNo == _recentlySavedCode ||
                                                                  r.geNo == _recentlyUpdatedCode;
                                                              final isSelected = r.geNo == _selectedRowCode;

                                                              return _AnimatedGateEntryRow(
                                                                key: ValueKey<String>(r.geNo),
                                                                r: r,
                                                                idx: ((_currentPage - 1) * _pageSize) + idx,
                                                                isGlowing: isGlowing,
                                                                isSelected: isSelected,
                                                                onTap: () => setState(() => _selectedRowCode = r.geNo),
                                                                onView: () => _openViewDetailModal(r.geNo),
                                                                onEdit: () => _openEditEntryWizard(r.geNo),
                                                                onDelete: () => _handleDelete(r.geNo),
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
                                              child: _buildFloatingScrollButton(
                                                Icons.arrow_back_ios_new_rounded,
                                                _scrollLeft,
                                              ),
                                            ),
                                          ),
                                        if (_canScrollRight)
                                          Positioned(
                                            right: 12,
                                            top: 60,
                                            bottom: 40,
                                            child: Center(
                                              child: _buildFloatingScrollButton(
                                                Icons.arrow_forward_ios_rounded,
                                                _scrollRight,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                    ),

                    // Pagination Bar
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
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: AppColors.secondaryColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.sensor_door_outlined, color: AppColors.secondaryColor, size: 24),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Gate Entry Manager',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                  letterSpacing: -0.3,
                ),
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                'Transaction → Material Inward → Gate Entry Manager • Live GateEntryMst & PO tracking',
                style: TextStyle(fontSize: 12, color: AppColors.slateMuted),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: 14),

        // 100% Project Master Orbiting Export Button
        GateEntryAnimatedExportButton(onPressed: _openExportModal),
        const SizedBox(width: 14),

        // "+ New Entry" Button (Project Master Primary Colors)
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
        _buildKpiCard('Total Gate Entries', '$_totalCount Entries', Icons.sensor_door_outlined, const Color(0xFF0C3B2E)),
        const SizedBox(width: 16),
        _buildKpiCard('Total Quantity Logged', '${_kpiTotalQty.toStringAsFixed(2)} Units', Icons.scale_rounded, const Color(0xFF2563EB)),
        const SizedBox(width: 16),
        _buildKpiCard('Bill Gate Entries', '$_kpiBillCount Bills', Icons.receipt_long_outlined, const Color(0xFFD97706)),
        const SizedBox(width: 16),
        _buildKpiCard('Challan Gate Entries', '$_kpiChallanCount Challans', Icons.local_shipping_outlined, const Color(0xFF10B981)),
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
                  Text(title, style: TextStyle(fontSize: 11, color: AppColors.slateMuted, fontWeight: FontWeight.w600)),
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
                hintText: 'Search by Gate Ref No., Gate No., Supplier, Ch./Bill No., Vehicle, Remark...',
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
                        m == 'All' ? 'All Gate Modes' : m,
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
        color: Color(0xFFF1F5F9), // Department Master Corporate Slate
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
                Flexible(child: Text('SR', style: _geTblHdrStyle, overflow: TextOverflow.ellipsis)),
              ],
            ),
          ),
          SizedBox(width: 8),
          SizedBox(
            width: 135,
            child: Row(
              children: [
                Icon(Icons.confirmation_number_outlined, size: 12, color: Color(0xFF10B981)),
                SizedBox(width: 4),
                Flexible(child: Text('GATE REF NO.', style: _geTblHdrStyle, overflow: TextOverflow.ellipsis)),
              ],
            ),
          ),
          SizedBox(width: 8),
          SizedBox(
            width: 68,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.sensor_door_outlined, size: 12, color: Color(0xFF06B6D4)),
                SizedBox(width: 3),
                Flexible(child: Text('GATE', style: _geTblHdrStyle, overflow: TextOverflow.ellipsis)),
              ],
            ),
          ),
          SizedBox(width: 8),
          SizedBox(
            width: 88,
            child: Row(
              children: [
                Icon(Icons.calendar_today_outlined, size: 12, color: Color(0xFFF59E0B)),
                SizedBox(width: 4),
                Flexible(child: Text('DATE', style: _geTblHdrStyle, overflow: TextOverflow.ellipsis)),
              ],
            ),
          ),
          SizedBox(width: 8),
          SizedBox(
            width: 105,
            child: Row(
              children: [
                Icon(Icons.swap_horiz_rounded, size: 12, color: Color(0xFF06B6D4)),
                SizedBox(width: 4),
                Flexible(child: Text('MODE', style: _geTblHdrStyle, overflow: TextOverflow.ellipsis)),
              ],
            ),
          ),
          SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: Row(
              children: [
                Icon(Icons.business_outlined, size: 12, color: Color(0xFF8B5CF6)),
                SizedBox(width: 4),
                Flexible(child: Text('SUPPLIER', style: _geTblHdrStyle, overflow: TextOverflow.ellipsis)),
              ],
            ),
          ),
          SizedBox(width: 8),
          SizedBox(
            width: 95,
            child: Row(
              children: [
                Icon(Icons.store_outlined, size: 12, color: Color(0xFFF43F5E)),
                SizedBox(width: 4),
                Flexible(child: Text('STORE', style: _geTblHdrStyle, overflow: TextOverflow.ellipsis)),
              ],
            ),
          ),
          SizedBox(width: 8),
          SizedBox(
            width: 95,
            child: Row(
              children: [
                Icon(Icons.receipt_outlined, size: 12, color: Color(0xFF475569)),
                SizedBox(width: 4),
                Flexible(child: Text('CH./BILL NO.', style: _geTblHdrStyle, overflow: TextOverflow.ellipsis)),
              ],
            ),
          ),
          SizedBox(width: 8),
          SizedBox(
            width: 72,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(child: Text('TYPE', style: _geTblHdrStyle, overflow: TextOverflow.ellipsis)),
              ],
            ),
          ),
          SizedBox(width: 8),
          SizedBox(
            width: 88,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.scale_rounded, size: 12, color: Color(0xFF2563EB)),
                SizedBox(width: 4),
                Flexible(child: Text('TOTAL QTY', style: _geTblHdrStyle, overflow: TextOverflow.ellipsis)),
              ],
            ),
          ),
          SizedBox(width: 8),
          SizedBox(
            width: 58,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.view_in_ar_rounded, size: 12, color: Color(0xFFD97706)),
                SizedBox(width: 3),
                Flexible(child: Text('ITM', style: _geTblHdrStyle, overflow: TextOverflow.ellipsis)),
              ],
            ),
          ),
          SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: Row(
              children: [
                Icon(Icons.notes_rounded, size: 12, color: Color(0xFF64748B)),
                SizedBox(width: 4),
                Flexible(child: Text('REMARK', style: _geTblHdrStyle, overflow: TextOverflow.ellipsis)),
              ],
            ),
          ),
          SizedBox(width: 8),
          SizedBox(
            width: 92,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.settings_outlined, size: 12, color: Color(0xFF64748B)),
                SizedBox(width: 3),
                Flexible(child: Text('ACTIONS', style: _geTblHdrStyle, overflow: TextOverflow.ellipsis)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaginationBar() {
    final totalPages = (_totalCount / _pageSize).ceil();
    final startIdx = _totalCount == 0 ? 0 : ((_currentPage - 1) * _pageSize) + 1;
    final endIdx = (_currentPage * _pageSize).clamp(0, _totalCount);

    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: const BoxDecoration(
        color: Color(0xFFF8FAFC),
        border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: Row(
        children: [
          Text(
            'Showing $startIdx - $endIdx of $_totalCount gate entries',
            style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
          ),
          const Spacer(),
          IconButton(
            icon: const Icon(Icons.chevron_left_rounded, size: 20),
            color: _currentPage > 1 ? AppColors.secondaryColor : const Color(0xFFCBD5E1),
            onPressed: _currentPage > 1 ? () => _loadRecords(page: _currentPage - 1) : null,
          ),
          Text(
            'Page $_currentPage of ${totalPages == 0 ? 1 : totalPages}',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right_rounded, size: 20),
            color: _currentPage < totalPages ? AppColors.secondaryColor : const Color(0xFFCBD5E1),
            onPressed: _currentPage < totalPages ? () => _loadRecords(page: _currentPage + 1) : null,
          ),
        ],
      ),
    );
  }

  Widget _buildFloatingScrollButton(IconData icon, VoidCallback onPressed) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: IconButton(
        icon: Icon(icon, size: 16, color: AppColors.secondaryColor),
        onPressed: onPressed,
        splashRadius: 20,
      ),
    );
  }
}

// ============================================================================
// DEPARTMENT MASTER STYLE ANIMATED ROW WIDGET
// ============================================================================
class _AnimatedGateEntryRow extends StatefulWidget {
  final GateEntryGridRecord r;
  final int idx;
  final bool isGlowing;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onView;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _AnimatedGateEntryRow({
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
  State<_AnimatedGateEntryRow> createState() => _AnimatedGateEntryRowState();
}

class _AnimatedGateEntryRowState extends State<_AnimatedGateEntryRow> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final r = widget.r;
    final isGlowing = widget.isGlowing;
    final isSelected = widget.isSelected;
    const glowColor = Color(0xFFF59E0B);

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _isHovered ? 1.004 : 1.0,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
            margin: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: isGlowing
                  ? glowColor.withValues(alpha: 0.14)
                  : (isSelected
                      ? AppColors.secondaryColor.withValues(alpha: 0.08)
                      : (_isHovered ? const Color(0xFFF0FDF4) : Colors.white)),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isGlowing
                    ? glowColor
                    : (isSelected
                        ? AppColors.secondaryColor
                        : (_isHovered ? const Color(0xFF16A34A) : const Color(0xFFE2E8F0))),
                width: isGlowing ? 2.0 : (_isHovered || isSelected ? 1.4 : 1.0),
              ),
              boxShadow: isGlowing
                  ? [
                      BoxShadow(
                        color: glowColor.withValues(alpha: 0.35),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : (_isHovered
                      ? [
                          BoxShadow(
                            color: const Color(0xFF16A34A).withValues(alpha: 0.16),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.015),
                            blurRadius: 2,
                            offset: const Offset(0, 1),
                          ),
                        ]),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 44,
                  child: Center(
                    child: Text(
                      '${widget.idx + 1}',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF64748B)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 135,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: AppColors.secondaryColor.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: AppColors.secondaryColor.withValues(alpha: 0.2), width: 0.8),
                      ),
                      child: Text(
                        r.geNo,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                          color: AppColors.secondaryColor,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 68,
                  child: Center(
                    child: Text(
                      '#${r.gateNo}',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF334155)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 88,
                  child: Text(
                    _fmtDate(r.geDate),
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF475569)),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 105,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: const Color(0xFFCBD5E1), width: 0.8),
                      ),
                      child: Text(
                        r.geMode,
                        style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: Tooltip(
                    message: r.partyName,
                    child: Text(
                      r.partyName.isEmpty ? '-' : r.partyName,
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 95,
                  child: Text(
                    r.storeName.isEmpty ? '-' : r.storeName,
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF475569)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 95,
                  child: Text(
                    r.chNo.isEmpty ? '-' : r.chNo,
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 72,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: r.isBill ? const Color(0xFFECFDF5) : const Color(0xFFFFF7ED),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: r.isBill ? const Color(0xFFA7F3D0) : const Color(0xFFFED7AA),
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        r.isBill ? 'BILL' : 'CHALLAN',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: r.isBill ? const Color(0xFF047857) : const Color(0xFFC2410C),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 88,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: const Color(0xFFBFDBFE), width: 0.8),
                      ),
                      child: Text(
                        r.totQty.toStringAsFixed(2),
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF1D4ED8)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 58,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFFDE68A), width: 0.8),
                      ),
                      child: Text(
                        '${r.totItem.toInt()}',
                        style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFFB45309)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: Tooltip(
                    message: r.remark.isEmpty ? 'No Remark' : r.remark,
                    child: Text(
                      r.remark.isEmpty ? '-' : r.remark,
                      style: TextStyle(
                        fontSize: 11,
                        color: r.remark.isEmpty ? const Color(0xFF94A3B8) : const Color(0xFF475569),
                        fontStyle: r.remark.isEmpty ? FontStyle.italic : FontStyle.normal,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 92,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.visibility_outlined, size: 15, color: Color(0xFF2563EB)),
                        tooltip: 'View Details',
                        onPressed: widget.onView,
                        constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                        padding: EdgeInsets.zero,
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 15, color: Color(0xFFD97706)),
                        tooltip: 'Edit Gate Entry',
                        onPressed: widget.onEdit,
                        constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                        padding: EdgeInsets.zero,
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, size: 15, color: Color(0xFFDC2626)),
                        tooltip: 'Delete Gate Entry',
                        onPressed: widget.onDelete,
                        constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                        padding: EdgeInsets.zero,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// VIEW DETAIL MODAL
// ============================================================================
class _GateEntryViewModal extends StatelessWidget {
  final GateEntryDetail detail;
  const _GateEntryViewModal({required this.detail});

  @override
  Widget build(BuildContext context) {
    final hasPo = GateEntryModeSchema.hasPoColumn(detail.geMode);
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 30, vertical: 24),
      child: Container(
        width: 1020,
        height: 620,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.22),
              blurRadius: 32,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
                color: const Color(0xFFF8FAFC),
                child: Row(
                  children: [
                    const Icon(Icons.visibility_outlined, color: AppColors.primaryColor, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Gate Entry Details — ${detail.geNo}',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                          ),
                          Text(
                            'Gate #${detail.gateNo} • ${_fmtDate(detail.geDate)} • ${detail.geMode} • ${detail.storeName}',
                            style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 28,
                        runSpacing: 12,
                        children: [
                          _field('Supplier', detail.partyName),
                          _field('GSTIN', detail.gstin.isEmpty ? '-' : detail.gstin),
                          _field('Cap. Mode', detail.capModeName.isEmpty ? '-' : detail.capModeName),
                          _field('Ch./Bill No.', detail.chNo.isEmpty ? '-' : detail.chNo),
                          _field('Document Type', detail.isBill ? 'Bill' : 'Challan'),
                          _field('Vehicle No.', detail.vehiNo.isEmpty ? '-' : detail.vehiNo),
                          _field('Person', detail.personName.isEmpty ? '-' : detail.personName),
                          _field('Total Items', '${detail.totItem.toInt()}'),
                          _field('Total Qty', detail.totQty.toStringAsFixed(2)),
                          _field('Remark', detail.remark.isEmpty ? '-' : detail.remark),
                        ],
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'Gate Entry Line Items',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          children: [
                            Container(
                              height: 36,
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              decoration: const BoxDecoration(
                                color: Color(0xFF0C3B2E),
                                borderRadius: BorderRadius.vertical(top: Radius.circular(9)),
                              ),
                              child: Row(
                                children: [
                                  const SizedBox(width: 40, child: Text('Srl.', style: _geViewHdrStyle)),
                                  if (hasPo) const SizedBox(width: 120, child: Text('PO No.', style: _geViewHdrStyle)),
                                  const SizedBox(width: 130, child: Text('Item Code', style: _geViewHdrStyle)),
                                  const Expanded(flex: 3, child: Text('Item Name', style: _geViewHdrStyle)),
                                  const SizedBox(width: 70, child: Text('UQC', style: _geViewHdrStyle)),
                                  const Expanded(flex: 2, child: Text('Department', style: _geViewHdrStyle)),
                                  const SizedBox(width: 85, child: Text('Merge No', style: _geViewHdrStyle)),
                                  const SizedBox(width: 85, child: Text('Qty', textAlign: TextAlign.right, style: _geViewHdrStyle)),
                                ],
                              ),
                            ),
                            ...detail.lines.map(
                              (l) => Container(
                                height: 36,
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                decoration: const BoxDecoration(
                                  border: Border(top: BorderSide(color: Color(0xFFF1F5F9))),
                                ),
                                child: Row(
                                  children: [
                                    SizedBox(width: 40, child: Text('${l.srNo}', style: const TextStyle(fontSize: 11.5))),
                                    if (hasPo) SizedBox(width: 120, child: Text(l.poNo, style: const TextStyle(fontSize: 11.5))),
                                    SizedBox(width: 130, child: Text(l.itemCode, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700))),
                                    Expanded(flex: 3, child: Text(l.itemName, style: const TextStyle(fontSize: 11.5), overflow: TextOverflow.ellipsis)),
                                    SizedBox(width: 70, child: Text(l.uqc, style: const TextStyle(fontSize: 11.5))),
                                    Expanded(flex: 2, child: Text(l.departmentName, style: const TextStyle(fontSize: 11.5), overflow: TextOverflow.ellipsis)),
                                    SizedBox(width: 85, child: Text(l.mergeNo.isEmpty ? '-' : l.mergeNo, style: const TextStyle(fontSize: 11.5))),
                                    SizedBox(
                                      width: 85,
                                      child: Text(
                                        l.qty.toStringAsFixed(2),
                                        textAlign: TextAlign.right,
                                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B))),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
      ],
    );
  }
}

// ============================================================================
// DELETE CONFIRMATION DIALOG
// ============================================================================
class _GateEntryDeleteConfirmDialog extends StatelessWidget {
  final String code;
  const _GateEntryDeleteConfirmDialog({required this.code});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.delete_forever_rounded, color: Color(0xFFDC2626), size: 22),
          ),
          const SizedBox(width: 10),
          const Text('Delete Gate Entry', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        ],
      ),
      content: Text(
        'Are you sure you want to permanently delete Gate Entry $code?\n\n'
        '• Linked PO pending quantities will automatically be restored.\n'
        '• Audit deletion entry will be logged in DAYBOOK under GTE.\n\n'
        'This action cannot be undone.',
        style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel', style: TextStyle(color: Color(0xFF64748B), fontWeight: FontWeight.w600)),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFDC2626),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          child: const Text('Delete Gate Entry', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }
}

const TextStyle _geTblHdrStyle = TextStyle(
  fontSize: 10.5,
  fontWeight: FontWeight.w800,
  color: Color(0xFF475569),
  letterSpacing: 0.3,
);

const TextStyle _geViewHdrStyle = TextStyle(
  fontSize: 11,
  fontWeight: FontWeight.bold,
  color: Colors.white,
);

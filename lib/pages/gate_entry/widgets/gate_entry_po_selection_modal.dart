import 'dart:async';
import 'package:flutter/material.dart';
import '../../../design/app_colors.dart';
import '../gate_entry_models.dart';
import '../gate_entry_service.dart';
import 'gate_entry_export_modal_dialog.dart';

class GateEntryPoSelectionResult {
  final GateEntryPendingPoSummary poSummary;
  final List<GateEntryPendingPoLine> selectedLines;

  const GateEntryPoSelectionResult({
    required this.poSummary,
    required this.selectedLines,
  });
}

/// Two-Stage Purchase Order Lookup Modal (Group Master Table UI + 100% Project Master Export):
/// Stage 1: Pending PO Master List (PO No., Date, Supplier, PO_QTY, Gate Qty, PEND_QTY)
/// Stage 2: Item Sub-Selection Checklist Modal -> Auto-fills live right-pane grid
class GateEntryPoSelectionModal extends StatefulWidget {
  final GateEntryService service;
  final int? filterPartyCode;
  final ValueChanged<GateEntryPoSelectionResult> onConfirm;

  const GateEntryPoSelectionModal({
    super.key,
    required this.service,
    this.filterPartyCode,
    required this.onConfirm,
  });

  @override
  State<GateEntryPoSelectionModal> createState() => _GateEntryPoSelectionModalState();
}

class _GateEntryPoSelectionModalState extends State<GateEntryPoSelectionModal> {
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _poScrollCtrl = ScrollController();
  final ScrollController _itemScrollCtrl = ScrollController();

  List<GateEntryPendingPoSummary> _pos = [];
  bool _isLoading = true;
  String? _errorMessage;
  String _searchQuery = '';
  String? _hoveredPoNo;
  bool _filterBySelectedSupplier = true;
  Timer? _debounce;

  // Stage 2: Item Sub-Selection Checklist state
  GateEntryPendingPoSummary? _activePo;
  final Set<int> _checkedPIds = {};
  String? _stage2Warning;

  @override
  void initState() {
    super.initState();
    _filterBySelectedSupplier = widget.filterPartyCode != null && widget.filterPartyCode! > 0;
    _fetchPendingPos();
    _searchCtrl.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.removeListener(_onSearchChanged);
    _searchCtrl.dispose();
    _poScrollCtrl.dispose();
    _itemScrollCtrl.dispose();
    super.dispose();
  }

  String _fmtDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  void _onSearchChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) {
        setState(() => _searchQuery = _searchCtrl.text.trim());
        _fetchPendingPos();
      }
    });
  }

  Future<void> _fetchPendingPos() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final list = await widget.service.fetchPendingPos(
        partyCode: _filterBySelectedSupplier ? widget.filterPartyCode : null,
        search: _searchQuery.isEmpty ? null : _searchQuery,
      );
      if (mounted) {
        setState(() {
          _pos = list;
          _isLoading = false;
        });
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

  void _openItemChecklist(GateEntryPendingPoSummary po) {
    setState(() {
      _activePo = po;
      _stage2Warning = null;
      _checkedPIds
        ..clear()
        ..addAll(po.lines.map((l) => l.pId));
    });
  }

  void _confirmSelection() {
    final po = _activePo;
    if (po == null) return;
    final selected = po.lines.where((l) => _checkedPIds.contains(l.pId)).toList();
    if (selected.isEmpty) {
      setState(() => _stage2Warning = 'Please check at least one PO item to auto-fill.');
      return;
    }
    widget.onConfirm(GateEntryPoSelectionResult(poSummary: po, selectedLines: selected));
    Navigator.of(context).pop();
  }

  void _openExportModal() {
    if (_activePo != null) {
      final lines = _activePo!.lines;
      showDialog(
        context: context,
        builder: (_) => GateEntryExportModalDialog(
          title: 'Export PO ${_activePo!.poNo} Line Items',
          reportHeading: 'NT-MMS PENDING PO ITEMS — ${_activePo!.poNo}',
          filePrefix: 'Pending_PO_Items',
          headers: const ['P_ID', 'Item Code', 'Item Name', 'UQC', 'Department', 'Merge No', 'PO Qty', 'Gate Qty', 'Pend Qty'],
          rows: lines
              .map(
                (l) => GateEntryExportRow(
                  id: '${l.pId}',
                  primaryCode: l.itemCode,
                  title: l.itemName,
                  subtitle: '${l.departmentName} • UQC: ${l.unitName}',
                  badgeText: 'Pend: ${l.pendQty.toStringAsFixed(2)}',
                  cells: [
                    '${l.pId}',
                    l.itemCode,
                    l.itemName,
                    l.unitName,
                    l.departmentName,
                    l.mergeNo,
                    l.poQty.toStringAsFixed(2),
                    l.gateQty.toStringAsFixed(2),
                    l.pendQty.toStringAsFixed(2),
                  ],
                ),
              )
              .toList(),
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (_) => GateEntryExportModalDialog(
        title: 'Export Pending Purchase Orders',
        reportHeading: 'NT-MMS GATE ENTRY — PENDING PO LIST',
        filePrefix: 'GateEntry_Pending_POs',
        headers: const ['PO No.', 'PO Date', 'Supplier', 'Items', 'PO Qty', 'Gate Qty', 'Pend Qty'],
        rows: _pos
            .map(
              (p) => GateEntryExportRow(
                id: p.poNo,
                primaryCode: p.poNo,
                title: p.partyName,
                subtitle: 'Date: ${_fmtDate(p.poDate)} • ${p.totalItems} items',
                badgeText: 'Pend: ${p.totalPendQty.toStringAsFixed(2)}',
                cells: [
                  p.poNo,
                  _fmtDate(p.poDate),
                  p.partyName,
                  '${p.totalItems}',
                  p.totalPoQty.toStringAsFixed(2),
                  p.totalGateQty.toStringAsFixed(2),
                  p.totalPendQty.toStringAsFixed(2),
                ],
              ),
            )
            .toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isStage2 = _activePo != null;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: Container(
        width: 1080,
        height: 670,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.22),
              blurRadius: 32,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Column(
            children: [
              // Header
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
                decoration: const BoxDecoration(
                  color: Color(0xFFF8FAFC),
                  border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
                ),
                child: Row(
                  children: [
                    if (isStage2) ...[
                      IconButton(
                        onPressed: () => setState(() => _activePo = null),
                        icon: const Icon(Icons.arrow_back_rounded, color: AppColors.primaryColor, size: 20),
                        tooltip: 'Back to PO List',
                        splashRadius: 18,
                      ),
                      const SizedBox(width: 4),
                    ],
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: AppColors.primaryColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        isStage2 ? Icons.checklist_rounded : Icons.shopping_bag_outlined,
                        color: AppColors.primaryColor,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isStage2
                                ? 'Verify & Select Items — ${_activePo!.poNo}'
                                : 'Select Pending Purchase Order (SELECT PO)',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isStage2
                                ? 'Supplier: ${_activePo!.partyName} • Date: ${_fmtDate(_activePo!.poDate)} • Check items to auto-fill grid'
                                : 'Select an active PO to inspect line items and auto-fill pending quantities',
                            style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    GateEntryAnimatedExportButton(height: 36, onPressed: _openExportModal),
                    const SizedBox(width: 10),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
                      splashRadius: 18,
                    ),
                  ],
                ),
              ),

              if (!isStage2) ..._buildStage1PoList() else ..._buildStage2ItemChecklist(),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildStage1PoList() {
    return [
      // Search & Supplier Filter Bar
      Container(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 12),
        color: Colors.white,
        child: Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 40,
                child: TextField(
                  controller: _searchCtrl,
                  autofocus: true,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search_rounded, size: 18, color: Color(0xFF64748B)),
                    hintText: 'Search by PO Number, Supplier Name, or Item Code...',
                    hintStyle: const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14),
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
            if (widget.filterPartyCode != null && widget.filterPartyCode! > 0) ...[
              const SizedBox(width: 14),
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  setState(() => _filterBySelectedSupplier = !_filterBySelectedSupplier);
                  _fetchPendingPos();
                },
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: _filterBySelectedSupplier
                        ? AppColors.secondaryColor.withValues(alpha: 0.1)
                        : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _filterBySelectedSupplier ? AppColors.secondaryColor : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _filterBySelectedSupplier
                            ? Icons.check_box_rounded
                            : Icons.check_box_outline_blank_rounded,
                        size: 16,
                        color: AppColors.secondaryColor,
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        'Selected Supplier Only',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),

      // Table Header
      Container(
        height: 36,
        margin: const EdgeInsets.symmetric(horizontal: 22),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: const Row(
          children: [
            SizedBox(
              width: 140,
              child: Text('PO NO.', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569))),
            ),
            SizedBox(width: 10),
            SizedBox(
              width: 90,
              child: Text('PO DATE', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569))),
            ),
            SizedBox(width: 10),
            Expanded(
              flex: 3,
              child: Text('SUPPLIER NAME', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569))),
            ),
            SizedBox(width: 10),
            SizedBox(
              width: 65,
              child: Center(child: Text('ITEMS', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)))),
            ),
            SizedBox(width: 10),
            SizedBox(
              width: 90,
              child: Center(child: Text('PO_QTY', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)))),
            ),
            SizedBox(width: 10),
            SizedBox(
              width: 90,
              child: Center(child: Text('GATE QTY', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)))),
            ),
            SizedBox(width: 10),
            SizedBox(
              width: 95,
              child: Center(child: Text('PEND_QTY', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)))),
            ),
            SizedBox(width: 10),
            SizedBox(
              width: 95,
              child: Center(child: Text('ACTION', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)))),
            ),
          ],
        ),
      ),

      // PO List Rows
      Expanded(
        child: Container(
          margin: const EdgeInsets.fromLTRB(22, 0, 22, 18),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(12)),
            border: Border(
              left: BorderSide(color: Color(0xFFE2E8F0)),
              right: BorderSide(color: Color(0xFFE2E8F0)),
              bottom: BorderSide(color: Color(0xFFE2E8F0)),
            ),
          ),
          child: _isLoading
              ? const Center(child: CircularProgressIndicator(color: AppColors.secondaryColor))
              : _errorMessage != null
                  ? Center(child: Text(_errorMessage!, style: const TextStyle(color: AppColors.error, fontSize: 13)))
                  : _pos.isEmpty
                      ? const Center(
                          child: Text(
                            'No pending Purchase Orders found.',
                            style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                          ),
                        )
                      : Scrollbar(
                          controller: _poScrollCtrl,
                          thumbVisibility: true,
                          child: ListView.separated(
                            controller: _poScrollCtrl,
                            padding: const EdgeInsets.all(6),
                            itemCount: _pos.length,
                            separatorBuilder: (ctx, idx) => const SizedBox(height: 4),
                            itemBuilder: (_, idx) {
                              final po = _pos[idx];
                              final isHovered = _hoveredPoNo == po.poNo;

                              return MouseRegion(
                                cursor: SystemMouseCursors.click,
                                onEnter: (_) => setState(() => _hoveredPoNo = po.poNo),
                                onExit: (_) => setState(() => _hoveredPoNo = null),
                                child: GestureDetector(
                                  onTap: () => _openItemChecklist(po),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 140),
                                    height: 42,
                                    padding: const EdgeInsets.symmetric(horizontal: 10),
                                    decoration: BoxDecoration(
                                      color: isHovered ? const Color(0xFFF0FDF4) : Colors.white,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: isHovered ? const Color(0xFF16A34A) : const Color(0xFFE2E8F0),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        SizedBox(
                                          width: 140,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: AppColors.secondaryColor.withValues(alpha: 0.08),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              po.poNo,
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w800,
                                                color: AppColors.secondaryColor,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        SizedBox(
                                          width: 90,
                                          child: Text(
                                            _fmtDate(po.poDate),
                                            style: const TextStyle(fontSize: 11.5, color: Color(0xFF475569)),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          flex: 3,
                                          child: Text(
                                            po.partyName,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: Color(0xFF0F172A),
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        SizedBox(
                                          width: 65,
                                          child: Center(
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFFEF3C7),
                                                borderRadius: BorderRadius.circular(10),
                                              ),
                                              child: Text(
                                                '${po.totalItems}',
                                                style: const TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: Color(0xFFB45309),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        SizedBox(
                                          width: 90,
                                          child: Center(
                                            child: Text(
                                              po.totalPoQty.toStringAsFixed(2),
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF334155),
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        SizedBox(
                                          width: 90,
                                          child: Center(
                                            child: Text(
                                              po.totalGateQty.toStringAsFixed(2),
                                              style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        SizedBox(
                                          width: 95,
                                          child: Center(
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFEFF6FF),
                                                borderRadius: BorderRadius.circular(6),
                                                border: Border.all(color: const Color(0xFFBFDBFE)),
                                              ),
                                              child: Text(
                                                po.totalPendQty.toStringAsFixed(2),
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w800,
                                                  color: Color(0xFF1D4ED8),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        SizedBox(
                                          width: 95,
                                          child: Center(
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                              decoration: BoxDecoration(
                                                color: isHovered ? AppColors.primaryColor : const Color(0xFFF1F5F9),
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                'Pick Items →',
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: isHovered ? Colors.white : const Color(0xFF334155),
                                                ),
                                              ),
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
                        ),
        ),
      ),
    ];
  }

  List<Widget> _buildStage2ItemChecklist() {
    final po = _activePo!;
    final allChecked = po.lines.isNotEmpty && po.lines.every((l) => _checkedPIds.contains(l.pId));

    return [
      if (_stage2Warning != null)
        Container(
          margin: const EdgeInsets.fromLTRB(22, 12, 22, 0),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFFEF2F2),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFFCA5A5)),
          ),
          child: Row(
            children: [
              const Icon(Icons.error_outline_rounded, size: 16, color: Color(0xFFDC2626)),
              const SizedBox(width: 8),
              Text(
                _stage2Warning!,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF991B1B)),
              ),
            ],
          ),
        ),

      // Sub-toolbar
      Padding(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 10),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.secondaryColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '${_checkedPIds.length} of ${po.lines.length} items checked',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.secondaryColor),
              ),
            ),
            const Spacer(),
            OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  if (allChecked) {
                    _checkedPIds.clear();
                  } else {
                    _checkedPIds.addAll(po.lines.map((l) => l.pId));
                  }
                });
              },
              icon: Icon(
                allChecked ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                size: 16,
                color: AppColors.primaryColor,
              ),
              label: Text(
                allChecked ? 'Uncheck All' : 'Check All',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primaryColor),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFFE2E8F0)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ),
      ),

      // Checklist Header
      Container(
        height: 36,
        margin: const EdgeInsets.symmetric(horizontal: 22),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: const Row(
          children: [
            SizedBox(width: 34, child: Center(child: Text('✓', style: TextStyle(fontWeight: FontWeight.w800)))),
            SizedBox(width: 60, child: Text('P_ID', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)))),
            SizedBox(width: 145, child: Text('ITEM CODE', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)))),
            Expanded(flex: 3, child: Text('ITEM NAME', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)))),
            SizedBox(width: 70, child: Center(child: Text('UQC', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569))))),
            Expanded(flex: 2, child: Text('DEPARTMENT', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)))),
            SizedBox(width: 80, child: Center(child: Text('PO QTY', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569))))),
            SizedBox(width: 85, child: Center(child: Text('PEND QTY', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569))))),
          ],
        ),
      ),

      // Checklist Items
      Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 22),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(12)),
            border: Border(
              left: BorderSide(color: Color(0xFFE2E8F0)),
              right: BorderSide(color: Color(0xFFE2E8F0)),
              bottom: BorderSide(color: Color(0xFFE2E8F0)),
            ),
          ),
          child: Scrollbar(
            controller: _itemScrollCtrl,
            thumbVisibility: true,
            child: ListView.separated(
              controller: _itemScrollCtrl,
              padding: const EdgeInsets.all(6),
              itemCount: po.lines.length,
              separatorBuilder: (ctx, idx) => const SizedBox(height: 4),
              itemBuilder: (_, idx) {
                final l = po.lines[idx];
                final checked = _checkedPIds.contains(l.pId);

                return InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    setState(() {
                      _stage2Warning = null;
                      if (checked) {
                        _checkedPIds.remove(l.pId);
                      } else {
                        _checkedPIds.add(l.pId);
                      }
                    });
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    height: 42,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: checked ? const Color(0xFFF0FDF4) : Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: checked ? const Color(0xFF16A34A) : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 34,
                          child: Icon(
                            checked ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                            size: 18,
                            color: checked ? const Color(0xFF16A34A) : const Color(0xFF94A3B8),
                          ),
                        ),
                        SizedBox(
                          width: 60,
                          child: Text(
                            '${l.pId}',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF6366F1)),
                          ),
                        ),
                        SizedBox(
                          width: 145,
                          child: Text(
                            l.itemCode,
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.secondaryColor),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Expanded(
                          flex: 3,
                          child: Text(
                            l.itemName,
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        SizedBox(
                          width: 70,
                          child: Center(
                            child: Text(
                              l.unitName.isEmpty ? '-' : l.unitName,
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF475569)),
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            l.departmentName.isEmpty ? '-' : l.departmentName,
                            style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        SizedBox(
                          width: 80,
                          child: Center(
                            child: Text(
                              l.poQty.toStringAsFixed(2),
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 85,
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                l.pendQty.toStringAsFixed(2),
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF1D4ED8)),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),

      // Stage 2 Footer Bar
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        margin: const EdgeInsets.only(top: 12),
        decoration: const BoxDecoration(
          color: Color(0xFFF8FAFC),
          border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            OutlinedButton.icon(
              onPressed: () => setState(() => _activePo = null),
              icon: const Icon(Icons.arrow_back_rounded, size: 16),
              label: const Text('Back to PO List', style: TextStyle(fontWeight: FontWeight.w600)),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF475569),
                side: const BorderSide(color: Color(0xFFCBD5E1)),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
            ElevatedButton.icon(
              onPressed: _confirmSelection,
              icon: const Icon(Icons.playlist_add_check_rounded, size: 18, color: Colors.white),
              label: Text(
                'Auto-Fill ${_checkedPIds.length} Selected Item${_checkedPIds.length == 1 ? '' : 's'}',
                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryColor,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 2,
              ),
            ),
          ],
        ),
      ),
    ];
  }
}

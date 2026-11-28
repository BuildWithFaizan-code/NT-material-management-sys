import 'package:flutter/material.dart';
import '../material_receipt_models.dart';
import '../material_receipt_service.dart';
import 'material_receipt_export_modal_dialog.dart';

class MaterialReceiptPoSelectionModal extends StatefulWidget {
  final MaterialReceiptService service;
  final int? partyCode;
  final void Function(MaterialReceiptPendingPoSummary po, List<MaterialReceiptPendingPoLine> lines) onConfirm;

  const MaterialReceiptPoSelectionModal({
    super.key,
    required this.service,
    this.partyCode,
    required this.onConfirm,
  });

  @override
  State<MaterialReceiptPoSelectionModal> createState() =>
      _MaterialReceiptPoSelectionModalState();
}

class _MaterialReceiptPoSelectionModalState
    extends State<MaterialReceiptPoSelectionModal> {
  final TextEditingController _searchCtrl = TextEditingController();
  List<MaterialReceiptPendingPoSummary> _poList = [];
  bool _isLoading = true;
  String? _errorMessage;
  String _searchQuery = '';

  // Stage 1 vs Stage 2 state
  MaterialReceiptPendingPoSummary? _selectedPo;
  final Set<int> _selectedPIds = {};

  @override
  void initState() {
    super.initState();
    _fetchPendingPos();
  }

  Future<void> _fetchPendingPos() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final list = await widget.service.fetchPendingPos(
        partyCode: widget.partyCode,
        search: _searchQuery.isEmpty ? null : _searchQuery,
      );

      if (mounted) {
        setState(() {
          _poList = list;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  void _onPoSelected(MaterialReceiptPendingPoSummary po) {
    setState(() {
      _selectedPo = po;
      _selectedPIds.clear();
      // Select all lines by default
      for (final line in po.lines) {
        _selectedPIds.add(line.pId);
      }
    });
  }

  void _confirmSelection() {
    if (_selectedPo == null) return;
    final confirmed = _selectedPo!.lines.where((l) => _selectedPIds.contains(l.pId)).toList();
    if (confirmed.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select at least one line item.')),
      );
      return;
    }

    widget.onConfirm(_selectedPo!, confirmed);
    Navigator.of(context).pop();
  }

  void _openExportDialog() {
    final headers = ['PO Number', 'PO Date', 'Supplier', 'Items', 'PO Qty', 'Pending Qty'];
    final exportRows = _poList.map((po) {
      return MaterialReceiptExportRow(
        id: po.poNo,
        primaryCode: po.poNo,
        title: po.poNo,
        subtitle: po.partyName,
        badgeText: 'Pend: ${po.totalPendQty.toStringAsFixed(2)}',
        cells: [
          po.poNo,
          po.formattedDate,
          po.partyName,
          po.totalItems.toString(),
          po.totalPoQty.toStringAsFixed(2),
          po.totalPendQty.toStringAsFixed(2),
        ],
      );
    }).toList();

    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (ctx) => MaterialReceiptExportModalDialog(
        title: 'Export Pending Purchase Orders',
        reportHeading: 'Pending PO List',
        filePrefix: 'Pending_POs',
        headers: headers,
        rows: exportRows,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      child: Container(
        width: 1050,
        height: 680,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFFE2E8F0)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.14),
              blurRadius: 36,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          children: [
            // Header
            _buildModalHeader(),

            // Body: Stage 1 (PO List) or Stage 2 (Item Checklist)
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF2563EB)),
                      ),
                    )
                  : _errorMessage != null
                      ? _buildErrorView()
                      : _selectedPo == null
                          ? _buildPoListStage()
                          : _buildItemChecklistStage(),
            ),

            // Footer
            _buildModalFooter(),
          ],
        ),
      ),
    );
  }

  Widget _buildModalHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
      decoration: const BoxDecoration(
        color: Color(0xFFFAFAFC),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF4F46E5), Color(0xFF6366F1)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF4F46E5).withValues(alpha: 0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: const Icon(Icons.receipt_long_rounded, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _selectedPo == null
                    ? 'Select Purchase Order (Stage 1)'
                    : 'Select Line Items for ${_selectedPo!.poNo} (Stage 2)',
                style: const TextStyle(
                  color: Color(0xFF0F172A),
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                ),
              ),
              Text(
                _selectedPo == null
                    ? 'Orders with pending unfulfilled balance quantities'
                    : 'Check items to import into Material Receipt Note',
                style: const TextStyle(color: Color(0xFF64748B), fontSize: 12, fontWeight: FontWeight.w500),
              ),
            ],
          ),
          const Spacer(),
          if (_selectedPo == null) ...[
            Container(
              width: 260,
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFCBD5E1)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.search_rounded, size: 16, color: Color(0xFF94A3B8)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      onSubmitted: (v) {
                        setState(() => _searchQuery = v);
                        _fetchPendingPos();
                      },
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                      decoration: const InputDecoration(
                        hintText: 'Search PO number...',
                        hintStyle: TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            MaterialReceiptAnimatedExportButton(
              onPressed: _openExportDialog,
              height: 38,
            ),
          ] else ...[
            TextButton.icon(
              onPressed: () => setState(() => _selectedPo = null),
              icon: const Icon(Icons.arrow_back_rounded, size: 16),
              label: const Text('Back to POs'),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF4F46E5),
                backgroundColor: const Color(0xFFEEF2FF),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ],
          const SizedBox(width: 12),
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded, size: 20),
            color: const Color(0xFF94A3B8),
            style: IconButton.styleFrom(
              backgroundColor: const Color(0xFFF1F5F9),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPoListStage() {
    if (_poList.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.search_off_rounded, size: 48, color: Color(0xFF94A3B8)),
            const SizedBox(height: 12),
            const Text(
              'No pending Purchase Orders found.',
              style: TextStyle(color: Color(0xFF64748B), fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        // Column Header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
          color: const Color(0xFFF8FAFC),
          child: const Row(
            children: [
              SizedBox(width: 160, child: Text('PO NUMBER', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF64748B)))),
              SizedBox(width: 110, child: Text('DATE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF64748B)))),
              Expanded(child: Text('SUPPLIER', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF64748B)))),
              SizedBox(width: 80, child: Text('ITEMS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF64748B)))),
              SizedBox(width: 120, child: Text('PO QTY', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF64748B)))),
              SizedBox(width: 120, child: Text('PENDING QTY', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF64748B)))),
              SizedBox(width: 80, child: Text('ACTION', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF64748B)))),
            ],
          ),
        ),
        const Divider(height: 1, color: Color(0xFFE2E8F0)),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            itemCount: _poList.length,
            separatorBuilder: (ctx, idx) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
            itemBuilder: (ctx, idx) {
              final po = _poList[idx];
              return InkWell(
                onTap: () => _onPoSelected(po),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 160,
                        child: Text(
                          po.poNo,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: Color(0xFF4F46E5)),
                        ),
                      ),
                      SizedBox(
                        width: 110,
                        child: Text(po.formattedDate, style: const TextStyle(fontSize: 12, color: Color(0xFF475569))),
                      ),
                      Expanded(
                        child: Text(
                          po.partyName,
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      SizedBox(
                        width: 80,
                        child: Text('${po.totalItems}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                      ),
                      SizedBox(
                        width: 120,
                        child: Text(po.totalPoQty.toStringAsFixed(2), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                      ),
                      SizedBox(
                        width: 120,
                        child: Text(
                          po.totalPendQty.toStringAsFixed(2),
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF059669)),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEEF2FF),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFFC7D2FE)),
                        ),
                        child: const Text(
                          'DRILLDOWN',
                          style: TextStyle(color: Color(0xFF4F46E5), fontSize: 10, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildItemChecklistStage() {
    final lines = _selectedPo!.lines;

    return Column(
      children: [
        // Summary sub-header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
          color: const Color(0xFFEEF2FF),
          child: Row(
            children: [
              Text(
                'PO: ${_selectedPo!.poNo} (${_selectedPo!.partyName})',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: Color(0xFF312E81)),
              ),
              const Spacer(),
              TextButton(
                onPressed: () {
                  setState(() {
                    if (_selectedPIds.length == lines.length) {
                      _selectedPIds.clear();
                    } else {
                      _selectedPIds.clear();
                      for (final l in lines) {
                        _selectedPIds.add(l.pId);
                      }
                    }
                  });
                },
                child: Text(
                  _selectedPIds.length == lines.length ? 'Deselect All' : 'Select All',
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF4F46E5)),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: Color(0xFFE2E8F0)),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            itemCount: lines.length,
            separatorBuilder: (ctx, idx) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
            itemBuilder: (ctx, idx) {
              final line = lines[idx];
              final isChecked = _selectedPIds.contains(line.pId);

              return CheckboxListTile(
                value: isChecked,
                onChanged: (val) {
                  setState(() {
                    if (val == true) {
                      _selectedPIds.add(line.pId);
                    } else {
                      _selectedPIds.remove(line.pId);
                    }
                  });
                },
                activeColor: const Color(0xFF2563EB),
                dense: true,
                title: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(line.itemCode, style: const TextStyle(fontSize: 11, fontFamily: 'monospace', fontWeight: FontWeight.w700)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        line.itemName,
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
                      ),
                    ),
                  ],
                ),
                subtitle: Text(
                  'UOM: ${line.unitName} | Rate: ₹${line.rate.toStringAsFixed(2)} | Ordered: ${line.poQty.toStringAsFixed(2)} | Pending: ${line.pendQty.toStringAsFixed(2)}',
                  style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline_rounded, color: Color(0xFFEF4444), size: 36),
          const SizedBox(height: 10),
          Text(_errorMessage ?? 'Error loading POs.', style: const TextStyle(color: Color(0xFF1E293B))),
          const SizedBox(height: 12),
          ElevatedButton(onPressed: _fetchPendingPos, child: const Text('Retry')),
        ],
      ),
    );
  }

  Widget _buildModalFooter() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      decoration: const BoxDecoration(
        color: Color(0xFFF8FAFC),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
        border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: Row(
        children: [
          if (_selectedPo != null)
            Text(
              '${_selectedPIds.length} of ${_selectedPo!.lines.length} items selected',
              style: const TextStyle(color: Color(0xFF4F46E5), fontSize: 12, fontWeight: FontWeight.w700),
            )
          else
            Text(
              'Showing ${_poList.length} active purchase orders',
              style: const TextStyle(color: Color(0xFF64748B), fontSize: 12, fontWeight: FontWeight.w600),
            ),
          const Spacer(),
          if (_selectedPo != null)
            ElevatedButton(
              onPressed: _confirmSelection,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('Import Selected Items (OK)', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
        ],
      ),
    );
  }
}

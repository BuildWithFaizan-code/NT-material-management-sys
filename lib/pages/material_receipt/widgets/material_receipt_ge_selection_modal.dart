import 'package:flutter/material.dart';
import '../material_receipt_models.dart';
import '../material_receipt_service.dart';
import 'material_receipt_export_modal_dialog.dart';

class MaterialReceiptGeSelectionModal extends StatefulWidget {
  final MaterialReceiptService service;
  final int? partyCode;
  final void Function(MaterialReceiptPendingGeSummary ge, List<MaterialReceiptPendingGeLine> lines) onConfirm;

  const MaterialReceiptGeSelectionModal({
    super.key,
    required this.service,
    this.partyCode,
    required this.onConfirm,
  });

  @override
  State<MaterialReceiptGeSelectionModal> createState() =>
      _MaterialReceiptGeSelectionModalState();
}

class _MaterialReceiptGeSelectionModalState
    extends State<MaterialReceiptGeSelectionModal> {
  final TextEditingController _searchCtrl = TextEditingController();
  List<MaterialReceiptPendingGeSummary> _geList = [];
  bool _isLoading = true;
  String? _errorMessage;
  String _searchQuery = '';

  MaterialReceiptPendingGeSummary? _selectedGe;
  final Set<int> _selectedGIds = {};

  @override
  void initState() {
    super.initState();
    _fetchPendingGes();
  }

  Future<void> _fetchPendingGes() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final list = await widget.service.fetchPendingGateEntries(
        partyCode: widget.partyCode,
        search: _searchQuery.isEmpty ? null : _searchQuery,
      );

      if (mounted) {
        setState(() {
          _geList = list;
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

  void _onGeSelected(MaterialReceiptPendingGeSummary ge) {
    setState(() {
      _selectedGe = ge;
      _selectedGIds.clear();
      for (final line in ge.lines) {
        _selectedGIds.add(line.gId);
      }
    });
  }

  void _confirmSelection() {
    if (_selectedGe == null) return;
    final confirmed = _selectedGe!.lines.where((l) => _selectedGIds.contains(l.gId)).toList();
    if (confirmed.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select at least one line item.')),
      );
      return;
    }

    widget.onConfirm(_selectedGe!, confirmed);
    Navigator.of(context).pop();
  }

  void _openExportDialog() {
    final headers = ['GE Number', 'Date', 'Gate No', 'Supplier', 'Vehicle', 'Items', 'Total Qty'];
    final exportRows = _geList.map((ge) {
      return MaterialReceiptExportRow(
        id: ge.geNo,
        primaryCode: ge.geNo,
        title: ge.geNo,
        subtitle: ge.partyName,
        badgeText: 'Gate #${ge.gateNo}',
        cells: [
          ge.geNo,
          ge.formattedDate,
          ge.gateNo.toString(),
          ge.partyName,
          ge.vehicleNo,
          ge.totalItems.toString(),
          ge.totalQty.toStringAsFixed(2),
        ],
      );
    }).toList();

    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (ctx) => MaterialReceiptExportModalDialog(
        title: 'Export Pending Gate Entries',
        reportHeading: 'Pending GE List',
        filePrefix: 'Pending_GEs',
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
            _buildModalHeader(),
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
                      : _selectedGe == null
                          ? _buildGeListStage()
                          : _buildItemChecklistStage(),
            ),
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
                colors: [Color(0xFF0284C7), Color(0xFF0EA5E9)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0284C7).withValues(alpha: 0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: const Icon(Icons.sensor_door_outlined, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _selectedGe == null
                    ? 'Select Gate Entry (Stage 1)'
                    : 'Select Line Items for ${_selectedGe!.geNo} (Stage 2)',
                style: const TextStyle(
                  color: Color(0xFF0F172A),
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                ),
              ),
              Text(
                _selectedGe == null
                    ? 'Inward physical gate arrivals ready for GRN receipt'
                    : 'Check items to import into Material Receipt Note',
                style: const TextStyle(color: Color(0xFF64748B), fontSize: 12, fontWeight: FontWeight.w500),
              ),
            ],
          ),
          const Spacer(),
          if (_selectedGe == null) ...[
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
                        _fetchPendingGes();
                      },
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                      decoration: const InputDecoration(
                        hintText: 'Search GE number...',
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
              onPressed: () => setState(() => _selectedGe = null),
              icon: const Icon(Icons.arrow_back_rounded, size: 16),
              label: const Text('Back to GEs'),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF0284C7),
                backgroundColor: const Color(0xFFE0F2FE),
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

  Widget _buildGeListStage() {
    if (_geList.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.search_off_rounded, size: 48, color: Color(0xFF94A3B8)),
            const SizedBox(height: 12),
            const Text(
              'No pending Gate Entries found.',
              style: TextStyle(color: Color(0xFF64748B), fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
          color: const Color(0xFFF8FAFC),
          child: const Row(
            children: [
              SizedBox(width: 160, child: Text('GE NUMBER', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF64748B)))),
              SizedBox(width: 110, child: Text('DATE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF64748B)))),
              SizedBox(width: 80, child: Text('GATE #', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF64748B)))),
              Expanded(child: Text('SUPPLIER', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF64748B)))),
              SizedBox(width: 120, child: Text('VEHICLE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF64748B)))),
              SizedBox(width: 80, child: Text('ITEMS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF64748B)))),
              SizedBox(width: 100, child: Text('TOTAL QTY', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF64748B)))),
              SizedBox(width: 80, child: Text('ACTION', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF64748B)))),
            ],
          ),
        ),
        const Divider(height: 1, color: Color(0xFFE2E8F0)),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            itemCount: _geList.length,
            separatorBuilder: (ctx, idx) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
            itemBuilder: (ctx, idx) {
              final ge = _geList[idx];
              return InkWell(
                onTap: () => _onGeSelected(ge),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 160,
                        child: Text(
                          ge.geNo,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: Color(0xFF0284C7)),
                        ),
                      ),
                      SizedBox(
                        width: 110,
                        child: Text(ge.formattedDate, style: const TextStyle(fontSize: 12, color: Color(0xFF475569))),
                      ),
                      SizedBox(
                        width: 80,
                        child: Text('${ge.gateNo}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      ),
                      Expanded(
                        child: Text(
                          ge.partyName,
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      SizedBox(
                        width: 120,
                        child: Text(ge.vehicleNo.isNotEmpty ? ge.vehicleNo : '-', style: const TextStyle(fontSize: 11.5)),
                      ),
                      SizedBox(
                        width: 80,
                        child: Text('${ge.totalItems}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                      ),
                      SizedBox(
                        width: 100,
                        child: Text(
                          ge.totalQty.toStringAsFixed(2),
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF059669)),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE0F2FE),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFFBAE6FD)),
                        ),
                        child: const Text(
                          'DRILLDOWN',
                          style: TextStyle(color: Color(0xFF0284C7), fontSize: 10, fontWeight: FontWeight.w800),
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
    final lines = _selectedGe!.lines;

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
          color: const Color(0xFFE0F2FE),
          child: Row(
            children: [
              Text(
                'Gate Entry: ${_selectedGe!.geNo} | Gate #${_selectedGe!.gateNo} (${_selectedGe!.partyName})',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: Color(0xFF0369A1)),
              ),
              const Spacer(),
              TextButton(
                onPressed: () {
                  setState(() {
                    if (_selectedGIds.length == lines.length) {
                      _selectedGIds.clear();
                    } else {
                      _selectedGIds.clear();
                      for (final l in lines) {
                        _selectedGIds.add(l.gId);
                      }
                    }
                  });
                },
                child: Text(
                  _selectedGIds.length == lines.length ? 'Deselect All' : 'Select All',
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF0284C7)),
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
              final isChecked = _selectedGIds.contains(line.gId);

              return CheckboxListTile(
                value: isChecked,
                onChanged: (val) {
                  setState(() {
                    if (val == true) {
                      _selectedGIds.add(line.gId);
                    } else {
                      _selectedGIds.remove(line.gId);
                    }
                  });
                },
                activeColor: const Color(0xFF0284C7),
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
                  'UOM: ${line.unitName} | Gate Qty: ${line.gateQty.toStringAsFixed(2)} | PO: ${line.poNo.isNotEmpty ? line.poNo : 'N/A'} | Pending: ${line.pendQty.toStringAsFixed(2)}',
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
          Text(_errorMessage ?? 'Error loading Gate Entries.', style: const TextStyle(color: Color(0xFF1E293B))),
          const SizedBox(height: 12),
          ElevatedButton(onPressed: _fetchPendingGes, child: const Text('Retry')),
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
          if (_selectedGe != null)
            Text(
              '${_selectedGIds.length} of ${_selectedGe!.lines.length} items selected',
              style: const TextStyle(color: Color(0xFF0284C7), fontSize: 12, fontWeight: FontWeight.w700),
            )
          else
            Text(
              'Showing ${_geList.length} active Gate Entries',
              style: const TextStyle(color: Color(0xFF64748B), fontSize: 12, fontWeight: FontWeight.w600),
            ),
          const Spacer(),
          if (_selectedGe != null)
            ElevatedButton(
              onPressed: _confirmSelection,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0284C7),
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

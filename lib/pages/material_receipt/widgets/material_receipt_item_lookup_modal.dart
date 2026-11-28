import 'dart:async';
import 'package:flutter/material.dart';
import '../material_receipt_models.dart';
import '../material_receipt_service.dart';
import 'material_receipt_export_modal_dialog.dart';

class MaterialReceiptItemLookupModal extends StatefulWidget {
  final MaterialReceiptService service;
  final ValueChanged<MaterialReceiptItemLookup> onSelect;

  const MaterialReceiptItemLookupModal({
    super.key,
    required this.service,
    required this.onSelect,
  });

  @override
  State<MaterialReceiptItemLookupModal> createState() =>
      _MaterialReceiptItemLookupModalState();
}

class _MaterialReceiptItemLookupModalState
    extends State<MaterialReceiptItemLookupModal> {
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  List<MaterialReceiptItemLookup> _items = [];
  bool _isLoading = true;
  String? _errorMessage;
  String _searchQuery = '';
  String? _hoveredItemCode;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _fetchItems();
    _searchCtrl.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.removeListener(_onSearchChanged);
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) {
        setState(() => _searchQuery = _searchCtrl.text.trim());
        _fetchItems();
      }
    });
  }

  Future<void> _fetchItems() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final list = await widget.service.searchItems(
        query: _searchQuery.isEmpty ? null : _searchQuery,
      );

      if (mounted) {
        setState(() {
          _items = list;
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

  void _openExportDialog() {
    final headers = ['Item Code', 'Item Name', 'UOM', 'HSN', 'MRP', 'Tax Slab', 'Sec Unit', 'Conversion'];
    final exportRows = _items.map((i) {
      return MaterialReceiptExportRow(
        id: i.itemCode,
        primaryCode: i.itemCode,
        title: i.itemName,
        subtitle: 'HSN: ${i.hsn} | UOM: ${i.unitName}',
        badgeText: '₹${i.mrp.toStringAsFixed(2)}',
        cells: [
          i.itemCode,
          i.itemName,
          i.unitName,
          i.hsn,
          i.mrp.toStringAsFixed(2),
          '${i.taxSlab}%',
          i.secUnit,
          i.conversion.toStringAsFixed(2),
        ],
      );
    }).toList();

    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (ctx) => MaterialReceiptExportModalDialog(
        title: 'Export Items Catalog',
        reportHeading: 'Item Master',
        filePrefix: 'Item_Catalog',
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
        width: 1100,
        height: 700,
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
                      : _items.isEmpty
                          ? _buildEmptyState()
                          : _buildItemTable(),
            ),
            _buildFooter(),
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
                colors: [Color(0xFF0D9488), Color(0xFF10B981)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0D9488).withValues(alpha: 0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: const Icon(Icons.widgets_rounded, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 14),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Select Item From Catalog',
                style: TextStyle(
                  color: Color(0xFF0F172A),
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                ),
              ),
              Text(
                'Sourced directly from ITEMMST joined with UNITMST & TAX_SLAB_MST',
                style: TextStyle(
                  color: Color(0xFF64748B),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const Spacer(),
          // Search Box
          Container(
            width: 290,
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
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                    decoration: const InputDecoration(
                      hintText: 'Search code or item name...',
                      hintStyle: TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
                if (_searchCtrl.text.isNotEmpty)
                  GestureDetector(
                    onTap: () => _searchCtrl.clear(),
                    child: const Icon(Icons.close_rounded, size: 14, color: Color(0xFF94A3B8)),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          MaterialReceiptAnimatedExportButton(
            onPressed: _openExportDialog,
            height: 38,
          ),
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

  Widget _buildItemTable() {
    return Column(
      children: [
        // Column header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          color: const Color(0xFFF8FAFC),
          child: const Row(
            children: [
              SizedBox(width: 140, child: Text('ITEM CODE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF64748B)))),
              Expanded(flex: 3, child: Text('DESCRIPTION', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF64748B)))),
              SizedBox(width: 70, child: Text('UOM', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF64748B)))),
              SizedBox(width: 90, child: Text('HSN', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF64748B)))),
              SizedBox(width: 80, child: Text('TAX SLAB', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF64748B)))),
              SizedBox(width: 90, child: Text('SEC UOM', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF64748B)))),
              SizedBox(width: 70, child: Text('ACTION', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF64748B)))),
            ],
          ),
        ),
        const Divider(height: 1, color: Color(0xFFE2E8F0)),
        Expanded(
          child: Scrollbar(
            controller: _scrollCtrl,
            thumbVisibility: true,
            child: ListView.separated(
              controller: _scrollCtrl,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              itemCount: _items.length,
              separatorBuilder: (ctx, idx) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
              itemBuilder: (ctx, idx) {
                final itm = _items[idx];
                final isHovered = _hoveredItemCode == itm.itemCode;

                return MouseRegion(
                  onEnter: (_) => setState(() => _hoveredItemCode = itm.itemCode),
                  onExit: (_) => setState(() => _hoveredItemCode = null),
                  child: InkWell(
                    onTap: () {
                      widget.onSelect(itm);
                      Navigator.of(context).pop();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        color: isHovered ? const Color(0xFFF0FDF4) : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          // Item Code
                          SizedBox(
                            width: 140,
                            child: Text(
                              itm.itemCode,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontFamily: 'monospace',
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0F172A),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          // Name
                          Expanded(
                            flex: 3,
                            child: Text(
                              itm.itemName,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ),
                          // Primary UOM
                          SizedBox(
                            width: 70,
                            child: Text(
                              itm.unitName,
                              style: const TextStyle(fontSize: 11.5, color: Color(0xFF475569)),
                            ),
                          ),
                          // HSN
                          SizedBox(
                            width: 90,
                            child: Text(
                              itm.hsn.isNotEmpty ? itm.hsn : '-',
                              style: const TextStyle(fontSize: 11.5, color: Color(0xFF475569)),
                            ),
                          ),
                          // Tax Slab
                          SizedBox(
                            width: 80,
                            child: Text(
                              '${itm.taxSlab.toStringAsFixed(1)}%',
                              style: const TextStyle(fontSize: 11.5, color: Color(0xFF059669), fontWeight: FontWeight.w700),
                            ),
                          ),
                          // Sec UOM & Conv
                          SizedBox(
                            width: 90,
                            child: Text(
                              itm.secUnit.isNotEmpty ? '${itm.secUnit} (1:${itm.conversion.toStringAsFixed(0)})' : '-',
                              style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                            ),
                          ),
                          // Action Button
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFECFDF5),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const Color(0xFFA7F3D0)),
                            ),
                            child: const Text(
                              'CHOOSE',
                              style: TextStyle(
                                color: Color(0xFF059669),
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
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
      ],
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.inventory_2_outlined, size: 44, color: Color(0xFF94A3B8)),
          const SizedBox(height: 10),
          Text(
            'No catalog items found matching "$_searchQuery"',
            style: const TextStyle(color: Color(0xFF64748B), fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline_rounded, color: Color(0xFFEF4444), size: 36),
          const SizedBox(height: 10),
          Text(
            _errorMessage ?? 'Error loading catalog items.',
            style: const TextStyle(color: Color(0xFF1E293B), fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: _fetchItems,
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildFooter() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      decoration: const BoxDecoration(
        color: Color(0xFFF8FAFC),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
        border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: Row(
        children: [
          Text(
            'Showing ${_items.length} items from catalog',
            style: const TextStyle(color: Color(0xFF64748B), fontSize: 11.5, fontWeight: FontWeight.w600),
          ),
          const Spacer(),
          const Text(
            'Click an item row to auto-populate into receipt grid',
            style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11, fontStyle: FontStyle.italic),
          ),
        ],
      ),
    );
  }
}

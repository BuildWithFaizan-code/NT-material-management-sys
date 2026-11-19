import 'dart:async';
import 'package:flutter/material.dart';
import '../../../design/app_colors.dart';
import '../gate_entry_models.dart';
import '../gate_entry_service.dart';
import 'gate_entry_export_modal_dialog.dart';

/// Item Catalog Selection Modal styled 100% after Group Master Show Record table
/// with integrated 100% Project Master Export Module.
class GateEntryItemLookupModal extends StatefulWidget {
  final GateEntryService service;
  final String? selectedItemCode;
  final ValueChanged<GateEntryItemCatalog> onSelect;

  const GateEntryItemLookupModal({
    super.key,
    required this.service,
    this.selectedItemCode,
    required this.onSelect,
  });

  @override
  State<GateEntryItemLookupModal> createState() => _GateEntryItemLookupModalState();
}

class _GateEntryItemLookupModalState extends State<GateEntryItemLookupModal> {
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  List<GateEntryItemCatalog> _items = [];
  bool _isLoading = true;
  String? _errorMessage;
  String _selectedAlphabet = 'ALL';
  String _searchQuery = '';
  String? _hoveredCode;
  Timer? _debounce;

  static const List<String> _alphabets = [
    'ALL', 'A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K', 'L', 'M',
    'N', 'O', 'P', 'Q', 'R', 'S', 'T', 'U', 'V', 'W', 'X', 'Y', 'Z', '#'
  ];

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
      final list = await widget.service.fetchItems(
        search: _searchQuery.isEmpty ? null : _searchQuery,
        limit: 150,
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
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  List<GateEntryItemCatalog> get _displayedItems {
    if (_selectedAlphabet == 'ALL') return _items;
    if (_selectedAlphabet == '#') {
      return _items.where((i) {
        final name = i.itemName.trim();
        return name.isEmpty || !RegExp(r'^[A-Za-z]').hasMatch(name);
      }).toList();
    }
    return _items
        .where((i) => i.itemName.trim().toUpperCase().startsWith(_selectedAlphabet))
        .toList();
  }

  void _openExportModal() {
    final list = _displayedItems;
    showDialog(
      context: context,
      builder: (_) => GateEntryExportModalDialog(
        title: 'Export Item Catalog',
        reportHeading: 'NT-MMS GATE ENTRY — ITEM CATALOG EXPORT',
        filePrefix: 'GateEntry_Items',
        headers: const ['Item Code', 'Item Name', 'UQC', 'HSN Code'],
        rows: list
            .map(
              (item) => GateEntryExportRow(
                id: item.itemCode,
                primaryCode: item.itemCode,
                title: item.itemName,
                subtitle: 'HSN: ${item.hsnCode}',
                badgeText: item.unitName.isEmpty ? '-' : item.unitName,
                cells: [item.itemCode, item.itemName, item.unitName, item.hsnCode],
              ),
            )
            .toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final displayed = _displayedItems;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      child: Container(
        width: 960,
        height: 640,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 30,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Column(
            children: [
              // Group Master Header
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
                decoration: const BoxDecoration(
                  color: Color(0xFFF8FAFC),
                  border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: AppColors.secondaryColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(Icons.inventory_2_rounded, color: AppColors.secondaryColor, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Select Inventory Item',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Active non-blocked items with valid HSN & UQC • ${displayed.length} items loaded',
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

              // Search & A-Z Pill Bar
              Container(
                padding: const EdgeInsets.fromLTRB(22, 14, 22, 10),
                color: Colors.white,
                child: Column(
                  children: [
                    SizedBox(
                      height: 40,
                      child: TextField(
                        controller: _searchCtrl,
                        autofocus: true,
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.search_rounded, size: 18, color: Color(0xFF64748B)),
                          hintText: 'Search by Item Code or Item Name...',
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
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 16, color: Color(0xFF64748B)),
                                  onPressed: () => _searchCtrl.clear(),
                                )
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 28,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _alphabets.length,
                        separatorBuilder: (ctx, idx) => const SizedBox(width: 4),
                        itemBuilder: (_, i) {
                          final alpha = _alphabets[i];
                          final active = _selectedAlphabet == alpha;
                          return InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => setState(() => _selectedAlphabet = alpha),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 140),
                              padding: const EdgeInsets.symmetric(horizontal: 9),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: active ? AppColors.primaryColor : const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                alpha,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: active ? Colors.white : const Color(0xFF475569),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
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
                      width: 165,
                      child: Text(
                        'ITEM CODE',
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)),
                      ),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      flex: 4,
                      child: Text(
                        'ITEM NAME',
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)),
                      ),
                    ),
                    SizedBox(width: 10),
                    SizedBox(
                      width: 100,
                      child: Text(
                        'HSN',
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)),
                      ),
                    ),
                    SizedBox(width: 10),
                    SizedBox(
                      width: 85,
                      child: Center(
                        child: Text(
                          'UQC',
                          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)),
                        ),
                      ),
                    ),
                    SizedBox(width: 10),
                    SizedBox(
                      width: 72,
                      child: Center(
                        child: Text(
                          'ACTION',
                          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Rows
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
                          ? Center(
                              child: Text(_errorMessage!, style: const TextStyle(color: AppColors.error, fontSize: 13)),
                            )
                          : displayed.isEmpty
                              ? const Center(
                                  child: Text(
                                    'No matching items found.',
                                    style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                                  ),
                                )
                              : Scrollbar(
                                  controller: _scrollCtrl,
                                  thumbVisibility: true,
                                  child: ListView.separated(
                                    controller: _scrollCtrl,
                                    padding: const EdgeInsets.all(6),
                                    itemCount: displayed.length,
                                    separatorBuilder: (ctx, idx) => const SizedBox(height: 4),
                                    itemBuilder: (context, idx) {
                                      final item = displayed[idx];
                                      final isSelected = item.itemCode == widget.selectedItemCode;
                                      final isHovered = item.itemCode == _hoveredCode;

                                      return MouseRegion(
                                        cursor: SystemMouseCursors.click,
                                        onEnter: (_) => setState(() => _hoveredCode = item.itemCode),
                                        onExit: (_) => setState(() => _hoveredCode = null),
                                        child: GestureDetector(
                                          onTap: () {
                                            widget.onSelect(item);
                                            Navigator.of(context).pop();
                                          },
                                          child: AnimatedContainer(
                                            duration: const Duration(milliseconds: 140),
                                            height: 40,
                                            padding: const EdgeInsets.symmetric(horizontal: 10),
                                            decoration: BoxDecoration(
                                              color: isSelected
                                                  ? AppColors.secondaryColor.withValues(alpha: 0.08)
                                                  : (isHovered ? const Color(0xFFF0FDF4) : Colors.white),
                                              borderRadius: BorderRadius.circular(10),
                                              border: Border.all(
                                                color: isSelected
                                                    ? AppColors.secondaryColor
                                                    : (isHovered ? const Color(0xFF16A34A) : const Color(0xFFE2E8F0)),
                                              ),
                                            ),
                                            child: Row(
                                              children: [
                                                SizedBox(
                                                  width: 165,
                                                  child: Text(
                                                    item.itemCode,
                                                    style: const TextStyle(
                                                      fontSize: 11.5,
                                                      fontWeight: FontWeight.w800,
                                                      color: AppColors.secondaryColor,
                                                    ),
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ),
                                                const SizedBox(width: 10),
                                                Expanded(
                                                  flex: 4,
                                                  child: Text(
                                                    item.itemName,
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
                                                  width: 100,
                                                  child: Text(
                                                    item.hsnCode,
                                                    style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                                  ),
                                                ),
                                                const SizedBox(width: 10),
                                                SizedBox(
                                                  width: 85,
                                                  child: Center(
                                                    child: Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                                      decoration: BoxDecoration(
                                                        color: const Color(0xFFEFF6FF),
                                                        borderRadius: BorderRadius.circular(6),
                                                      ),
                                                      child: Text(
                                                        item.unitName.isEmpty ? '-' : item.unitName,
                                                        style: const TextStyle(
                                                          fontSize: 10.5,
                                                          fontWeight: FontWeight.w700,
                                                          color: Color(0xFF1D4ED8),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 10),
                                                SizedBox(
                                                  width: 72,
                                                  child: Center(
                                                    child: Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                      decoration: BoxDecoration(
                                                        color: isHovered || isSelected
                                                            ? AppColors.primaryColor
                                                            : const Color(0xFFF1F5F9),
                                                        borderRadius: BorderRadius.circular(8),
                                                      ),
                                                      child: Text(
                                                        'Select',
                                                        style: TextStyle(
                                                          fontSize: 10.5,
                                                          fontWeight: FontWeight.w700,
                                                          color: isHovered || isSelected
                                                              ? Colors.white
                                                              : const Color(0xFF334155),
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
            ],
          ),
        ),
      ),
    );
  }
}

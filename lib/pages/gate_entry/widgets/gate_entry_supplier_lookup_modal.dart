import 'dart:async';
import 'package:flutter/material.dart';
import '../../../design/app_colors.dart';
import '../gate_entry_models.dart';
import '../gate_entry_service.dart';
import 'gate_entry_export_modal_dialog.dart';

/// Supplier Selection Modal (***) styled 100% after Group Master Show Record table
/// with integrated 100% Project Master Export Module.
class GateEntrySupplierLookupModal extends StatefulWidget {
  final GateEntryService service;
  final int? selectedPartyCode;
  final ValueChanged<GateEntrySupplier> onSelect;

  const GateEntrySupplierLookupModal({
    super.key,
    required this.service,
    this.selectedPartyCode,
    required this.onSelect,
  });

  @override
  State<GateEntrySupplierLookupModal> createState() => _GateEntrySupplierLookupModalState();
}

class _GateEntrySupplierLookupModalState extends State<GateEntrySupplierLookupModal> {
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  List<GateEntrySupplier> _suppliers = [];
  int _totalCount = 0;
  bool _isLoading = true;
  String? _errorMessage;
  String _selectedAlphabet = 'ALL';
  String _searchQuery = '';
  int? _hoveredCode;
  Timer? _debounce;

  static const List<String> _alphabets = [
    'ALL', 'A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K', 'L', 'M',
    'N', 'O', 'P', 'Q', 'R', 'S', 'T', 'U', 'V', 'W', 'X', 'Y', 'Z', '#'
  ];

  @override
  void initState() {
    super.initState();
    _fetchSuppliers();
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
        _fetchSuppliers();
      }
    });
  }

  Future<void> _fetchSuppliers() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final res = await widget.service.fetchSuppliers(
        search: _searchQuery.isEmpty ? null : _searchQuery,
        page: 1,
        pageSize: 150,
      );
      if (mounted) {
        setState(() {
          _suppliers = res.suppliers;
          _totalCount = res.totalCount;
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

  List<GateEntrySupplier> get _displayedSuppliers {
    if (_selectedAlphabet == 'ALL') return _suppliers;
    if (_selectedAlphabet == '#') {
      return _suppliers.where((s) {
        final name = s.partyName.trim();
        return name.isEmpty || !RegExp(r'^[A-Za-z]').hasMatch(name);
      }).toList();
    }
    return _suppliers
        .where((s) => s.partyName.trim().toUpperCase().startsWith(_selectedAlphabet))
        .toList();
  }

  void _openExportModal() {
    final list = _displayedSuppliers;
    showDialog(
      context: context,
      builder: (_) => GateEntryExportModalDialog(
        title: 'Export Supplier Master List',
        reportHeading: 'NT-MMS GATE ENTRY — SUPPLIER SELECTION EXPORT',
        filePrefix: 'GateEntry_Suppliers',
        headers: const ['Party Code', 'Supplier Name', 'GSTIN', 'State', 'Address'],
        rows: list
            .map(
              (s) => GateEntryExportRow(
                id: '${s.partyCode}',
                primaryCode: '#${s.partyCode}',
                title: s.partyName,
                subtitle: s.address.isEmpty ? s.groupName : s.address,
                badgeText: s.gstin.isEmpty ? 'NO GSTIN' : s.gstin,
                cells: [
                  '${s.partyCode}',
                  s.partyName,
                  s.gstin,
                  s.state,
                  s.address,
                ],
              ),
            )
            .toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final displayed = _displayedSuppliers;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 36, vertical: 24),
      child: Container(
        width: 1020,
        height: 660,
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
              // Group Master Style Modal Header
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
                        color: AppColors.primaryColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(Icons.business_rounded, color: AppColors.primaryColor, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Select Supplier / Party',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Active Balance Sheet Creditors & Debtors • Showing ${displayed.length} of $_totalCount suppliers',
                            style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    GateEntryAnimatedExportButton(
                      height: 36,
                      onPressed: _openExportModal,
                    ),
                    const SizedBox(width: 10),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
                      splashRadius: 18,
                    ),
                  ],
                ),
              ),

              // Search Bar + A-Z Filter Pills (Group Master Show Record UI)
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
                          hintText: 'Search by Supplier Name, GSTIN, Address, or Party Code...',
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

              // Group Master Table Header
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
                      width: 70,
                      child: Text(
                        'CODE',
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)),
                      ),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      flex: 3,
                      child: Text(
                        'SUPPLIER NAME',
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)),
                      ),
                    ),
                    SizedBox(width: 10),
                    SizedBox(
                      width: 150,
                      child: Text(
                        'GSTIN',
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)),
                      ),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      flex: 3,
                      child: Text(
                        'REGISTERED ADDRESS',
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)),
                      ),
                    ),
                    SizedBox(width: 8),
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

              // Body Rows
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
                              child: Text(
                                _errorMessage!,
                                style: const TextStyle(color: AppColors.error, fontSize: 13),
                              ),
                            )
                          : displayed.isEmpty
                              ? const Center(
                                  child: Text(
                                    'No matching suppliers found.',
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
                                      final s = displayed[idx];
                                      final isSelected = s.partyCode == widget.selectedPartyCode;
                                      final isHovered = s.partyCode == _hoveredCode;

                                      return MouseRegion(
                                        cursor: SystemMouseCursors.click,
                                        onEnter: (_) => setState(() => _hoveredCode = s.partyCode),
                                        onExit: (_) => setState(() => _hoveredCode = null),
                                        child: GestureDetector(
                                          onTap: () {
                                            widget.onSelect(s);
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
                                                  width: 70,
                                                  child: Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                    decoration: BoxDecoration(
                                                      color: const Color(0xFF6366F1).withValues(alpha: 0.1),
                                                      borderRadius: BorderRadius.circular(6),
                                                    ),
                                                    alignment: Alignment.center,
                                                    child: Text(
                                                      '#${s.partyCode}',
                                                      style: const TextStyle(
                                                        fontSize: 11,
                                                        fontWeight: FontWeight.w800,
                                                        color: Color(0xFF6366F1),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 10),
                                                Expanded(
                                                  flex: 3,
                                                  child: Text(
                                                    s.partyName,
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
                                                  width: 150,
                                                  child: Text(
                                                    s.gstin.isEmpty ? '-' : s.gstin,
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.w600,
                                                      color: s.gstin.isEmpty
                                                          ? const Color(0xFF94A3B8)
                                                          : const Color(0xFF0C3B2E),
                                                    ),
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ),
                                                const SizedBox(width: 10),
                                                Expanded(
                                                  flex: 3,
                                                  child: Tooltip(
                                                    message: s.address,
                                                    child: Text(
                                                      s.address.isEmpty ? '-' : s.address,
                                                      style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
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
                                                        isSelected ? 'Selected' : 'Select',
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

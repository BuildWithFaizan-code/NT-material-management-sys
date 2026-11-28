import 'dart:async';
import 'package:flutter/material.dart';
import '../material_receipt_models.dart';
import '../material_receipt_service.dart';
import 'material_receipt_export_modal_dialog.dart';

class MaterialReceiptSupplierLookupModal extends StatefulWidget {
  final MaterialReceiptService service;
  final int? selectedPartyCode;
  final ValueChanged<MaterialReceiptPartyLookup> onSelect;

  const MaterialReceiptSupplierLookupModal({
    super.key,
    required this.service,
    this.selectedPartyCode,
    required this.onSelect,
  });

  @override
  State<MaterialReceiptSupplierLookupModal> createState() =>
      _MaterialReceiptSupplierLookupModalState();
}

class _MaterialReceiptSupplierLookupModalState
    extends State<MaterialReceiptSupplierLookupModal> {
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  List<MaterialReceiptPartyLookup> _parties = [];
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
    _fetchParties();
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
        _fetchParties();
      }
    });
  }

  Future<void> _fetchParties() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final list = await widget.service.searchParties(
        query: _searchQuery.isEmpty ? null : _searchQuery,
      );

      if (mounted) {
        setState(() {
          _parties = list;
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

  List<MaterialReceiptPartyLookup> get _filteredParties {
    if (_selectedAlphabet == 'ALL') return _parties;
    if (_selectedAlphabet == '#') {
      return _parties.where((p) {
        final f = p.partyName.trim();
        return f.isEmpty || RegExp(r'^[0-9]').hasMatch(f);
      }).toList();
    }
    return _parties.where((p) {
      return p.partyName.trim().toUpperCase().startsWith(_selectedAlphabet);
    }).toList();
  }

  void _openExportDialog() {
    final displayList = _filteredParties;
    final headers = ['Code', 'Supplier Name', 'GSTIN', 'State', 'Address', 'Agent'];
    final exportRows = displayList.map((p) {
      return MaterialReceiptExportRow(
        id: p.partyCode.toString(),
        primaryCode: p.partyCode.toString(),
        title: p.partyName,
        subtitle: p.address,
        badgeText: p.gstin,
        cells: [
          p.partyCode.toString(),
          p.partyName,
          p.gstin,
          p.state,
          p.address,
          p.agentName,
        ],
      );
    }).toList();

    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (ctx) => MaterialReceiptExportModalDialog(
        title: 'Export Suppliers',
        reportHeading: 'Suppliers Catalog',
        filePrefix: 'Suppliers',
        headers: headers,
        rows: exportRows,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _filteredParties;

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
            // Modal Header
            _buildModalHeader(),

            // Alphabet Filter Strip (Group Master Parity)
            _buildAlphabetStrip(),

            // Table Content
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
                      : list.isEmpty
                          ? _buildEmptyState()
                          : _buildSupplierTable(list),
            ),

            // Footer Status Strip
            _buildFooter(list.length),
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
                colors: [Color(0xFF2563EB), Color(0xFF3B82F6)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF2563EB).withValues(alpha: 0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: const Icon(Icons.people_alt_rounded, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 14),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Select Supplier / Party',
                style: TextStyle(
                  color: Color(0xFF0F172A),
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                ),
              ),
              Text(
                'Search Data from Partymst, Groupmst & Brokermst',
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
            width: 280,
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
                      hintText: 'Search by party name or GSTIN...',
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
          // Export Button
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

  Widget _buildAlphabetStrip() {
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _alphabets.length,
        separatorBuilder: (ctx, idx) => const SizedBox(width: 4),
        itemBuilder: (ctx, idx) {
          final letter = _alphabets[idx];
          final isSelected = _selectedAlphabet == letter;
          return Center(
            child: InkWell(
              onTap: () => setState(() => _selectedAlphabet = letter),
              borderRadius: BorderRadius.circular(6),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFF2563EB) : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  letter,
                  style: TextStyle(
                    color: isSelected ? Colors.white : const Color(0xFF64748B),
                    fontSize: 11.5,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSupplierTable(List<MaterialReceiptPartyLookup> list) {
    return Scrollbar(
      controller: _scrollCtrl,
      thumbVisibility: true,
      child: ListView.separated(
        controller: _scrollCtrl,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: list.length,
        separatorBuilder: (ctx, idx) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
        itemBuilder: (ctx, idx) {
          final p = list[idx];
          final isSelected = widget.selectedPartyCode == p.partyCode;
          final isHovered = _hoveredCode == p.partyCode;

          return MouseRegion(
            onEnter: (_) => setState(() => _hoveredCode = p.partyCode),
            onExit: (_) => setState(() => _hoveredCode = null),
            child: InkWell(
              onTap: () {
                widget.onSelect(p);
                Navigator.of(context).pop();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected
                      ? const Color(0xFFEFF6FF)
                      : isHovered
                          ? const Color(0xFFF8FAFC)
                          : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    // Code Badge
                    Container(
                      width: 56,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        p.partyCode.toString(),
                        style: const TextStyle(
                          color: Color(0xFF0F172A),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),

                    // Party Name
                    Expanded(
                      flex: 4,
                      child: Text(
                        p.partyName,
                        style: TextStyle(
                          color: const Color(0xFF0F172A),
                          fontSize: 12.5,
                          fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                    ),

                    // GSTIN
                    Expanded(
                      flex: 2,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        child: Text(
                          p.gstin.isNotEmpty ? p.gstin : '-',
                          style: const TextStyle(
                            color: Color(0xFF475569),
                            fontSize: 11.5,
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),

                    // State / City
                    Expanded(
                      flex: 1,
                      child: Text(
                        p.state.isNotEmpty ? 'State: ${p.state}' : '-',
                        style: const TextStyle(color: Color(0xFF64748B), fontSize: 11.5),
                      ),
                    ),

                    // Agent / Broker
                    Expanded(
                      flex: 2,
                      child: Text(
                        p.agentName.isNotEmpty ? p.agentName : '-',
                        style: const TextStyle(color: Color(0xFF64748B), fontSize: 11.5),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),

                    // Select Button
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isSelected ? const Color(0xFF2563EB) : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        isSelected ? 'SELECTED' : 'SELECT',
                        style: TextStyle(
                          color: isSelected ? Colors.white : const Color(0xFF2563EB),
                          fontSize: 10.5,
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
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.people_outline_rounded, size: 44, color: Color(0xFF94A3B8)),
          const SizedBox(height: 10),
          Text(
            'No parties found matching "$_searchQuery"',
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
            _errorMessage ?? 'Error loading suppliers.',
            style: const TextStyle(color: Color(0xFF1E293B), fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: _fetchParties,
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildFooter(int showingCount) {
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
            'Showing $showingCount suppliers',
            style: const TextStyle(color: Color(0xFF64748B), fontSize: 11.5, fontWeight: FontWeight.w600),
          ),
          const Spacer(),
          const Text(
            'Double click or click SELECT to bind supplier',
            style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11, fontStyle: FontStyle.italic),
          ),
        ],
      ),
    );
  }
}

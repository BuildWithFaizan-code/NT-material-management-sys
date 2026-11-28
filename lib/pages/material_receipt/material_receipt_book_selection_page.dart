import 'package:flutter/material.dart';
import 'material_receipt_models.dart';
import 'material_receipt_page.dart';
import 'material_receipt_service.dart';

class MaterialReceiptBookSelectionPage extends StatefulWidget {
  const MaterialReceiptBookSelectionPage({super.key});

  @override
  State<MaterialReceiptBookSelectionPage> createState() => _MaterialReceiptBookSelectionPageState();
}

class _MaterialReceiptBookSelectionPageState extends State<MaterialReceiptBookSelectionPage> {
  final MaterialReceiptService _service = MaterialReceiptService();
  List<MaterialReceiptBook> _books = [];
  bool _isLoading = true;
  String? _errorMessage;
  String _searchQuery = '';
  MaterialReceiptBook? _activeBook;

  @override
  void initState() {
    super.initState();
    _loadBooks();
  }

  Future<void> _loadBooks() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final list = await _service.fetchBooks();
      if (mounted) {
        setState(() {
          _books = list;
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

  List<MaterialReceiptBook> get _filteredBooks {
    if (_searchQuery.trim().isEmpty) return _books;
    final q = _searchQuery.trim().toLowerCase();
    return _books.where((b) {
      return b.bookName.toLowerCase().contains(q) ||
          b.bookCode.toLowerCase().contains(q) ||
          b.description.toLowerCase().contains(q);
    }).toList();
  }

  void _onBookSelected(MaterialReceiptBook book) {
    if (!book.isEnabled) {
      // Under Development feedback
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF1E293B),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          content: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.lock_clock_rounded, color: Color(0xFFEF4444), size: 16),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '${book.bookName} is currently under development.',
                  style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    setState(() {
      _activeBook = book;
    });
  }

  @override
  Widget build(BuildContext context) {
    // If a book is active (e.g. Row Material), render that book's full page!
    if (_activeBook != null) {
      return MaterialReceiptPage(
        bookName: _activeBook!.bookName,
        onBackToBooks: () => setState(() => _activeBook = null),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Top Header Section (Matching Project Master Header Standard) ──
              _buildHeader(),
              const SizedBox(height: 20),

              // ── Search & Filter Strip ───────────────────────────────────────
              _buildSearchBar(),
              const SizedBox(height: 20),

              // ── Card Grid ───────────────────────────────────────────────────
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
                        : _buildBooksGrid(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF2563EB), Color(0xFF3B82F6), Color(0xFF06B6D4)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF2563EB).withValues(alpha: 0.35),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Icon(
              Icons.inventory_2_rounded,
              color: Colors.white,
              size: 26,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Text(
                      'Material Receipt Books',
                      style: TextStyle(
                        color: Color(0xFF0F172A),
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFBFDBFE)),
                      ),
                      child: Text(
                        '${_books.length} Books',
                        style: const TextStyle(
                          color: Color(0xFF1D4ED8),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                const Text(
                  'Select a designated inward material receipt book to record transactions, PO linkages, and stock registers.',
                  style: TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: _loadBooks,
            icon: const Icon(Icons.refresh_rounded, color: Color(0xFF64748B), size: 20),
            tooltip: 'Refresh Books',
            style: IconButton.styleFrom(
              backgroundColor: const Color(0xFFF1F5F9),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.search_rounded, size: 18, color: Color(0xFF94A3B8)),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              onChanged: (val) => setState(() => _searchQuery = val),
              style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A), fontWeight: FontWeight.w600),
              decoration: const InputDecoration(
                hintText: 'Search material receipt books by name or prefix...',
                hintStyle: TextStyle(fontSize: 13, color: Color(0xFF94A3B8), fontWeight: FontWeight.w500),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          if (_searchQuery.isNotEmpty)
            GestureDetector(
              onTap: () => setState(() => _searchQuery = ''),
              child: const Icon(Icons.close_rounded, size: 16, color: Color(0xFF94A3B8)),
            ),
        ],
      ),
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFFECACA)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, color: Color(0xFFEF4444), size: 40),
            const SizedBox(height: 12),
            Text(
              _errorMessage ?? 'Failed to load books.',
              style: const TextStyle(color: Color(0xFF1E293B), fontWeight: FontWeight.w600, fontSize: 13),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _loadBooks,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Try Again'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBooksGrid() {
    final books = _filteredBooks;
    if (books.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.search_off_rounded, size: 48, color: Color(0xFF94A3B8)),
            const SizedBox(height: 12),
            Text(
              'No books found matching "$_searchQuery"',
              style: const TextStyle(fontSize: 14, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth > 1200
            ? 3
            : constraints.maxWidth > 768
                ? 2
                : 1;

        return GridView.builder(
          physics: const BouncingScrollPhysics(),
          itemCount: books.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            mainAxisExtent: 180,
          ),
          itemBuilder: (ctx, index) {
            final book = books[index];
            return _MaterialReceiptBookCard(
              book: book,
              onTap: () => _onBookSelected(book),
            );
          },
        );
      },
    );
  }
}

// ============================================================================
// Book Grid Card (100% Matching Project Master Unique Card UI & Hover State)
// ============================================================================
class _MaterialReceiptBookCard extends StatefulWidget {
  final MaterialReceiptBook book;
  final VoidCallback onTap;

  const _MaterialReceiptBookCard({
    required this.book,
    required this.onTap,
  });

  @override
  State<_MaterialReceiptBookCard> createState() => _MaterialReceiptBookCardState();
}

class _MaterialReceiptBookCardState extends State<_MaterialReceiptBookCard>
    with SingleTickerProviderStateMixin {
  bool _isHovered = false;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _pulseAnimation = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    if (!widget.book.isEnabled) {
      _pulseController.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEnabled = widget.book.isEnabled;

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      cursor: isEnabled ? SystemMouseCursors.click : SystemMouseCursors.forbidden,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          transform: Matrix4.translationValues(0, _isHovered ? -5.0 : 0.0, 0),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: _isHovered ? Colors.white : const Color(0xFFFAFAFC),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: _isHovered
                  ? (isEnabled ? const Color(0xFF2563EB) : const Color(0xFFEF4444))
                  : const Color(0xFFE2E8F0),
              width: _isHovered ? 1.8 : 1.2,
            ),
            boxShadow: _isHovered
                ? [
                    BoxShadow(
                      color: (isEnabled ? const Color(0xFF2563EB) : const Color(0xFFEF4444))
                          .withValues(alpha: 0.16),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.02),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Top row: Emblem + Badge
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildBookEmblem(widget.book),
                  const Spacer(),
                  _buildStatusBadge(widget.book),
                ],
              ),

              // Title and Description
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Text(
                        widget.book.bookName,
                        style: TextStyle(
                          color: isEnabled ? const Color(0xFF0F172A) : const Color(0xFF475569),
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          widget.book.prefix,
                          style: const TextStyle(
                            color: Color(0xFF475569),
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    widget.book.description,
                    style: const TextStyle(
                      color: Color(0xFF64748B),
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      height: 1.35,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),

              // Bottom action hint
              Row(
                children: [
                  Text(
                    isEnabled ? 'Click to open register' : 'Feature locked',
                    style: TextStyle(
                      color: isEnabled ? const Color(0xFF2563EB) : const Color(0xFF94A3B8),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    isEnabled ? Icons.arrow_forward_rounded : Icons.lock_outline_rounded,
                    size: 15,
                    color: isEnabled ? const Color(0xFF2563EB) : const Color(0xFF94A3B8),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBookEmblem(MaterialReceiptBook book) {
    List<Color> gradientColors;
    Color shadowColor;

    if (book.isEnabled) {
      gradientColors = const [Color(0xFF2563EB), Color(0xFF3B82F6), Color(0xFF06B6D4)];
      shadowColor = const Color(0xFF2563EB);
    } else {
      gradientColors = const [Color(0xFF64748B), Color(0xFF94A3B8)];
      shadowColor = const Color(0xFF64748B);
    }

    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: shadowColor.withValues(alpha: 0.35),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Center(
        child: Icon(
          book.iconData,
          color: Colors.white,
          size: 22,
        ),
      ),
    );
  }

  Widget _buildStatusBadge(MaterialReceiptBook book) {
    if (book.isEnabled) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFECFDF5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFA7F3D0)),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle_rounded, size: 12, color: Color(0xFF059669)),
            SizedBox(width: 4),
            Text(
              'ACTIVE',
              style: TextStyle(
                color: Color(0xFF059669),
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.3,
              ),
            ),
          ],
        ),
      );
    }

    // Non-enabled books: Animated Red Pulse on Hover!
    return AnimatedBuilder(
      animation: _pulseAnimation,
      builder: (context, child) {
        return Transform.scale(
          scale: _isHovered ? _pulseAnimation.value : 1.0,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _isHovered ? const Color(0xFFEF4444) : const Color(0xFFFECACA),
                width: _isHovered ? 1.4 : 1.0,
              ),
              boxShadow: _isHovered
                  ? [
                      BoxShadow(
                        color: const Color(0xFFEF4444).withValues(alpha: 0.25),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.construction_rounded,
                  size: 11,
                  color: _isHovered ? const Color(0xFFDC2626) : const Color(0xFFEF4444),
                ),
                const SizedBox(width: 4),
                Text(
                  'UNDER DEVELOPMENT',
                  style: TextStyle(
                    color: _isHovered ? const Color(0xFFDC2626) : const Color(0xFFEF4444),
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

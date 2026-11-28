import 'dart:async';
import 'package:flutter/material.dart';
import 'package:excel/excel.dart' as excel_pkg;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../../design/app_colors.dart';
import '../../../utils/file_export_helper.dart';

String _formatExportDate(DateTime d) {
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

String _formatExportTimestamp() {
  final now = DateTime.now();
  final y = now.year.toString();
  final m = now.month.toString().padLeft(2, '0');
  final d = now.day.toString().padLeft(2, '0');
  final h = now.hour.toString().padLeft(2, '0');
  final min = now.minute.toString().padLeft(2, '0');
  return '$y$m${d}_$h$min';
}

/// Generic row wrapper for Material Receipt export rows
class MaterialReceiptExportRow {
  final String id;
  final String primaryCode;
  final String title;
  final String subtitle;
  final String badgeText;
  final List<String> cells;

  const MaterialReceiptExportRow({
    required this.id,
    required this.primaryCode,
    required this.title,
    required this.subtitle,
    required this.badgeText,
    required this.cells,
  });
}

// ============================================================================
// 1. ANIMATED ORBITING EXPORT BUTTON
// ============================================================================
class MaterialReceiptAnimatedExportButton extends StatefulWidget {
  final VoidCallback onPressed;
  final double height;
  const MaterialReceiptAnimatedExportButton({
    super.key,
    required this.onPressed,
    this.height = 40,
  });

  @override
  State<MaterialReceiptAnimatedExportButton> createState() =>
      _MaterialReceiptAnimatedExportButtonState();
}

class _MaterialReceiptAnimatedExportButtonState
    extends State<MaterialReceiptAnimatedExportButton>
    with SingleTickerProviderStateMixin {
  bool _isHovered = false;
  late AnimationController _orbitController;

  @override
  void initState() {
    super.initState();
    _orbitController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    )..repeat();
  }

  @override
  void dispose() {
    _orbitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onPressed,
        child: AnimatedBuilder(
          animation: _orbitController,
          builder: (context, child) {
            return AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              height: widget.height,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: _isHovered
                      ? const [Color(0xFF0D9488), Color(0xFF059669), Color(0xFF10B981)]
                      : const [Color(0xFF0F766E), Color(0xFF047857)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _isHovered
                      ? const Color(0xFF6EE7B7)
                      : const Color(0xFF34D399).withValues(alpha: 0.6),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF059669).withValues(
                      alpha: _isHovered ? 0.42 : 0.22,
                    ),
                    blurRadius: _isHovered ? 14 : 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Transform.rotate(
                    angle: _isHovered ? (_orbitController.value * 6.28318) : 0.0,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.file_download_outlined,
                        size: 14,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'EXPORT',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

// ============================================================================
// 2. 3D EMBOSSED EXCEL LOGO
// ============================================================================
class MaterialReceipt3DExcelLogo extends StatelessWidget {
  final double size;
  const MaterialReceipt3DExcelLogo({super.key, this.size = 54});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF107C41), Color(0xFF0E5C2F), Color(0xFF0A4020)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(size * 0.24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF107C41).withValues(alpha: 0.45),
            blurRadius: size * 0.25,
            offset: Offset(0, size * 0.1),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            right: 4,
            bottom: 4,
            child: Opacity(
              opacity: 0.22,
              child: Icon(Icons.grid_on_rounded, size: size * 0.52, color: Colors.white),
            ),
          ),
          Text(
            'X',
            style: TextStyle(
              color: Colors.white,
              fontSize: size * 0.54,
              fontWeight: FontWeight.w900,
              shadows: [
                Shadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 3, offset: const Offset(1, 2)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 3. 3D EMBOSSED PDF LOGO
// ============================================================================
class MaterialReceipt3DPdfLogo extends StatelessWidget {
  final double size;
  const MaterialReceipt3DPdfLogo({super.key, this.size = 54});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFE11D48), Color(0xFFBE123C), Color(0xFF9F1239)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(size * 0.24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFE11D48).withValues(alpha: 0.45),
            blurRadius: size * 0.25,
            offset: Offset(0, size * 0.1),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            right: 4,
            bottom: 4,
            child: Opacity(
              opacity: 0.22,
              child: Icon(Icons.picture_as_pdf_rounded, size: size * 0.48, color: Colors.white),
            ),
          ),
          Text(
            'PDF',
            style: TextStyle(
              color: Colors.white,
              fontSize: size * 0.30,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.8,
              shadows: [
                Shadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 3, offset: const Offset(1, 2)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 4. MAIN EXPORT MODAL DIALOG
// ============================================================================
class MaterialReceiptExportModalDialog extends StatefulWidget {
  final String title;
  final String reportHeading;
  final String filePrefix;
  final List<String> headers;
  final List<MaterialReceiptExportRow> rows;

  const MaterialReceiptExportModalDialog({
    super.key,
    required this.title,
    required this.reportHeading,
    required this.filePrefix,
    required this.headers,
    required this.rows,
  });

  @override
  State<MaterialReceiptExportModalDialog> createState() =>
      _MaterialReceiptExportModalDialogState();
}

class _MaterialReceiptExportModalDialogState
    extends State<MaterialReceiptExportModalDialog> {
  String _selectedFormat = 'XLSX';

  final TextEditingController _modalSearchCtrl = TextEditingController();
  String _modalSearchQuery = '';
  late Set<String> _selectedIds;
  String? _inlineError;

  bool _isExporting = false;
  bool _isExportSuccess = false;
  double _exportProgress = 0.0;
  Timer? _exportTimer;

  @override
  void initState() {
    super.initState();
    _selectedIds = widget.rows.map((r) => r.id).toSet();
    _modalSearchCtrl.addListener(() {
      setState(() {
        _modalSearchQuery = _modalSearchCtrl.text.trim().toLowerCase();
      });
    });
  }

  @override
  void dispose() {
    _modalSearchCtrl.dispose();
    _exportTimer?.cancel();
    super.dispose();
  }

  List<MaterialReceiptExportRow> get _filteredRows {
    if (_modalSearchQuery.isEmpty) return widget.rows;
    return widget.rows.where((r) {
      return r.primaryCode.toLowerCase().contains(_modalSearchQuery) ||
          r.title.toLowerCase().contains(_modalSearchQuery) ||
          r.subtitle.toLowerCase().contains(_modalSearchQuery) ||
          r.badgeText.toLowerCase().contains(_modalSearchQuery) ||
          r.cells.any((c) => c.toLowerCase().contains(_modalSearchQuery));
    }).toList();
  }

  Future<void> _handleExport() async {
    final exportList = widget.rows.where((r) => _selectedIds.contains(r.id)).toList();

    if (exportList.isEmpty) {
      setState(() {
        _inlineError = 'Please select at least one record to export.';
      });
      return;
    }

    setState(() {
      _inlineError = null;
      _isExporting = true;
      _isExportSuccess = false;
      _exportProgress = 0.1;
    });

    _exportTimer = Timer.periodic(const Duration(milliseconds: 60), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_exportProgress < 0.88) {
          _exportProgress += 0.08;
        }
      });
    });

    try {
      if (_selectedFormat == 'XLSX') {
        await _generateExcel(exportList);
      } else {
        await _generatePdf(exportList);
      }

      _exportTimer?.cancel();
      if (mounted) {
        setState(() {
          _exportProgress = 1.0;
          _isExporting = false;
          _isExportSuccess = true;
        });

        Future.delayed(const Duration(milliseconds: 1200), () {
          if (mounted) Navigator.of(context).pop();
        });
      }
    } catch (e) {
      _exportTimer?.cancel();
      if (mounted) {
        setState(() {
          _isExporting = false;
          _isExportSuccess = false;
          _inlineError = 'Export failed: $e';
        });
      }
    }
  }

  Future<void> _generateExcel(List<MaterialReceiptExportRow> list) async {
    final excel = excel_pkg.Excel.createExcel();
    const sheetName = 'Report';
    final sheet = excel[sheetName];
    excel.setDefaultSheet(sheetName);

    sheet.appendRow([excel_pkg.TextCellValue(widget.reportHeading)]);
    sheet.appendRow([
      excel_pkg.TextCellValue(
        'Generated on: ${_formatExportDate(DateTime.now())} | Total Records: ${list.length}',
      ),
    ]);
    sheet.appendRow([excel_pkg.TextCellValue('')]);

    sheet.appendRow([
      excel_pkg.TextCellValue('Sr No'),
      ...widget.headers.map((h) => excel_pkg.TextCellValue(h)),
    ]);

    for (var i = 0; i < list.length; i++) {
      final r = list[i];
      sheet.appendRow([
        excel_pkg.IntCellValue(i + 1),
        ...r.cells.map((c) => excel_pkg.TextCellValue(c)),
      ]);
    }

    final bytes = excel.save();
    if (bytes != null) {
      await FileExportHelper.saveAndLaunchFile(
        bytes: bytes,
        fileName: '${widget.filePrefix}_${_formatExportTimestamp()}.xlsx',
      );
    }
  }

  Future<void> _generatePdf(List<MaterialReceiptExportRow> list) async {
    final pdf = pw.Document();
    final pdfHeaders = ['#', ...widget.headers];
    final pdfData = list.asMap().entries.map((entry) {
      return ['${entry.key + 1}', ...entry.value.cells];
    }).toList();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        build: (context) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    widget.reportHeading,
                    style: pw.TextStyle(
                      fontSize: 15,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColor.fromHex('0C3B2E'),
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'Generated: ${_formatExportDate(DateTime.now())} | Total Records: ${list.length}',
                    style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                  ),
                ],
              ),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('E8F5E9'),
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Text(
                  'NT-MMS ERP',
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColor.fromHex('0C3B2E'),
                  ),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 14),
          pw.TableHelper.fromTextArray(
            headers: pdfHeaders,
            data: pdfData,
            border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
            headerStyle: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerDecoration: pw.BoxDecoration(color: PdfColor.fromHex('0C3B2E')),
            cellStyle: const pw.TextStyle(fontSize: 7.5),
            cellAlignment: pw.Alignment.centerLeft,
            cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
          ),
        ],
      ),
    );

    final bytes = await pdf.save();
    await FileExportHelper.saveAndLaunchFile(
      bytes: bytes,
      fileName: '${widget.filePrefix}_${_formatExportTimestamp()}.pdf',
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredRows;
    final allSelected = filtered.isNotEmpty && filtered.every((r) => _selectedIds.contains(r.id));
    final someSelected = filtered.any((r) => _selectedIds.contains(r.id));

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      child: Container(
        width: 820,
        height: 640,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 28,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          children: [
            // Modal Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
              decoration: const BoxDecoration(
                color: AppColors.surfaceColor,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                border: Border(bottom: BorderSide(color: AppColors.tableBorder)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.primaryColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.file_download_outlined, color: AppColors.primaryColor, size: 22),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.title,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryColor,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Choose export format, filter rows, and download instant reporting.',
                          style: TextStyle(fontSize: 12, color: AppColors.slateMuted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, size: 20),
                    color: AppColors.slateMuted,
                    splashRadius: 18,
                  ),
                ],
              ),
            ),

            // Format Selection Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              color: const Color(0xFFF8FAFC),
              child: Row(
                children: [
                  const Text(
                    'Select Format:',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.primaryColor),
                  ),
                  const SizedBox(width: 16),
                  _buildFormatCard('XLSX', 'Microsoft Excel', const MaterialReceipt3DExcelLogo(size: 34)),
                  const SizedBox(width: 14),
                  _buildFormatCard('PDF', 'Adobe PDF Document', const MaterialReceipt3DPdfLogo(size: 34)),
                  const Spacer(),
                  Text(
                    '${_selectedIds.length} of ${widget.rows.length} selected',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.secondaryColor),
                  ),
                ],
              ),
            ),

            // Inline Error Banner
            if (_inlineError != null)
              Container(
                margin: const EdgeInsets.fromLTRB(24, 10, 24, 0),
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
                    Expanded(
                      child: Text(
                        _inlineError!,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF991B1B)),
                      ),
                    ),
                  ],
                ),
              ),

            // Search Bar & Select All
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 38,
                      child: TextField(
                        controller: _modalSearchCtrl,
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.search, size: 18, color: Color(0xFF64748B)),
                          hintText: 'Search rows to include in export...',
                          hintStyle: const TextStyle(fontSize: 12, color: AppColors.slateMuted),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                          filled: true,
                          fillColor: const Color(0xFFF8FAFC),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: AppColors.tableBorder),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: AppColors.tableBorder),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: AppColors.secondaryColor, width: 1.5),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  OutlinedButton.icon(
                    onPressed: () {
                      setState(() {
                        if (allSelected) {
                          for (final r in filtered) {
                            _selectedIds.remove(r.id);
                          }
                        } else {
                          for (final r in filtered) {
                            _selectedIds.add(r.id);
                          }
                        }
                      });
                    },
                    icon: Icon(
                      allSelected
                          ? Icons.check_box_rounded
                          : (someSelected
                              ? Icons.indeterminate_check_box_rounded
                              : Icons.check_box_outline_blank_rounded),
                      size: 16,
                      color: AppColors.secondaryColor,
                    ),
                    label: Text(
                      allSelected ? 'Deselect All' : 'Select All',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primaryColor),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.tableBorder),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ],
              ),
            ),

            // Selectable Preview List
            Expanded(
              child: filtered.isEmpty
                  ? const Center(
                      child: Text('No records match your search filter.', style: TextStyle(color: AppColors.slateMuted, fontSize: 13)),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
                      itemCount: filtered.length,
                      separatorBuilder: (ctx, idx) => const SizedBox(height: 6),
                      itemBuilder: (context, idx) {
                        final r = filtered[idx];
                        final isChecked = _selectedIds.contains(r.id);
                        return InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () {
                            setState(() {
                              if (isChecked) {
                                _selectedIds.remove(r.id);
                              } else {
                                _selectedIds.add(r.id);
                              }
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: isChecked ? AppColors.secondaryColor.withValues(alpha: 0.06) : Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isChecked ? AppColors.secondaryColor : AppColors.tableBorder,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  isChecked ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                                  size: 18,
                                  color: isChecked ? AppColors.secondaryColor : const Color(0xFF94A3B8),
                                ),
                                const SizedBox(width: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryColor.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    r.primaryCode,
                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primaryColor),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        r.title,
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      if (r.subtitle.isNotEmpty)
                                        Text(
                                          r.subtitle,
                                          style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF1F5F9),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    r.badgeText,
                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),

            // Animated Download Progress Bar
            if (_isExporting || _isExportSuccess)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _isExportSuccess
                              ? 'Download ready! File saved.'
                              : 'Generating $_selectedFormat document...',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: _isExportSuccess ? const Color(0xFF10B981) : AppColors.primaryColor,
                          ),
                        ),
                        Text(
                          '${(_exportProgress * 100).toInt()}%',
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppColors.secondaryColor),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: _exportProgress,
                        minHeight: 6,
                        backgroundColor: const Color(0xFFE2E8F0),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          _isExportSuccess ? const Color(0xFF10B981) : AppColors.secondaryColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // Footer Action Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              decoration: const BoxDecoration(
                color: Color(0xFFF8FAFC),
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(20)),
                border: Border(top: BorderSide(color: AppColors.tableBorder)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isExporting ? null : () => Navigator.of(context).pop(),
                    child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF64748B))),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 210,
                    child: ElevatedButton(
                      onPressed: _isExporting ? null : _handleExport,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _isExportSuccess ? const Color(0xFF10B981) : AppColors.primaryColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (_isExporting)
                            const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          else
                            const Icon(Icons.file_download_outlined, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            _isExporting
                                ? 'Exporting...'
                                : (_isExportSuccess ? 'Downloaded!' : 'Download $_selectedFormat'),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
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
    );
  }

  Widget _buildFormatCard(String format, String label, Widget logo) {
    final isSelected = _selectedFormat == format;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => setState(() => _selectedFormat = format),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppColors.secondaryColor : const Color(0xFFE2E8F0),
            width: isSelected ? 1.5 : 1.0,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColors.secondaryColor.withValues(alpha: 0.15),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            logo,
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  format,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: isSelected ? AppColors.secondaryColor : const Color(0xFF334155),
                  ),
                ),
                Text(label, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

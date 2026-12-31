import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../design/app_colors.dart';
import '../../bom/bom_models.dart';
import '../../bom/widgets/bom_animated_success_button.dart';
import '../gate_entry_models.dart';
import '../gate_entry_service.dart';
import 'add_gate_entry_row_dialog.dart';
import 'gate_entry_po_selection_modal.dart';
import 'gate_entry_supplier_lookup_modal.dart';

/// 2-Step Gate Entry Manager Wizard Modal (BOM Progress Step UI):
/// - Step 1: Split-Screen Layout (Left: All 15 Header Fields | Right: Live Mode-Dynamic Results Table with L/R Scroll Arrows)
/// - Step 2: Footer Summary (Total Item, Total Qty, Remark Autocomplete) & Final Save with BomAnimatedSuccessButton
class GateEntryWizardDialog extends StatefulWidget {
  final GateEntryService service;
  final GateEntryLookups lookups;
  final GateEntryDetail? editDetail;
  final ValueChanged<GateEntryDetail> onSaved;

  const GateEntryWizardDialog({
    super.key,
    required this.service,
    required this.lookups,
    this.editDetail,
    required this.onSaved,
  });

  @override
  State<GateEntryWizardDialog> createState() => _GateEntryWizardDialogState();
}

class _GateEntryWizardDialogState extends State<GateEntryWizardDialog> {
  int _currentStep = 0; // 0 = Step 1 (Split Header + Live Table), 1 = Step 2 (Footer & Save)

  // Step 1 Header Controllers (15 header fields)
  final TextEditingController _geNoCtrl = TextEditingController();
  final TextEditingController _gateNoCtrl = TextEditingController();
  final TextEditingController _supplierNameCtrl = TextEditingController();
  final TextEditingController _personCtrl = TextEditingController();
  final TextEditingController _chNoCtrl = TextEditingController();
  final TextEditingController _vehiNoCtrl = TextEditingController();
  final TextEditingController _timeCtrl = TextEditingController();

  // Step 2 Footer Controller
  final TextEditingController _remarkCtrl = TextEditingController();

  // Scroll controllers for right-pane table (with L/R navigation arrows)
  final ScrollController _gridHScrollCtrl = ScrollController();
  final ScrollController _gridVScrollCtrl = ScrollController();
  final ScrollController _leftFormScrollCtrl = ScrollController();
  bool _canGridScrollLeft = false;
  bool _canGridScrollRight = true;

  // Header state
  DateTime _geDate = DateTime.now();
  TimeOfDay _geTime = TimeOfDay.now();
  String _selectedMode = 'Direct';
  int _selectedStoreCode = 1;
  int _selectedCapModeCode = 0;
  int _selectedPartyCode = 0;
  String _supplierGstin = '';
  String _supplierAddress = '';
  bool _isBill = true; // true = Is Bill?, false = Is Challan?
  bool _isDateLocked = false;
  bool _isInitializingNumbers = false;

  // Right-pane live lines
  final List<GateEntryLine> _lines = [];

  // Remark autocomplete
  List<String> _remarkSuggestions = [];
  Timer? _remarkDebounce;

  // Inline errors & button status (No raw SnackBars)
  String? _step1Error;
  String? _step2Error;
  ButtonStatus _saveStatus = ButtonStatus.idle;

  bool get _isEdit => widget.editDetail != null;

  double get _totalQty => _lines.fold<double>(
        0.0,
        (sum, l) => sum + (GateEntryModeSchema.hasQtyInputColumn(_selectedMode) ? l.qty : (l.qty > 0 ? l.qty : l.pendQty)),
      );

  int get _totalItems => _lines.length;

  @override
  void initState() {
    super.initState();
    _remarkSuggestions = List<String>.from(widget.lookups.remarks);
    _gridHScrollCtrl.addListener(_updateGridScrollArrows);

    if (_isEdit) {
      final d = widget.editDetail!;
      _geNoCtrl.text = d.geNo;
      _gateNoCtrl.text = '${d.gateNo}';
      _geDate = d.geDate;
      _selectedMode = widget.lookups.modes.contains(d.geMode) ? d.geMode : 'Direct';
      _selectedStoreCode = d.storeCode;
      _selectedCapModeCode = d.capModeCode;
      _selectedPartyCode = d.partyCode;
      _supplierNameCtrl.text = d.partyName;
      _supplierGstin = d.gstin;
      _supplierAddress = d.address;
      _personCtrl.text = d.personName;
      _chNoCtrl.text = d.chNo;
      _vehiNoCtrl.text = d.vehiNo;
      _isBill = d.isBill;
      if (d.geTime != null) {
        _geTime = TimeOfDay(hour: d.geTime!.hour, minute: d.geTime!.minute);
      }
      _timeCtrl.text = _formatTimeOfDay(_geTime);
      _remarkCtrl.text = d.remark;
      _lines.addAll(d.lines.map((e) => e.copyWith()));
    } else {
      if (widget.lookups.stores.isNotEmpty) {
        final surat = widget.lookups.stores.where((s) => s.name.toUpperCase() == 'SURAT').toList();
        _selectedStoreCode = surat.isNotEmpty ? surat.first.id : widget.lookups.stores.first.id;
      }
      if (widget.lookups.capModes.isNotEmpty) {
        final cons = widget.lookups.capModes.where((c) => c.name.toUpperCase().contains('CONSUMABLE')).toList();
        _selectedCapModeCode = cons.isNotEmpty ? cons.first.id : widget.lookups.capModes.first.id;
      }
      _timeCtrl.text = _formatTimeOfDay(_geTime);
      _loadNextNumbers(_geDate);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => _updateGridScrollArrows());
  }

  @override
  void dispose() {
    _remarkDebounce?.cancel();
    _geNoCtrl.dispose();
    _gateNoCtrl.dispose();
    _supplierNameCtrl.dispose();
    _personCtrl.dispose();
    _chNoCtrl.dispose();
    _vehiNoCtrl.dispose();
    _timeCtrl.dispose();
    _remarkCtrl.dispose();
    _gridHScrollCtrl.removeListener(_updateGridScrollArrows);
    _gridHScrollCtrl.dispose();
    _gridVScrollCtrl.dispose();
    _leftFormScrollCtrl.dispose();
    super.dispose();
  }

  String _fmtDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  String _formatTimeOfDay(TimeOfDay t) {
    final hour = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final min = t.minute.toString().padLeft(2, '0');
    final period = t.period == DayPeriod.am ? 'AM' : 'PM';
    return '${hour.toString().padLeft(2, '0')}:$min $period';
  }

  void _updateGridScrollArrows() {
    if (!_gridHScrollCtrl.hasClients) return;
    final maxExtent = _gridHScrollCtrl.position.maxScrollExtent;
    final offset = _gridHScrollCtrl.offset;
    final left = offset > 8;
    final right = offset < maxExtent - 8;
    if (left != _canGridScrollLeft || right != _canGridScrollRight) {
      setState(() {
        _canGridScrollLeft = left;
        _canGridScrollRight = right;
      });
    }
  }

  void _scrollGridLeft() {
    if (!_gridHScrollCtrl.hasClients) return;
    final target = (_gridHScrollCtrl.offset - 260).clamp(0.0, _gridHScrollCtrl.position.maxScrollExtent);
    _gridHScrollCtrl.animateTo(target, duration: const Duration(milliseconds: 240), curve: Curves.easeOutCubic);
  }

  void _scrollGridRight() {
    if (!_gridHScrollCtrl.hasClients) return;
    final target = (_gridHScrollCtrl.offset + 260).clamp(0.0, _gridHScrollCtrl.position.maxScrollExtent);
    _gridHScrollCtrl.animateTo(target, duration: const Duration(milliseconds: 240), curve: Curves.easeOutCubic);
  }

  Future<void> _loadNextNumbers(DateTime date) async {
    setState(() => _isInitializingNumbers = true);
    try {
      final res = await widget.service.fetchNextNumbers(date);
      if (mounted) {
        setState(() {
          if (!_isEdit) {
            _geNoCtrl.text = res.geNo;
            _gateNoCtrl.text = '${res.gateNo}';
          }
          _isDateLocked = res.isDateLocked;
          _isInitializingNumbers = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isInitializingNumbers = false);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _geDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() {
        _geDate = picked;
        _step1Error = null;
      });
      await _loadNextNumbers(picked);
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _geTime);
    if (picked != null) {
      setState(() {
        _geTime = picked;
        _timeCtrl.text = _formatTimeOfDay(picked);
      });
    }
  }

  void _openSupplierLookup() {
    showDialog(
      context: context,
      builder: (_) => GateEntrySupplierLookupModal(
        service: widget.service,
        selectedPartyCode: _selectedPartyCode > 0 ? _selectedPartyCode : null,
        onSelect: (supplier) {
          setState(() {
            _selectedPartyCode = supplier.partyCode;
            _supplierNameCtrl.text = supplier.partyName;
            _supplierGstin = supplier.gstin;
            _supplierAddress = supplier.address;
            _step1Error = null;
          });
        },
      ),
    );
  }

  void _applyPoSelectionResult(GateEntryPoSelectionResult result) {
    setState(() {
      // Auto-fill supplier header details if not already selected or matching PO supplier
      if (_selectedPartyCode == 0 || _selectedPartyCode != result.poSummary.partyCode) {
        _selectedPartyCode = result.poSummary.partyCode;
        _supplierNameCtrl.text = result.poSummary.partyName;
        _supplierGstin = result.poSummary.gstin;
        _supplierAddress = result.poSummary.address;
      }

      // If user clicked SELECT PO while in Direct/LR mode, auto-switch to PO mode so PO columns display
      if (!GateEntryModeSchema.hasPoColumn(_selectedMode)) {
        _selectedMode = 'PO';
      }

      // Append selected PO lines (avoid duplicate P_Id from same PO)
      for (final poLine in result.selectedLines) {
        final alreadyExists = _lines.any((l) => l.poNo == poLine.poNo && l.pId == poLine.pId && poLine.pId > 0);
        if (!alreadyExists) {
          _lines.add(
            GateEntryLine(
              srNo: _lines.length + 1,
              pId: poLine.pId,
              poNo: poLine.poNo,
              itemCode: poLine.itemCode,
              itemName: poLine.itemName,
              uom: poLine.unitCode,
              uqc: poLine.unitName,
              khCode: poLine.khCode,
              departmentName: poLine.departmentName,
              mergeNo: poLine.mergeNo,
              poQty: poLine.poQty,
              pendQty: poLine.pendQty,
              qty: poLine.pendQty,
            ),
          );
        }
      }
      _resequenceLines();
      _step1Error = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateGridScrollArrows());
  }

  void _openPoSelectionModal() {
    showDialog(
      context: context,
      builder: (_) => GateEntryPoSelectionModal(
        service: widget.service,
        filterPartyCode: _selectedPartyCode > 0 ? _selectedPartyCode : null,
        onConfirm: _applyPoSelectionResult,
      ),
    );
  }

  Future<void> _openAddOrEditRowDialog({int? editIndex}) async {
    final result = await showDialog<GateEntryLine>(
      context: context,
      builder: (_) => AddGateEntryRowDialog(
        mode: _selectedMode,
        nextSrNo: editIndex != null ? _lines[editIndex].srNo : _lines.length + 1,
        initialLine: editIndex != null ? _lines[editIndex] : null,
        departments: widget.lookups.departments,
        service: widget.service,
        filterPartyCode: _selectedPartyCode > 0 ? _selectedPartyCode : null,
        onSupplierSelected: (poSummary) {
          if (_selectedPartyCode == 0 || _selectedPartyCode != poSummary.partyCode) {
            setState(() {
              _selectedPartyCode = poSummary.partyCode;
              _supplierNameCtrl.text = poSummary.partyName;
              _supplierGstin = poSummary.gstin;
              _supplierAddress = poSummary.address;
            });
          }
        },
        onPoMultiSelected: _applyPoSelectionResult,
      ),
    );

    if (result != null && mounted) {
      setState(() {
        if (editIndex != null) {
          _lines[editIndex] = result;
        } else {
          _lines.add(result);
        }
        _resequenceLines();
        _step1Error = null;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => _updateGridScrollArrows());
    }
  }

  void _removeLine(int idx) {
    setState(() {
      _lines.removeAt(idx);
      _resequenceLines();
    });
  }

  void _resequenceLines() {
    for (int i = 0; i < _lines.length; i++) {
      _lines[i].srNo = i + 1;
    }
  }

  void _onRemarkQueryChanged(String val) {
    _remarkDebounce?.cancel();
    _remarkDebounce = Timer(const Duration(milliseconds: 220), () async {
      try {
        final suggestions = await widget.service.fetchRemarks(search: val.trim().isEmpty ? null : val.trim());
        if (mounted) {
          setState(() => _remarkSuggestions = suggestions);
        }
      } catch (_) {}
    });
  }

  void _goToStep2() {
    if (_isDateLocked) {
      setState(() => _step1Error = 'Selected Date (${_fmtDate(_geDate)}) is locked in system controls (LOCKDATAMST).');
      return;
    }
    if (_selectedPartyCode <= 0) {
      setState(() => _step1Error = 'Please select a Supplier using the (***) lookup button.');
      return;
    }
    if (_lines.isEmpty) {
      setState(() => _step1Error = 'Please add at least one item row or use SELECT PO before continuing.');
      return;
    }
    setState(() {
      _step1Error = null;
      _step2Error = null;
      _currentStep = 1;
    });
  }

  Future<void> _handleFinalSave() async {
    if (_saveStatus == ButtonStatus.loading || _saveStatus == ButtonStatus.success) return;

    setState(() {
      _step2Error = null;
      _saveStatus = ButtonStatus.loading;
    });

    try {
      final combinedTime = DateTime(
        _geDate.year,
        _geDate.month,
        _geDate.day,
        _geTime.hour,
        _geTime.minute,
      );

      final req = GateEntryCreateRequest(
        geNo: _isEdit ? widget.editDetail!.geNo : _geNoCtrl.text.trim(),
        geDate: _geDate,
        gateNo: int.tryParse(_gateNoCtrl.text.trim()) ?? 0,
        geMode: _selectedMode,
        storeCode: _selectedStoreCode,
        capModeCode: _selectedCapModeCode,
        partyCode: _selectedPartyCode,
        personName: _personCtrl.text.trim(),
        chNo: _chNoCtrl.text.trim(),
        vehiNo: _vehiNoCtrl.text.trim(),
        geTime: combinedTime,
        isBill: _isBill,
        remark: _remarkCtrl.text.trim(),
        lines: _lines,
      );

      final saved = _isEdit
          ? await widget.service.updateEntry(widget.editDetail!.geNo, req)
          : await widget.service.createEntry(req);

      if (mounted) {
        setState(() => _saveStatus = ButtonStatus.success);
        widget.onSaved(saved);
        Future.delayed(const Duration(milliseconds: 1100), () {
          if (mounted) Navigator.of(context).pop();
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _saveStatus = ButtonStatus.idle;
          _step2Error = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final modalW = math.min(screenSize.width - 48, 1380.0);
    final modalH = math.min(screenSize.height - 40, 790.0);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(20),
      child: Container(
        width: modalW,
        height: modalH,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.24),
              blurRadius: 36,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Column(
            children: [
              // BOM-Style 2-Step Progress Bar Header
              _buildProgressStepHeader(),

              // Active Step Content
              Expanded(
                child: _currentStep == 0 ? _buildStep1SplitScreen() : _buildStep2FooterSave(),
              ),

              // Bottom Wizard Navigation Bar
              _buildWizardFooterBar(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProgressStepHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 16),
      decoration: const BoxDecoration(
        color: Color(0xFFF8FAFC),
        border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.primaryColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.sensor_door_outlined, color: AppColors.primaryColor, size: 22),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _isEdit ? 'Edit Gate Entry — ${widget.editDetail!.geNo}' : 'New Gate Entry Manager',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Material Inward • Real-time GateEntryMst & GateEntryDet persistence',
                style: TextStyle(fontSize: 11.5, color: AppColors.slateMuted),
              ),
            ],
          ),
          const Spacer(),

          // 2-Step BOM Progress Indicator (Step 1 -> Step 2)
          Row(
            children: [
              _buildStepPill(
                stepIndex: 0,
                number: '1',
                title: 'Header & Live Grid',
                subtext: 'All fields & selected PO items',
              ),
              Container(
                width: 42,
                height: 2,
                margin: const EdgeInsets.symmetric(horizontal: 10),
                color: _currentStep >= 1 ? AppColors.secondaryColor : const Color(0xFFCBD5E1),
              ),
              _buildStepPill(
                stepIndex: 1,
                number: '2',
                title: 'Footer & Final Save',
                subtext: 'Totals, remarks & confirm',
              ),
            ],
          ),
          const SizedBox(width: 20),

          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
            splashRadius: 18,
          ),
        ],
      ),
    );
  }

  Widget _buildStepPill({
    required int stepIndex,
    required String number,
    required String title,
    required String subtext,
  }) {
    final isActive = _currentStep == stepIndex;
    final isCompleted = _currentStep > stepIndex;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () {
        if (stepIndex == 0) {
          setState(() => _currentStep = 0);
        } else if (stepIndex == 1) {
          _goToStep2();
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isActive
              ? AppColors.primaryColor.withValues(alpha: 0.08)
              : (isCompleted ? const Color(0xFFF0FDF4) : Colors.transparent),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isActive
                ? AppColors.primaryColor
                : (isCompleted ? const Color(0xFF16A34A) : const Color(0xFFE2E8F0)),
            width: isActive ? 1.4 : 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: isCompleted
                    ? const Color(0xFF16A34A)
                    : (isActive ? AppColors.primaryColor : const Color(0xFFE2E8F0)),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: isCompleted
                  ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
                  : Text(
                      number,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: isActive ? Colors.white : const Color(0xFF64748B),
                      ),
                    ),
            ),
            const SizedBox(width: 9),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: isActive ? AppColors.primaryColor : const Color(0xFF334155),
                  ),
                ),
                Text(
                  subtext,
                  style: const TextStyle(fontSize: 10, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================================
  // STEP 1: SPLIT-SCREEN (LEFT: 15 HEADER FIELDS | RIGHT: LIVE MODE-DYNAMIC TABLE)
  // ============================================================================
  Widget _buildStep1SplitScreen() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          if (_step1Error != null || _isDateLocked)
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFCA5A5)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber_rounded, size: 18, color: Color(0xFFDC2626)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _step1Error ??
                          'Warning: Date ${_fmtDate(_geDate)} is locked in LOCKDATAMST. Choose an unlocked date.',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF991B1B)),
                    ),
                  ),
                ],
              ),
            ),

          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // LEFT SPLIT PANE: All 15 Header Fields
                Expanded(
                  flex: 42,
                  child: _buildLeftHeaderPane(),
                ),
                const SizedBox(width: 18),

                // RIGHT SPLIT PANE: Direct Live Result Table (Selected PO & Mode Columns with L/R Movement)
                Expanded(
                  flex: 58,
                  child: _buildRightLiveGridPane(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLeftHeaderPane() {
    final validStore = widget.lookups.stores.any((s) => s.id == _selectedStoreCode)
        ? _selectedStoreCode
        : (widget.lookups.stores.isNotEmpty ? widget.lookups.stores.first.id : null);

    final validCapMode = widget.lookups.capModes.any((c) => c.id == _selectedCapModeCode)
        ? _selectedCapModeCode
        : (widget.lookups.capModes.isNotEmpty ? widget.lookups.capModes.first.id : null);

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFAFAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          // Left Pane Sub-Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            decoration: const BoxDecoration(
              color: Color(0xFFF1F5F9),
              borderRadius: BorderRadius.vertical(top: Radius.circular(15)),
              border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            child: Row(
              children: [
                const Icon(Icons.tune_rounded, size: 16, color: AppColors.primaryColor),
                const SizedBox(width: 8),
                const Text(
                  'Gate Header Metadata & Logistics',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                ),
                const Spacer(),
                if (_isInitializingNumbers)
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.secondaryColor),
                  ),
              ],
            ),
          ),

          Expanded(
            child: Scrollbar(
              controller: _leftFormScrollCtrl,
              thumbVisibility: true,
              child: SingleChildScrollView(
                controller: _leftFormScrollCtrl,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Row 1: Gate Ref No. | Gate No. | Date
                    Row(
                      children: [
                        Expanded(
                          flex: 5,
                          child: _buildInputField(
                            label: '1. Gate Ref No.',
                            controller: _geNoCtrl,
                            readOnly: true,
                            highlightColor: AppColors.secondaryColor,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 3,
                          child: _buildInputField(
                            label: '2. Gate No.',
                            controller: _gateNoCtrl,
                            keyboardType: TextInputType.number,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 4,
                          child: _buildDatePickerField(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 13),

                    // Row 2: Mode | Store | Cap. Mode
                    Row(
                      children: [
                        Expanded(
                          flex: 4,
                          child: _buildDropdownField<String>(
                            label: '4. Mode',
                            value: _selectedMode,
                            items: widget.lookups.modes
                                .map((m) => DropdownMenuItem(value: m, child: Text(m, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))))
                                .toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() {
                                  _selectedMode = val;
                                  _step1Error = null;
                                });
                                WidgetsBinding.instance.addPostFrameCallback((_) => _updateGridScrollArrows());
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 4,
                          child: _buildDropdownField<int>(
                            label: '5. Store',
                            value: validStore,
                            items: widget.lookups.stores
                                .map((s) => DropdownMenuItem(value: s.id, child: Text(s.name, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis)))
                                .toList(),
                            onChanged: (val) {
                              if (val != null) setState(() => _selectedStoreCode = val);
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 4,
                          child: _buildDropdownField<int>(
                            label: '8. Cap. Mode',
                            value: validCapMode,
                            items: widget.lookups.capModes
                                .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis)))
                                .toList(),
                            onChanged: (val) {
                              if (val != null) setState(() => _selectedCapModeCode = val);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 13),

                    // Row 3: Supplier (***)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: _buildInputField(
                            label: '6. Supplier *',
                            controller: _supplierNameCtrl,
                            readOnly: true,
                            hintText: 'Click *** to select Supplier...',
                            onTap: _openSupplierLookup,
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          height: 38,
                          child: ElevatedButton(
                            onPressed: _openSupplierLookup,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryColor,
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            child: const Text(
                              '***',
                              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Colors.white, letterSpacing: 1.5),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Dynamic GSTIN & Address Display Box (Fields 14 & 15)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Text(
                                '14. GSTIN: ',
                                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF64748B)),
                              ),
                              Expanded(
                                child: Text(
                                  _supplierGstin.isEmpty ? 'Not selected' : _supplierGstin,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: _supplierGstin.isEmpty ? const Color(0xFF94A3B8) : AppColors.primaryColor,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '15. Address: ',
                                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF64748B)),
                              ),
                              Expanded(
                                child: Text(
                                  _supplierAddress.isEmpty ? 'Auto-populates on supplier selection' : _supplierAddress,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: _supplierAddress.isEmpty ? const Color(0xFF94A3B8) : const Color(0xFF334155),
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 13),

                    // Row 4: Person | Ch./Bill No.
                    Row(
                      children: [
                        Expanded(
                          child: _buildInputField(
                            label: '7. Person',
                            controller: _personCtrl,
                            hintText: 'Representative name',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildInputField(
                            label: '9. Ch./Bill No.',
                            controller: _chNoCtrl,
                            hintText: 'e.g. 1/27',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 13),

                    // Row 5: Vehical No. | Time
                    Row(
                      children: [
                        Expanded(
                          flex: 6,
                          child: _buildInputField(
                            label: '10. Vehical No.',
                            controller: _vehiNoCtrl,
                            hintText: 'e.g. GJ-05-XX-1234',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 4,
                          child: _buildInputField(
                            label: '11. Time',
                            controller: _timeCtrl,
                            readOnly: true,
                            onTap: _pickTime,
                            suffixIcon: Icons.access_time_rounded,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Row 6: Transaction Radio Toggle (Is Bill? vs Is Challan?) + SELECT PO Action Button
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            '12. Transaction Document Type',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF475569)),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: _buildRadioToggleChip(
                                  label: 'Is Bill?',
                                  selected: _isBill,
                                  onTap: () => setState(() => _isBill = true),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _buildRadioToggleChip(
                                  label: 'Is Challan?',
                                  selected: !_isBill,
                                  onTap: () => setState(() => _isBill = false),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          // Field 13: SELECT PO Trigger Button
                          SizedBox(
                            height: 40,
                            child: ElevatedButton.icon(
                              onPressed: _openPoSelectionModal,
                              icon: const Icon(Icons.playlist_add_check_rounded, size: 18, color: Colors.white),
                              label: Text(
                                GateEntryModeSchema.hasPoColumn(_selectedMode)
                                    ? '13. SELECT PO (Auto-Fill Live Grid)'
                                    : '13. SELECT PO (Switch to PO Mode)',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: GateEntryModeSchema.hasPoColumn(_selectedMode)
                                    ? AppColors.secondaryColor
                                    : AppColors.primaryColor,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                elevation: 2,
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
          ),
        ],
      ),
    );
  }

  Widget _buildRightLiveGridPane() {
    final columns = GateEntryModeSchema.columnsForMode(_selectedMode);
    final hasPo = GateEntryModeSchema.hasPoColumn(_selectedMode);
    final hasPoQty = GateEntryModeSchema.hasPoQtyColumns(_selectedMode);
    final hasQty = GateEntryModeSchema.hasQtyInputColumn(_selectedMode);

    // Explicit width calculation so columns align 100% cleanly & scroll L/R smoothly
    final double gridMinWidth = (hasPo ? 1220.0 : 940.0);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          // Right Pane Header Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: const BoxDecoration(
              color: Color(0xFFF1F5F9),
              borderRadius: BorderRadius.vertical(top: Radius.circular(15)),
              border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            child: Row(
              children: [
                const Icon(Icons.table_chart_outlined, size: 16, color: AppColors.primaryColor),
                const SizedBox(width: 8),
                Text(
                  'Live Result Grid ($_selectedMode)',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.secondaryColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${columns.length} Columns',
                    style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: AppColors.secondaryColor),
                  ),
                ),
                const Spacer(),

                // Live Totals Chips
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Text(
                    'Items: $_totalItems  •  Qty: ${_totalQty.toStringAsFixed(2)}',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF1E293B)),
                  ),
                ),
                const SizedBox(width: 10),

                // + Add Row Button
                SizedBox(
                  height: 32,
                  child: ElevatedButton.icon(
                    onPressed: () => _openAddOrEditRowDialog(),
                    icon: const Icon(Icons.add_rounded, size: 16, color: Colors.white),
                    label: const Text(
                      'Add Row',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryColor,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                      elevation: 1,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Live Table Viewport with Left/Right Floating Scroll Arrows
          Expanded(
            child: Stack(
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final double tableWidth = math.max(constraints.maxWidth, gridMinWidth);

                    return Scrollbar(
                      controller: _gridHScrollCtrl,
                      thumbVisibility: true,
                      child: SingleChildScrollView(
                        controller: _gridHScrollCtrl,
                        scrollDirection: Axis.horizontal,
                        child: SizedBox(
                          width: tableWidth,
                          child: Column(
                            children: [
                              // Dynamic Mode Column Header Bar
                              _buildLiveGridHeader(hasPo: hasPo, hasPoQty: hasPoQty, hasQty: hasQty),

                              // Grid Body
                              Expanded(
                                child: _lines.isEmpty
                                    ? Center(
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.inbox_outlined,
                                              size: 38,
                                              color: const Color(0xFF94A3B8).withValues(alpha: 0.6),
                                            ),
                                            const SizedBox(height: 8),
                                            Text(
                                              hasPo
                                                  ? 'Click "SELECT PO" on the left or "+ Add Row" to populate items.'
                                                  : 'Click "+ Add Row" above to add line items in $_selectedMode.',
                                              style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                                            ),
                                          ],
                                        ),
                                      )
                                    : Scrollbar(
                                        controller: _gridVScrollCtrl,
                                        thumbVisibility: true,
                                        child: ListView.separated(
                                          controller: _gridVScrollCtrl,
                                          padding: const EdgeInsets.symmetric(vertical: 4),
                                          itemCount: _lines.length,
                                          separatorBuilder: (ctx, idx) => const SizedBox(height: 2),
                                          itemBuilder: (_, idx) => _buildLiveGridRow(
                                            _lines[idx],
                                            idx,
                                            hasPo: hasPo,
                                            hasPoQty: hasPoQty,
                                            hasQty: hasQty,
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

                // Floating Left Scroll Arrow
                if (_canGridScrollLeft)
                  Positioned(
                    left: 8,
                    top: 44,
                    bottom: 16,
                    child: Center(
                      child: _buildFloatingArrow(Icons.arrow_back_ios_new_rounded, _scrollGridLeft),
                    ),
                  ),

                // Floating Right Scroll Arrow
                if (_canGridScrollRight)
                  Positioned(
                    right: 8,
                    top: 44,
                    bottom: 16,
                    child: Center(
                      child: _buildFloatingArrow(Icons.arrow_forward_ios_rounded, _scrollGridRight),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveGridHeader({required bool hasPo, required bool hasPoQty, required bool hasQty}) {
    const hdrStyle = TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569));

    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: const BoxDecoration(
        color: Color(0xFFF8FAFC),
        border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: Row(
        children: [
          const SizedBox(width: 44, child: Center(child: Text('Srl.', style: hdrStyle))),
          const SizedBox(width: 8),
          const SizedBox(width: 58, child: Center(child: Text('P_ID', style: hdrStyle))),
          const SizedBox(width: 8),
          if (hasPo) ...[
            const SizedBox(width: 125, child: Text('PO No.', style: hdrStyle, overflow: TextOverflow.ellipsis)),
            const SizedBox(width: 8),
          ],
          const SizedBox(width: 135, child: Text('Item_Code', style: hdrStyle, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 8),
          const Expanded(flex: 3, child: Text('Item Name', style: hdrStyle, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 8),
          const SizedBox(width: 68, child: Center(child: Text('UQC', style: hdrStyle))),
          const SizedBox(width: 8),
          const Expanded(flex: 2, child: Text('Department', style: hdrStyle, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 8),
          const SizedBox(width: 95, child: Text('Merge_No', style: hdrStyle, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 8),
          if (hasPoQty) ...[
            const SizedBox(width: 78, child: Center(child: Text('PO.Qty', style: hdrStyle))),
            const SizedBox(width: 8),
            const SizedBox(width: 82, child: Center(child: Text('Pend. Qty', style: hdrStyle))),
            const SizedBox(width: 8),
          ],
          if (hasQty) ...[
            const SizedBox(width: 82, child: Center(child: Text('Qty', style: hdrStyle))),
            const SizedBox(width: 8),
          ],
          const SizedBox(width: 72, child: Center(child: Text('Actions', style: hdrStyle))),
        ],
      ),
    );
  }

  Widget _buildLiveGridRow(
    GateEntryLine l,
    int idx, {
    required bool hasPo,
    required bool hasPoQty,
    required bool hasQty,
  }) {
    return Container(
      height: 38,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: idx % 2 == 0 ? Colors.white : const Color(0xFFFAFAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            child: Center(
              child: Text('${l.srNo}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF64748B))),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 58,
            child: Center(
              child: Text('${l.pId}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF6366F1))),
            ),
          ),
          const SizedBox(width: 8),
          if (hasPo) ...[
            SizedBox(
              width: 125,
              child: Text(
                l.poNo.isEmpty ? '-' : l.poNo,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.secondaryColor),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
          ],
          SizedBox(
            width: 135,
            child: Text(
              l.itemCode,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: Tooltip(
              message: l.itemName,
              child: Text(
                l.itemName,
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF1E293B)),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 68,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  l.uqc.isEmpty ? '-' : l.uqc,
                  style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: Text(
              l.departmentName.isEmpty ? '-' : l.departmentName,
              style: const TextStyle(fontSize: 11, color: Color(0xFF475569)),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 95,
            child: Text(
              l.mergeNo.isEmpty ? '-' : l.mergeNo,
              style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          if (hasPoQty) ...[
            SizedBox(
              width: 78,
              child: Center(
                child: Text(
                  l.poQty.toStringAsFixed(2),
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF475569)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 82,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    l.pendQty.toStringAsFixed(2),
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFFB45309)),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          if (hasQty) ...[
            SizedBox(
              width: 82,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: const Color(0xFFBFDBFE)),
                  ),
                  child: Text(
                    l.qty.toStringAsFixed(2),
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF1D4ED8)),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          SizedBox(
            width: 72,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 15, color: Color(0xFFD97706)),
                  tooltip: 'Edit Row',
                  onPressed: () => _openAddOrEditRowDialog(editIndex: idx),
                  constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                  padding: EdgeInsets.zero,
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded, size: 15, color: Color(0xFFDC2626)),
                  tooltip: 'Remove Row',
                  onPressed: () => _removeLine(idx),
                  constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                  padding: EdgeInsets.zero,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================================
  // STEP 2: FOOTER SUMMARY (FIELDS 16, 17, 18) & FINAL SAVE
  // ============================================================================
  Widget _buildStep2FooterSave() {
    final storeName = widget.lookups.stores
        .where((s) => s.id == _selectedStoreCode)
        .map((s) => s.name)
        .firstOrNull ?? '-';
    final capModeName = widget.lookups.capModes
        .where((c) => c.id == _selectedCapModeCode)
        .map((c) => c.name)
        .firstOrNull ?? '-';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_step2Error != null)
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFCA5A5)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline_rounded, size: 18, color: Color(0xFFDC2626)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _step2Error!,
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF991B1B)),
                    ),
                  ),
                ],
              ),
            ),

          // Summary KPI Row (Fields 16 & 17: Total Item & Total Qty)
          Row(
            children: [
              Expanded(
                child: _buildSummaryMetricCard(
                  label: '16. Total Item',
                  value: '$_totalItems Line${_totalItems == 1 ? '' : 's'}',
                  icon: Icons.view_in_ar_rounded,
                  color: const Color(0xFFD97706),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildSummaryMetricCard(
                  label: '17. Total Qty',
                  value: '${_totalQty.toStringAsFixed(2)} Units',
                  icon: Icons.scale_rounded,
                  color: const Color(0xFF2563EB),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildSummaryMetricCard(
                  label: 'Document Type',
                  value: _isBill ? 'Bill (${_chNoCtrl.text.isEmpty ? '-' : _chNoCtrl.text})' : 'Challan (${_chNoCtrl.text.isEmpty ? '-' : _chNoCtrl.text})',
                  icon: Icons.receipt_long_rounded,
                  color: AppColors.primaryColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Header Metadata Verification Card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Wrap(
              spacing: 28,
              runSpacing: 14,
              children: [
                _buildReviewChip('Gate Ref No.', _geNoCtrl.text),
                _buildReviewChip('Gate No.', _gateNoCtrl.text),
                _buildReviewChip('Date', _fmtDate(_geDate)),
                _buildReviewChip('Mode', _selectedMode),
                _buildReviewChip('Store', storeName),
                _buildReviewChip('Cap. Mode', capModeName),
                _buildReviewChip('Supplier', _supplierNameCtrl.text),
                _buildReviewChip('GSTIN', _supplierGstin.isEmpty ? '-' : _supplierGstin),
                _buildReviewChip('Vehical No.', _vehiNoCtrl.text.isEmpty ? '-' : _vehiNoCtrl.text),
                _buildReviewChip('Time', _timeCtrl.text),
              ],
            ),
          ),
          const SizedBox(height: 22),

          // Field 18: Remark with Historical Autocomplete Support (GATEENTRYMST)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.notes_rounded, size: 16, color: AppColors.primaryColor),
                    SizedBox(width: 8),
                    Text(
                      '18. Remark (with Historical Autocomplete)',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _remarkCtrl,
                  onChanged: _onRemarkQueryChanged,
                  maxLines: 2,
                  decoration: InputDecoration(
                    hintText: 'Enter remarks or select from historical suggestions below...',
                    hintStyle: const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    contentPadding: const EdgeInsets.all(14),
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
                if (_remarkSuggestions.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'Historical Remarks (Click to auto-fill):',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _remarkSuggestions.take(12).map((s) {
                      return InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => setState(() => _remarkCtrl.text = s),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Text(
                            s,
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWizardFooterBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 14),
      decoration: const BoxDecoration(
        color: Color(0xFFF8FAFC),
        border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: Row(
        children: [
          if (_currentStep == 1)
            OutlinedButton.icon(
              onPressed: _saveStatus == ButtonStatus.loading ? null : () => setState(() => _currentStep = 0),
              icon: const Icon(Icons.arrow_back_rounded, size: 16),
              label: const Text('Back to Step 1', style: TextStyle(fontWeight: FontWeight.w700)),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF475569),
                side: const BorderSide(color: Color(0xFFCBD5E1)),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            )
          else
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF64748B))),
            ),

          const Spacer(),

          if (_currentStep == 0)
            ElevatedButton.icon(
              onPressed: _goToStep2,
              icon: const Icon(Icons.arrow_forward_rounded, size: 18, color: Colors.white),
              label: const Text(
                'Continue to Step 2 (Summary & Save)',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryColor,
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 2,
              ),
            )
          else
            BomAnimatedSuccessButton(
              status: _saveStatus,
              onPressed: _handleFinalSave,
              idleText: _isEdit ? 'Update Gate Entry' : 'Save Gate Entry (Final)',
              loadingText: _isEdit ? 'Updating...' : 'Saving...',
              successText: _isEdit ? 'Updated!' : 'Saved!',
              idleIcon: Icons.save_rounded,
              idleBackgroundColor: AppColors.primaryColor,
              successBackgroundColor: const Color(0xFF10B981),
              height: 44,
              width: 240,
              fontSize: 13,
              borderRadius: BorderRadius.circular(12),
            ),
        ],
      ),
    );
  }

  // ---- Helper UI Builders ----

  Widget _buildInputField({
    required String label,
    required TextEditingController controller,
    bool readOnly = false,
    String? hintText,
    TextInputType? keyboardType,
    Color? highlightColor,
    VoidCallback? onTap,
    IconData? suffixIcon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF475569)),
        ),
        const SizedBox(height: 5),
        SizedBox(
          height: 38,
          child: TextField(
            controller: controller,
            readOnly: readOnly,
            onTap: onTap,
            keyboardType: keyboardType,
            style: TextStyle(
              fontSize: 12,
              fontWeight: highlightColor != null ? FontWeight.w800 : FontWeight.w600,
              color: highlightColor ?? const Color(0xFF0F172A),
            ),
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle: const TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8)),
              filled: true,
              fillColor: readOnly ? const Color(0xFFF1F5F9) : Colors.white,
              contentPadding: const EdgeInsets.symmetric(horizontal: 11),
              suffixIcon: suffixIcon != null ? Icon(suffixIcon, size: 15, color: const Color(0xFF64748B)) : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AppColors.secondaryColor, width: 1.5),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDatePickerField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '3. Date',
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF475569)),
        ),
        const SizedBox(height: 5),
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: _pickDate,
          child: Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: _isDateLocked ? const Color(0xFFFEF2F2) : Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: _isDateLocked ? const Color(0xFFEF4444) : const Color(0xFFE2E8F0),
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.calendar_today_outlined, size: 14, color: Color(0xFF64748B)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _fmtDate(_geDate),
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdownField<T>({
    required String label,
    required T? value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF475569)),
        ),
        const SizedBox(height: 5),
        Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              value: value,
              isExpanded: true,
              items: items,
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRadioToggleChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryColor.withValues(alpha: 0.08) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: selected ? AppColors.primaryColor : const Color(0xFFE2E8F0),
            width: selected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
              size: 16,
              color: selected ? AppColors.primaryColor : const Color(0xFF94A3B8),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected ? AppColors.primaryColor : const Color(0xFF475569),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFloatingArrow(IconData icon, VoidCallback onPressed) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: IconButton(
        icon: Icon(icon, size: 14, color: AppColors.primaryColor),
        onPressed: onPressed,
        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
        padding: EdgeInsets.zero,
      ),
    );
  }

  Widget _buildSummaryMetricCard({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 22, color: color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B))),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: color),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewChip(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B))),
        const SizedBox(height: 2),
        Text(
          value.isEmpty ? '-' : value,
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
        ),
      ],
    );
  }
}

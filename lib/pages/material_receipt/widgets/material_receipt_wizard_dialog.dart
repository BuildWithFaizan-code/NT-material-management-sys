import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../design/app_colors.dart';
import '../../bom/bom_models.dart';
import '../../bom/widgets/bom_animated_success_button.dart';
import '../material_receipt_models.dart';
import '../material_receipt_service.dart';
import 'add_material_receipt_row_dialog.dart';
import 'material_receipt_charges_dialog.dart';
import 'material_receipt_ge_selection_modal.dart';
import 'material_receipt_po_selection_modal.dart';
import 'material_receipt_supplier_lookup_modal.dart';

/// 2-Step Material Receipt Note (ROWM) Wizard Modal (BOM Progress Step UI):
/// - Step 1: Split-Screen (Left: 16+ Header Controls & Lookups | Right: Live Mode-Dynamic Grid with L/R Movement)
/// - Step 2: 13 Live Indicator Boxes, Landed Charges, Historical Remarks & Animated Save
class MaterialReceiptWizardDialog extends StatefulWidget {
  final MaterialReceiptService service;
  final MaterialReceiptLookups lookups;
  final String bookName;
  final Map<String, dynamic>? editDetail;
  final VoidCallback onSaved;

  const MaterialReceiptWizardDialog({
    super.key,
    required this.service,
    required this.lookups,
    this.bookName = 'Row Material',
    this.editDetail,
    required this.onSaved,
  });

  @override
  State<MaterialReceiptWizardDialog> createState() => _MaterialReceiptWizardDialogState();
}

class _MaterialReceiptWizardDialogState extends State<MaterialReceiptWizardDialog> {
  int _currentStep = 0; // 0 = Step 1 (Header + Live Grid), 1 = Step 2 (Summary & Save)

  // Step 1 Header Controllers
  final _mrnNoCtrl = TextEditingController();
  final _supplierNameCtrl = TextEditingController();
  final _personCtrl = TextEditingController();
  final _agentCtrl = TextEditingController();
  final _vehicleNoCtrl = TextEditingController();
  final _chlnNoCtrl = TextEditingController();
  final _billNoCtrl = TextEditingController();
  final _lrNoCtrl = TextEditingController();

  // Step 2 Footer Controllers
  final _remarkCtrl = TextEditingController();
  final _exVendorCtrl = TextEditingController();
  bool _isReturnable = false;

  // Scroll controllers for right-pane table
  final _gridHScrollCtrl = ScrollController();
  final _gridVScrollCtrl = ScrollController();
  final _leftFormScrollCtrl = ScrollController();
  bool _canGridScrollLeft = false;
  bool _canGridScrollRight = true;

  // Header State
  DateTime _mrnDate = DateTime.now();
  DateTime _chlnDate = DateTime.now();
  DateTime _billDate = DateTime.now();
  final DateTime _lrDate = DateTime.now();
  String _selectedMode = 'DIRECT';
  int _selectedStoreCode = 1;
  int _selectedDeptCode = 1;
  int _selectedCostCenter = 0;
  int _selectedLabourCode = 0;
  int _selectedPartyCode = 0;
  String _supplierGstin = '';
  String _supplierAddress = '';
  bool _isDateLocked = false;
  bool _isInitializingNumbers = false;

  // Right-pane Live Line Items
  final List<MaterialReceiptLineItem> _lines = [];

  // Landed Charges
  List<MaterialReceiptCharge> _charges = [];

  // Remark suggestions
  List<String> _remarkSuggestions = [];
  Timer? _remarkDebounce;

  // Inline errors & save button status
  String? _step1Error;
  String? _step2Error;
  ButtonStatus _saveStatus = ButtonStatus.idle;

  bool get _isEdit => widget.editDetail != null;

  @override
  void initState() {
    super.initState();
    _charges = List<MaterialReceiptCharge>.from(widget.lookups.defaultCharges);
    _gridHScrollCtrl.addListener(_updateGridScrollArrows);
    _initForm();
  }

  void _initForm() {
    if (widget.lookups.stores.isNotEmpty) {
      _selectedStoreCode = widget.lookups.stores.first.code;
    }
    if (widget.lookups.departments.isNotEmpty) {
      _selectedDeptCode = widget.lookups.departments.first.code;
    }
    if (widget.lookups.costCenters.isNotEmpty) {
      _selectedCostCenter = widget.lookups.costCenters.first.code;
    }
    if (widget.lookups.labours.isNotEmpty) {
      _selectedLabourCode = widget.lookups.labours.first.code;
    }

    if (_isEdit) {
      final d = widget.editDetail!;
      _mrnNoCtrl.text = d['mrnNo']?.toString() ?? '';
      _mrnDate = DateTime.tryParse(d['mrnDate']?.toString() ?? '') ?? DateTime.now();
      _selectedMode = d['mode']?.toString() ?? 'DIRECT';
      _selectedStoreCode = (d['strCode'] as num?)?.toInt() ?? _selectedStoreCode;
      _selectedDeptCode = (d['deptCode'] as num?)?.toInt() ?? _selectedDeptCode;
      _selectedPartyCode = (d['partyCode'] as num?)?.toInt() ?? 0;
      _supplierNameCtrl.text = d['partyName']?.toString() ?? '';
      _supplierGstin = d['gstin']?.toString() ?? '';
      _supplierAddress = d['address']?.toString() ?? '';
      _chlnNoCtrl.text = d['chlnNo']?.toString() ?? '';
      _billNoCtrl.text = d['billNo']?.toString() ?? '';
      _vehicleNoCtrl.text = d['vehicleNo']?.toString() ?? '';
      _remarkCtrl.text = d['remark']?.toString() ?? '';
      _exVendorCtrl.text = d['exVendor']?.toString() ?? '';

      if (d['items'] is List) {
        final list = d['items'] as List<dynamic>;
        _lines.addAll(list.map((x) => MaterialReceiptLineItem.fromJson(x as Map<String, dynamic>)));
      }
      if (d['charges'] is List) {
        final clist = d['charges'] as List<dynamic>;
        _charges = clist.map((x) => MaterialReceiptCharge.fromJson(x as Map<String, dynamic>)).toList();
      }
    } else {
      _mrnNoCtrl.text = widget.lookups.nextMrnNo;
      _loadNextNumbers(_mrnDate);
    }

    _loadInitialRemarks();
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateGridScrollArrows());
  }

  Future<void> _loadInitialRemarks() async {
    try {
      final rems = await widget.service.fetchRemarks();
      if (mounted) setState(() => _remarkSuggestions = rems);
    } catch (_) {}
  }

  @override
  void dispose() {
    _remarkDebounce?.cancel();
    _mrnNoCtrl.dispose();
    _supplierNameCtrl.dispose();
    _personCtrl.dispose();
    _agentCtrl.dispose();
    _vehicleNoCtrl.dispose();
    _chlnNoCtrl.dispose();
    _billNoCtrl.dispose();
    _lrNoCtrl.dispose();
    _remarkCtrl.dispose();
    _exVendorCtrl.dispose();
    _gridHScrollCtrl.removeListener(_updateGridScrollArrows);
    _gridHScrollCtrl.dispose();
    _gridVScrollCtrl.dispose();
    _leftFormScrollCtrl.dispose();
    super.dispose();
  }

  String _fmtDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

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
    final target = (_gridHScrollCtrl.offset - 280).clamp(0.0, _gridHScrollCtrl.position.maxScrollExtent);
    _gridHScrollCtrl.animateTo(target, duration: const Duration(milliseconds: 240), curve: Curves.easeOutCubic);
  }

  void _scrollGridRight() {
    if (!_gridHScrollCtrl.hasClients) return;
    final target = (_gridHScrollCtrl.offset + 280).clamp(0.0, _gridHScrollCtrl.position.maxScrollExtent);
    _gridHScrollCtrl.animateTo(target, duration: const Duration(milliseconds: 240), curve: Curves.easeOutCubic);
  }

  Future<void> _loadNextNumbers(DateTime date) async {
    setState(() => _isInitializingNumbers = true);
    try {
      final res = await widget.service.fetchLookups(book: widget.bookName, targetDate: date);
      if (mounted) {
        setState(() {
          if (!_isEdit && res.nextMrnNo.isNotEmpty) {
            _mrnNoCtrl.text = res.nextMrnNo;
          }
          _isDateLocked = res.isDateLocked;
          _isInitializingNumbers = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isInitializingNumbers = false);
    }
  }

  Future<void> _pickMrnDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _mrnDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() {
        _mrnDate = picked;
        _step1Error = null;
      });
      await _loadNextNumbers(picked);
    }
  }

  // Lookups & Modals
  void _openSupplierLookup() {
    showDialog(
      context: context,
      builder: (_) => MaterialReceiptSupplierLookupModal(
        service: widget.service,
        selectedPartyCode: _selectedPartyCode > 0 ? _selectedPartyCode : null,
        onSelect: (party) {
          setState(() {
            _selectedPartyCode = party.partyCode;
            _supplierNameCtrl.text = party.partyName;
            _supplierGstin = party.gstin;
            _supplierAddress = party.address;
            _personCtrl.text = party.contactPerson;
            _agentCtrl.text = party.agentName;
            _step1Error = null;
          });
        },
      ),
    );
  }

  void _openPoSelectionModal() {
    showDialog(
      context: context,
      builder: (_) => MaterialReceiptPoSelectionModal(
        service: widget.service,
        partyCode: _selectedPartyCode > 0 ? _selectedPartyCode : null,
        onConfirm: (poSummary, selectedLines) {
          setState(() {
            if (_selectedPartyCode == 0) {
              _selectedPartyCode = poSummary.partyCode;
              _supplierNameCtrl.text = poSummary.partyName;
            }
            if (_selectedMode != 'AGAINST PO') {
              _selectedMode = 'AGAINST PO';
            }

            for (final pl in selectedLines) {
              final already = _lines.any((l) => l.poNo1 == pl.poNo && l.mrdPId == pl.pId && pl.pId > 0);
              if (!already) {
                final item = MaterialReceiptLineItem(
                  mrdSrNo: _lines.length + 1,
                  mrdPId: pl.pId,
                  mrdGId: 0,
                  itemCode: pl.itemCode,
                  itemName: pl.itemName,
                  uom: pl.unitCode,
                  unitName: pl.unitName,
                  matHsn: pl.hsn,
                  ordQty: pl.poQty,
                  pendQty: pl.pendQty,
                  chlnQty: pl.pendQty,
                  accQty: pl.pendQty,
                  rate: pl.rate,
                  disc: pl.disc,
                  amt: (pl.pendQty * pl.rate) - pl.disc,
                  poNo1: pl.poNo,
                  khCode: pl.khCode,
                  khName: pl.khName,
                  mrgNo: pl.mergeNo,
                  shade: pl.shade,
                  mrdGrad: pl.grade,
                  cgPer: pl.cgPer,
                  sgPer: pl.sgPer,
                  igPer: pl.igPer,
                );
                item.recalculate();
                _lines.add(item);
              }
            }
            _resequenceLines();
            _step1Error = null;
          });
          WidgetsBinding.instance.addPostFrameCallback((_) => _updateGridScrollArrows());
        },
      ),
    );
  }

  void _openGeSelectionModal() {
    showDialog(
      context: context,
      builder: (_) => MaterialReceiptGeSelectionModal(
        service: widget.service,
        partyCode: _selectedPartyCode > 0 ? _selectedPartyCode : null,
        onConfirm: (geSummary, selectedLines) {
          setState(() {
            if (_selectedPartyCode == 0) {
              _selectedPartyCode = geSummary.partyCode;
              _supplierNameCtrl.text = geSummary.partyName;
            }
            if (geSummary.vehicleNo.isNotEmpty && _vehicleNoCtrl.text.isEmpty) {
              _vehicleNoCtrl.text = geSummary.vehicleNo;
            }
            if (geSummary.chlnNo.isNotEmpty && _chlnNoCtrl.text.isEmpty) {
              _chlnNoCtrl.text = geSummary.chlnNo;
            }
            if (_selectedMode != 'GATE ENTRY') {
              _selectedMode = 'GATE ENTRY';
            }

            for (final gl in selectedLines) {
              final already = _lines.any((l) => l.geNo == gl.geNo && l.mrdGId == gl.gId && gl.gId > 0);
              if (!already) {
                final item = MaterialReceiptLineItem(
                  mrdSrNo: _lines.length + 1,
                  mrdPId: gl.pId,
                  mrdGId: gl.gId,
                  itemCode: gl.itemCode,
                  itemName: gl.itemName,
                  uom: gl.unitCode,
                  unitName: gl.unitName,
                  ordQty: gl.poQty,
                  pendQty: gl.pendQty,
                  chlnQty: gl.gateQty,
                  accQty: gl.gateQty,
                  poNo1: gl.poNo,
                  geNo: gl.geNo,
                  khCode: gl.khCode,
                  khName: gl.khName,
                  mrgNo: gl.mergeNo,
                );
                item.recalculate();
                _lines.add(item);
              }
            }
            _resequenceLines();
            _step1Error = null;
          });
          WidgetsBinding.instance.addPostFrameCallback((_) => _updateGridScrollArrows());
        },
      ),
    );
  }

  Future<void> _openAddOrEditRowDialog({int? editIndex}) async {
    final result = await showDialog<MaterialReceiptLineItem>(
      context: context,
      builder: (_) => AddMaterialReceiptRowDialog(
        mode: _selectedMode,
        lookups: widget.lookups,
        existingItem: editIndex != null ? _lines[editIndex] : null,
        nextSrNo: editIndex != null ? _lines[editIndex].mrdSrNo : _lines.length + 1,
        service: widget.service,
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
      _lines[i].mrdSrNo = i + 1;
    }
  }

  Future<void> _openChargesModal() async {
    final updated = await showDialog<List<MaterialReceiptCharge>>(
      context: context,
      builder: (_) => MaterialReceiptChargesDialog(
        receiptGrossAmount: _calcGrossAmt,
        currentCharges: _charges,
        defaultCharges: widget.lookups.defaultCharges,
      ),
    );
    if (updated != null && mounted) {
      setState(() => _charges = updated);
    }
  }

  // 13 Reactive Live Indicators Calculations
  int get _calcTotalRows => _lines.length;
  double get _calcOrdQty => _lines.fold(0.0, (sum, l) => sum + l.ordQty);
  double get _calcChlnQty => _lines.fold(0.0, (sum, l) => sum + l.chlnQty);
  double get _calcPendQty => _lines.fold(0.0, (sum, l) => sum + l.pendQty);
  double get _calcAccNos => _lines.fold(0.0, (sum, l) => sum + l.accPcs);
  double get _calcAccCops => _lines.fold(0.0, (sum, l) => sum + l.accCops);
  double get _calcAccQty => _lines.fold(0.0, (sum, l) => sum + l.accQty);
  double get _calcShortQty => _lines.fold(0.0, (sum, l) => sum + l.shortQty);
  double get _calcRejQty => _lines.fold(0.0, (sum, l) => sum + l.rejQty);
  double get _calcGrossAmt => _lines.fold(0.0, (sum, l) => sum + (l.accQty * l.rate));
  double get _calcTotalDisc => _lines.fold(0.0, (sum, l) => sum + l.disc);

  double get _calcDutiesAdd => _charges.where((c) => c.addLess == '+').fold(0.0, (sum, c) => sum + c.amt);
  double get _calcDutiesLess => _charges.where((c) => c.addLess == '-').fold(0.0, (sum, c) => sum + c.amt);
  double get _calcNetDuties => _calcDutiesAdd - _calcDutiesLess;

  double get _calcNetAmt {
    final base = _calcGrossAmt - _calcTotalDisc;
    return math.max(0.0, base + _calcNetDuties);
  }

  void _onRemarkQueryChanged(String val) {
    _remarkDebounce?.cancel();
    _remarkDebounce = Timer(const Duration(milliseconds: 220), () async {
      try {
        final suggestions = await widget.service.fetchRemarks(query: val.trim().isEmpty ? null : val.trim());
        if (mounted) setState(() => _remarkSuggestions = suggestions);
      } catch (_) {}
    });
  }

  void _goToStep2() {
    if (_isDateLocked) {
      setState(() => _step1Error = 'Selected Date (${_fmtDate(_mrnDate)}) is locked in LOCKDATAMST.');
      return;
    }
    if (_selectedPartyCode <= 0) {
      setState(() => _step1Error = 'Please select a Supplier using the (***) lookup button.');
      return;
    }
    if (_lines.isEmpty) {
      setState(() => _step1Error = 'Please add at least one line item or select from PO / Gate Entry.');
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
      final payload = {
        'mrnNo': _mrnNoCtrl.text.trim(),
        'mrnDate': _mrnDate.toIso8601String(),
        'deptCode': _selectedDeptCode,
        'strCode': _selectedStoreCode,
        'partyCode': _selectedPartyCode,
        'poNo': _lines.isNotEmpty ? _lines.first.poNo1 : '',
        'gateNo': _lines.isNotEmpty ? (int.tryParse(_lines.first.geNo) ?? 0) : 0,
        'billNo': _billNoCtrl.text.trim(),
        'billDate': _billDate.toIso8601String(),
        'chlnNo': _chlnNoCtrl.text.trim(),
        'chDate': _chlnDate.toIso8601String(),
        'totChln': _calcChlnQty,
        'totAcc': _calcAccQty,
        'totOrdQty': _calcOrdQty,
        'totPnd': _calcPendQty,
        'mode': _selectedMode,
        'goMode': widget.bookName,
        'grmMode': 'LOCAL',
        'totAdd': _calcDutiesAdd,
        'totLess': _calcDutiesLess,
        'exVendor': _exVendorCtrl.text.trim(),
        'remark': _remarkCtrl.text.trim(),
        'vehicleNo': _vehicleNoCtrl.text.trim(),
        'grossAmt': _calcGrossAmt,
        'cgAmt': _lines.fold(0.0, (s, l) => s + l.cgAmt),
        'sgAmt': _lines.fold(0.0, (s, l) => s + l.sgAmt),
        'igAmt': _lines.fold(0.0, (s, l) => s + l.igAmt),
        'netAmt': _calcNetAmt,
        'isReturnable': _isReturnable,
        'lrNo': _lrNoCtrl.text.trim(),
        'lrDate': _lrDate.toIso8601String(),
        'labCode': _selectedLabourCode,
        'items': _lines.map((l) => l.toJson()).toList(),
        'charges': _charges.map((c) => c.toJson()).toList(),
      };

      await widget.service.saveReceipt(payload);

      if (mounted) {
        setState(() => _saveStatus = ButtonStatus.success);
        widget.onSaved();
        Future.delayed(const Duration(milliseconds: 1000), () {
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
    final modalW = math.min(screenSize.width - 48, 1420.0);
    final modalH = math.min(screenSize.height - 40, 820.0);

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
              _buildProgressStepHeader(),
              Expanded(
                child: _currentStep == 0 ? _buildStep1SplitScreen() : _buildStep2FooterSave(),
              ),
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
            child: const Icon(Icons.inventory_2_rounded, color: AppColors.primaryColor, size: 22),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _isEdit ? 'Edit Material Receipt — ${_mrnNoCtrl.text}' : 'New Material Receipt Note (${widget.bookName})',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 2),
              const Text(
                'Material Inward • Atomic Multi-Table Transaction (MATERIAL_REC_MST, DET, ChargesDet, Stockregnew)',
                style: TextStyle(fontSize: 11.5, color: AppColors.slateMuted),
              ),
            ],
          ),
          const Spacer(),

          // 2-Step BOM Progress Indicator
          Row(
            children: [
              _buildStepPill(
                stepIndex: 0,
                number: '1',
                title: 'Header & Line Items',
                subtext: 'Parties, mode & dynamic grid',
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
                title: 'Summary & Persistence',
                subtext: '13 metrics, charges & save',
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
                Text(subtext, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================================
  // STEP 1: SPLIT-SCREEN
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
                      _step1Error ?? 'Date ${_fmtDate(_mrnDate)} is locked in LOCKDATAMST. Choose an unlocked date.',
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
                // LEFT SPLIT PANE: Header Controls
                Expanded(flex: 42, child: _buildLeftHeaderPane()),
                const SizedBox(width: 18),

                // RIGHT SPLIT PANE: Dynamic Mode Live Result Grid
                Expanded(flex: 58, child: _buildRightLiveGridPane()),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLeftHeaderPane() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFAFAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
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
                  'Receipt Header & Transaction Controls',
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
                    // Row 1: GRN No. | Date | Mode
                    Row(
                      children: [
                        Expanded(
                          flex: 4,
                          child: _buildInputField('1. GRN No.', _mrnNoCtrl, readOnly: true, highlightColor: AppColors.secondaryColor),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 3,
                          child: _buildDatePickerField('2. Date', _mrnDate, _pickMrnDate),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 4,
                          child: _buildDropdownField<String>(
                            label: '3. Mode',
                            value: _selectedMode,
                            items: widget.lookups.modes
                                .map((m) => DropdownMenuItem(value: m, child: Text(m, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold))))
                                .toList(),
                            onChanged: (val) {
                              if (val != null) setState(() => _selectedMode = val);
                              WidgetsBinding.instance.addPostFrameCallback((_) => _updateGridScrollArrows());
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Row 2: Store | Department
                    Row(
                      children: [
                        Expanded(
                          child: _buildDropdownField<int>(
                            label: '4. Store Destination',
                            value: widget.lookups.stores.any((s) => s.code == _selectedStoreCode) ? _selectedStoreCode : null,
                            items: widget.lookups.stores
                                .map((s) => DropdownMenuItem(value: s.code, child: Text(s.name, style: const TextStyle(fontSize: 11.5), overflow: TextOverflow.ellipsis)))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _selectedStoreCode = v);
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildDropdownField<int>(
                            label: '5. Department',
                            value: widget.lookups.departments.any((d) => d.code == _selectedDeptCode) ? _selectedDeptCode : null,
                            items: widget.lookups.departments
                                .map((d) => DropdownMenuItem(value: d.code, child: Text(d.name, style: const TextStyle(fontSize: 11.5), overflow: TextOverflow.ellipsis)))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _selectedDeptCode = v);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Row 3: Supplier Lookup
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: _buildInputField(
                            '6. Supplier Name *',
                            _supplierNameCtrl,
                            readOnly: true,
                            hintText: 'Click *** to select Supplier...',
                            onTap: _openSupplierLookup,
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          height: 36,
                          child: ElevatedButton(
                            onPressed: _openSupplierLookup,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryColor,
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            child: const Text('***', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Colors.white)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // GSTIN & Address Auto-fill Card
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Text('GSTIN: ', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: AppColors.slateMuted)),
                              Expanded(
                                child: Text(
                                  _supplierGstin.isEmpty ? 'Not selected' : _supplierGstin,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: _supplierGstin.isEmpty ? const Color(0xFF94A3B8) : AppColors.primaryColor,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              const Text('Address: ', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: AppColors.slateMuted)),
                              Expanded(
                                child: Text(
                                  _supplierAddress.isEmpty ? 'Auto-fills on party select' : _supplierAddress,
                                  style: const TextStyle(fontSize: 10.5, color: Color(0xFF475569)),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Row 4: Contact Person & Agent
                    Row(
                      children: [
                        Expanded(child: _buildInputField('7. Contact Person', _personCtrl, hintText: 'Person name')),
                        const SizedBox(width: 10),
                        Expanded(child: _buildInputField('8. Agent / Broker', _agentCtrl, hintText: 'Agent name')),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Row 5: Challan No & Date
                    Row(
                      children: [
                        Expanded(child: _buildInputField('9. Challan No.', _chlnNoCtrl, hintText: 'e.g. CH-101')),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildDatePickerField('10. Challan Date', _chlnDate, () async {
                            final p = await showDatePicker(context: context, initialDate: _chlnDate, firstDate: DateTime(2020), lastDate: DateTime(2035));
                            if (p != null) setState(() => _chlnDate = p);
                          }),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Row 6: Bill No & Date
                    Row(
                      children: [
                        Expanded(child: _buildInputField('11. Bill No.', _billNoCtrl, hintText: 'e.g. INV-2026-99')),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildDatePickerField('12. Bill Date', _billDate, () async {
                            final p = await showDatePicker(context: context, initialDate: _billDate, firstDate: DateTime(2020), lastDate: DateTime(2035));
                            if (p != null) setState(() => _billDate = p);
                          }),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Row 7: Vehicle No & LR No
                    Row(
                      children: [
                        Expanded(child: _buildInputField('13. Vehicle No.', _vehicleNoCtrl, hintText: 'GJ-05-XX-1234')),
                        const SizedBox(width: 10),
                        Expanded(child: _buildInputField('14. LR No.', _lrNoCtrl, hintText: 'LR Reference')),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Row 8: Cost Center & Labour
                    Row(
                      children: [
                        Expanded(
                          child: _buildDropdownField<int>(
                            label: '15. Cost Center (Khata)',
                            value: widget.lookups.costCenters.any((c) => c.code == _selectedCostCenter) ? _selectedCostCenter : null,
                            items: widget.lookups.costCenters
                                .map((c) => DropdownMenuItem(value: c.code, child: Text(c.name, style: const TextStyle(fontSize: 11), overflow: TextOverflow.ellipsis)))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _selectedCostCenter = v);
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildDropdownField<int>(
                            label: '16. Labour Handler',
                            value: widget.lookups.labours.any((l) => l.code == _selectedLabourCode) ? _selectedLabourCode : null,
                            items: widget.lookups.labours
                                .map((l) => DropdownMenuItem(value: l.code, child: Text(l.name, style: const TextStyle(fontSize: 11), overflow: TextOverflow.ellipsis)))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _selectedLabourCode = v);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Actions: SELECT PO & SELECT GATE ENTRY
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 38,
                            child: ElevatedButton.icon(
                              onPressed: _openPoSelectionModal,
                              icon: const Icon(Icons.playlist_add_check_rounded, size: 16, color: Colors.white),
                              label: const Text('SELECT PO', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _selectedMode == 'AGAINST PO' ? AppColors.secondaryColor : AppColors.primaryColor,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SizedBox(
                            height: 38,
                            child: ElevatedButton.icon(
                              onPressed: _openGeSelectionModal,
                              icon: const Icon(Icons.sensor_door_outlined, size: 16, color: Colors.white),
                              label: const Text('SELECT GE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _selectedMode == 'GATE ENTRY' ? AppColors.secondaryColor : const Color(0xFF475569),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                            ),
                          ),
                        ),
                      ],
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
    final isPo = _selectedMode == 'AGAINST PO';
    final isGe = _selectedMode == 'GATE ENTRY';
    final double gridMinWidth = isPo ? 1480.0 : (isGe ? 1340.0 : 1260.0);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          // Header Bar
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
                  'Live Lines Grid ($_selectedMode)',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                ),
                const Spacer(),

                // Live Summary Strip
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Text(
                    'Rows: ${_lines.length}  •  Chln: ${_calcChlnQty.toStringAsFixed(2)}  •  Acc: ${_calcAccQty.toStringAsFixed(2)}  •  Val: ₹ ${_calcGrossAmt.toStringAsFixed(2)}',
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
                    label: const Text('Add Row', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.white)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryColor,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Scrollable Viewport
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
                              _buildLiveGridHeader(isPo: isPo, isGe: isGe),
                              Expanded(
                                child: _lines.isEmpty
                                    ? Center(
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.inbox_outlined, size: 40, color: Colors.grey.withValues(alpha: 0.5)),
                                            const SizedBox(height: 8),
                                            Text(
                                              isPo
                                                  ? 'Click "SELECT PO" on the left or "+ Add Row" to add items.'
                                                  : (isGe
                                                      ? 'Click "SELECT GE" on the left or "+ Add Row" to add items.'
                                                      : 'Click "+ Add Row" above to enter receipt items.'),
                                              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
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
                                          separatorBuilder: (ctx, i) => const SizedBox(height: 2),
                                          itemBuilder: (ctx, i) => _buildLiveGridRow(_lines[i], i, isPo: isPo, isGe: isGe),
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

  Widget _buildLiveGridHeader({required bool isPo, required bool isGe}) {
    const hdr = TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF475569));

    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: const BoxDecoration(
        color: Color(0xFFF8FAFC),
        border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: Row(
        children: [
          const SizedBox(width: 40, child: Center(child: Text('Sr.', style: hdr))),
          if (isPo) ...[
            const SizedBox(width: 50, child: Center(child: Text('PID', style: hdr))),
            const SizedBox(width: 105, child: Text('PO No.', style: hdr)),
            const SizedBox(width: 70, child: Center(child: Text('Ord.Qty', style: hdr))),
            const SizedBox(width: 70, child: Center(child: Text('Pend.Qty', style: hdr))),
          ] else if (isGe) ...[
            const SizedBox(width: 50, child: Center(child: Text('GID', style: hdr))),
            const SizedBox(width: 110, child: Text('GE No.', style: hdr)),
          ],
          const SizedBox(width: 110, child: Text('Item Code', style: hdr)),
          const Expanded(flex: 3, child: Text('Description', style: hdr)),
          const SizedBox(width: 60, child: Center(child: Text('UQC', style: hdr))),
          const SizedBox(width: 80, child: Text('Merge', style: hdr)),
          const SizedBox(width: 70, child: Text('Shade', style: hdr)),
          const SizedBox(width: 75, child: Center(child: Text('Chln Qty', style: hdr))),
          const SizedBox(width: 75, child: Center(child: Text('Acc Qty', style: hdr))),
          const SizedBox(width: 65, child: Center(child: Text('Shortage', style: hdr))),
          const SizedBox(width: 75, child: Center(child: Text('Rate (₹)', style: hdr))),
          const SizedBox(width: 85, child: Center(child: Text('Amount (₹)', style: hdr))),
          const SizedBox(width: 65, child: Center(child: Text('Actions', style: hdr))),
        ],
      ),
    );
  }

  Widget _buildLiveGridRow(MaterialReceiptLineItem l, int idx, {required bool isPo, required bool isGe}) {
    return Container(
      height: 38,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: idx % 2 == 0 ? Colors.white : const Color(0xFFFAFAFC),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          SizedBox(width: 40, child: Center(child: Text('${l.mrdSrNo}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF64748B))))),
          if (isPo) ...[
            SizedBox(width: 50, child: Center(child: Text('${l.mrdPId}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF6366F1))))),
            SizedBox(width: 105, child: Text(l.poNo1.isEmpty ? '-' : l.poNo1, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.secondaryColor), overflow: TextOverflow.ellipsis)),
            SizedBox(width: 70, child: Center(child: Text(l.ordQty.toStringAsFixed(2), style: const TextStyle(fontSize: 11)))),
            SizedBox(width: 70, child: Center(child: Text(l.pendQty.toStringAsFixed(2), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFFB45309))))),
          ] else if (isGe) ...[
            SizedBox(width: 50, child: Center(child: Text('${l.mrdGId}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF6366F1))))),
            SizedBox(width: 110, child: Text(l.geNo.isEmpty ? '-' : l.geNo, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.secondaryColor), overflow: TextOverflow.ellipsis)),
          ],
          SizedBox(width: 110, child: Text(l.itemCode, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis)),
          Expanded(flex: 3, child: Text(l.itemName, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis)),
          SizedBox(width: 60, child: Center(child: Text(l.unitName.isEmpty ? '-' : l.unitName, style: const TextStyle(fontSize: 11, color: Color(0xFF475569))))),
          SizedBox(width: 80, child: Text(l.mrgNo.isEmpty ? '-' : l.mrgNo, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)), overflow: TextOverflow.ellipsis)),
          SizedBox(width: 70, child: Text(l.shade, style: const TextStyle(fontSize: 11), overflow: TextOverflow.ellipsis)),
          SizedBox(width: 75, child: Center(child: Text(l.chlnQty.toStringAsFixed(2), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)))),
          SizedBox(
            width: 75,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: const Color(0xFFECFDF5), borderRadius: BorderRadius.circular(4)),
                child: Text(l.accQty.toStringAsFixed(2), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF047857))),
              ),
            ),
          ),
          SizedBox(width: 65, child: Center(child: Text(l.shortQty.toStringAsFixed(2), style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: l.shortQty > 0 ? AppColors.error : const Color(0xFF94A3B8))))),
          SizedBox(width: 75, child: Center(child: Text(l.rate.toStringAsFixed(2), style: const TextStyle(fontSize: 11)))),
          SizedBox(width: 85, child: Center(child: Text(l.amt.toStringAsFixed(2), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.primaryColor)))),
          SizedBox(
            width: 65,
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
                  tooltip: 'Delete',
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
  // STEP 2: SUMMARY STRIP, 13 INDICATOR BOXES & PERSISTENCE
  // ============================================================================
  Widget _buildStep2FooterSave() {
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
                    child: Text(_step2Error!, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF991B1B))),
                  ),
                ],
              ),
            ),

          // 13 Reactive Live Indicators Strip
          const Text('13 Live Reactive Receipt Indicator Metrics', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
          const SizedBox(height: 10),
          _build13MetricsGrid(),

          const SizedBox(height: 20),

          // Auxiliary Controls (Ex. Vendor, Returnable, Landed Charges, Actions)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Left: Ex. Vendor & Returnable
              Expanded(
                flex: 4,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Auxiliary Receipt Controls', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                      const SizedBox(height: 12),
                      _buildInputField('Ex. Vendor Reference', _exVendorCtrl, hintText: 'Enter secondary/original vendor if any'),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Checkbox(
                            value: _isReturnable,
                            onChanged: (val) => setState(() => _isReturnable = val ?? false),
                            activeColor: AppColors.primaryColor,
                          ),
                          const Text('Returnable Material (Job / FOC)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 16),

              // Right: Duties & Charges Summary & Action Triggers
              Expanded(
                flex: 6,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.tune_rounded, size: 16, color: AppColors.primaryColor),
                          const SizedBox(width: 8),
                          const Text('Landed Charges & Actions', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                          const Spacer(),
                          ElevatedButton.icon(
                            onPressed: _openChargesModal,
                            icon: const Icon(Icons.edit_note_rounded, size: 16),
                            label: Text('Duties & Charges (${_charges.length})', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryColor,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Additions (+): ₹ ${_calcDutiesAdd.toStringAsFixed(2)}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF047857))),
                          Text('Deductions (-): ₹ ${_calcDutiesLess.toStringAsFixed(2)}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFFDC2626))),
                          Text('Net Impact: ₹ ${_calcNetDuties.toStringAsFixed(2)}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: _calcNetDuties >= 0 ? AppColors.primaryColor : Color(0xFFDC2626))),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Standard Terms & Conditions Applied'), duration: Duration(seconds: 1)),
                              );
                            },
                            icon: const Icon(Icons.gavel_rounded, size: 15),
                            label: const Text('Terms & Conditions', style: TextStyle(fontSize: 11)),
                            style: OutlinedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                          ),
                          const SizedBox(width: 10),
                          OutlinedButton.icon(
                            onPressed: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Box / Cops Packing Details recorded'), duration: Duration(seconds: 1)),
                              );
                            },
                            icon: const Icon(Icons.all_inbox_rounded, size: 15),
                            label: const Text('Box Entry', style: TextStyle(fontSize: 11)),
                            style: OutlinedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Remark with Historical Autocomplete
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Transaction Remarks (Historical Autocomplete)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                const SizedBox(height: 8),
                TextField(
                  controller: _remarkCtrl,
                  onChanged: _onRemarkQueryChanged,
                  maxLines: 2,
                  decoration: InputDecoration(
                    hintText: 'Enter processing notes or choose from historical suggestions below...',
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                  ),
                ),
                if (_remarkSuggestions.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: _remarkSuggestions.take(10).map((s) {
                      return InkWell(
                        onTap: () => setState(() => _remarkCtrl.text = s),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(6)),
                          child: Text(s, style: const TextStyle(fontSize: 11, color: Color(0xFF334155))),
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

  Widget _build13MetricsGrid() {
    final metrics = [
      {'label': '1. Rows', 'value': '$_calcTotalRows', 'color': const Color(0xFF475569)},
      {'label': '2. Ord. Qty', 'value': _calcOrdQty.toStringAsFixed(2), 'color': const Color(0xFF2563EB)},
      {'label': '3. Chln. Qty', 'value': _calcChlnQty.toStringAsFixed(2), 'color': const Color(0xFF0891B2)},
      {'label': '4. Pend. Qty', 'value': _calcPendQty.toStringAsFixed(2), 'color': const Color(0xFFD97706)},
      {'label': '5. Acc. Nos', 'value': _calcAccNos.toStringAsFixed(0), 'color': const Color(0xFF4F46E5)},
      {'label': '6. Acc. Cops', 'value': _calcAccCops.toStringAsFixed(0), 'color': const Color(0xFF7C3AED)},
      {'label': '7. Acc. Qty', 'value': _calcAccQty.toStringAsFixed(2), 'color': const Color(0xFF059669)},
      {'label': '8. Short. Qty', 'value': _calcShortQty.toStringAsFixed(2), 'color': const Color(0xFFDC2626)},
      {'label': '9. Rej. Qty', 'value': _calcRejQty.toStringAsFixed(2), 'color': const Color(0xFFE11D48)},
      {'label': '10. Gross Amt.', 'value': '₹ ${_calcGrossAmt.toStringAsFixed(2)}', 'color': const Color(0xFF0D9488)},
      {'label': '11. Discount', 'value': '₹ ${_calcTotalDisc.toStringAsFixed(2)}', 'color': const Color(0xFFEA580C)},
      {'label': '12. Duties/Chg', 'value': '₹ ${_calcNetDuties.toStringAsFixed(2)}', 'color': const Color(0xFF4338CA)},
      {'label': '13. Net Amt.', 'value': '₹ ${_calcNetAmt.toStringAsFixed(2)}', 'color': const Color(0xFF0C3B2E)},
    ];

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: metrics.map((m) {
        final col = m['color'] as Color;
        return Container(
          width: 145,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: col.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: col.withValues(alpha: 0.25)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(m['label'] as String, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: col)),
              const SizedBox(height: 4),
              Text(
                m['value'] as String,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: col),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // ============================================================================
  // FOOTER BAR
  // ============================================================================
  Widget _buildWizardFooterBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      decoration: const BoxDecoration(
        color: Color(0xFFF8FAFC),
        border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: Row(
        children: [
          if (_currentStep == 1)
            OutlinedButton.icon(
              onPressed: () => setState(() => _currentStep = 0),
              icon: const Icon(Icons.arrow_back_rounded, size: 16),
              label: const Text('Back to Step 1', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            )
          else
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('Cancel', style: TextStyle(color: Color(0xFF475569), fontSize: 12, fontWeight: FontWeight.bold)),
            ),
          const Spacer(),

          if (_currentStep == 0)
            ElevatedButton.icon(
              onPressed: _goToStep2,
              icon: const Icon(Icons.arrow_forward_rounded, size: 16, color: Colors.white),
              label: const Text('Proceed to Step 2 (Summary & Save)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryColor,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            )
          else
            BomAnimatedSuccessButton(
              status: _saveStatus,
              onPressed: _handleFinalSave,
              idleText: 'Save Material Receipt (F1)',
              loadingText: 'Persisting MRN...',
              successText: 'Receipt Saved Successfully!',
              height: 42,
              fontSize: 12.5,
              borderRadius: BorderRadius.circular(10),
            ),
        ],
      ),
    );
  }

  // Floating Arrow Builder
  Widget _buildFloatingArrow(IconData icon, VoidCallback onTap) {
    return Material(
      color: Colors.white,
      elevation: 4,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFCBD5E1)),
          ),
          child: Icon(icon, size: 14, color: AppColors.primaryColor),
        ),
      ),
    );
  }

  // Input Field Helper
  Widget _buildInputField(
    String label,
    TextEditingController controller, {
    bool readOnly = false,
    String? hintText,
    Color? highlightColor,
    VoidCallback? onTap,
    TextInputType? keyboardType,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
        const SizedBox(height: 4),
        SizedBox(
          height: 36,
          child: TextField(
            controller: controller,
            readOnly: readOnly,
            onTap: onTap,
            keyboardType: keyboardType,
            style: TextStyle(
              fontSize: 12,
              fontWeight: highlightColor != null ? FontWeight.w800 : (readOnly ? FontWeight.w600 : FontWeight.normal),
              color: highlightColor ?? (readOnly ? const Color(0xFF334155) : const Color(0xFF0F172A)),
            ),
            decoration: InputDecoration(
              hintText: hintText,
              filled: true,
              fillColor: readOnly ? const Color(0xFFF1F5F9) : Colors.white,
              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDatePickerField(String label, DateTime date, VoidCallback onTap) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
        const SizedBox(height: 4),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFCBD5E1)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(_fmtDate(date), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF0F172A))),
                const Icon(Icons.calendar_today_rounded, size: 14, color: AppColors.primaryColor),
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
        Text(label, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
        const SizedBox(height: 4),
        SizedBox(
          height: 36,
          child: DropdownButtonFormField<T>(
            isExpanded: true,
            initialValue: value,
            items: items,
            onChanged: onChanged,
            decoration: InputDecoration(
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
            ),
          ),
        ),
      ],
    );
  }
}

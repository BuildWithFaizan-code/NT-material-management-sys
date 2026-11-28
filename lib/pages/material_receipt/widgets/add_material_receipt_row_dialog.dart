import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../design/app_colors.dart';
import '../material_receipt_models.dart';
import '../material_receipt_service.dart';
import 'material_receipt_item_lookup_modal.dart';

/// Modal dialog for adding or editing a single line item in Material Receipt Note (ROWM).
/// Strict 1:1 Column-to-Field parity based on the selected Mode ('DIRECT', 'AGAINST PO', 'GATE ENTRY').
class AddMaterialReceiptRowDialog extends StatefulWidget {
  final String mode; // 'DIRECT', 'AGAINST PO', 'GATE ENTRY'
  final MaterialReceiptLookups lookups;
  final MaterialReceiptLineItem? existingItem;
  final int nextSrNo;
  final MaterialReceiptService service;

  const AddMaterialReceiptRowDialog({
    super.key,
    required this.mode,
    required this.lookups,
    this.existingItem,
    required this.nextSrNo,
    required this.service,
  });

  @override
  State<AddMaterialReceiptRowDialog> createState() => _AddMaterialReceiptRowDialogState();
}

class _AddMaterialReceiptRowDialogState extends State<AddMaterialReceiptRowDialog> {
  // Mode-specific leading fields
  final _pIdCtrl = TextEditingController(text: '0');
  final _gIdCtrl = TextEditingController(text: '0');
  final _poNoCtrl = TextEditingController();
  final _geNoCtrl = TextEditingController();
  final _ordQtyCtrl = TextEditingController(text: '0.00');
  final _pendQtyCtrl = TextEditingController(text: '0.00');

  // Item Identification
  final _itemCodeCtrl = TextEditingController();
  final _itemNameCtrl = TextEditingController();
  int _uom = 0;
  final _unitNameCtrl = TextEditingController();
  final _matHsnCtrl = TextEditingController();
  final _mergeNoCtrl = TextEditingController();
  final _shadeCtrl = TextEditingController(text: '*');
  final _makeCtrl = TextEditingController();
  final _gradeCtrl = TextEditingController();
  int _deptCode = 1;
  int _khCode = 0;

  // Quantities & Conversion
  final _chlnQtyCtrl = TextEditingController(text: '0.00');
  final _accQtyCtrl = TextEditingController(text: '0.00');
  final _accPcsCtrl = TextEditingController(text: '0');
  final _accCopsCtrl = TextEditingController(text: '0');
  final _shortQtyCtrl = TextEditingController(text: '0.00');
  final _rejQtyCtrl = TextEditingController(text: '0.00');
  int _convUom = 0;
  final _convUnitCtrl = TextEditingController();
  final _convQtyCtrl = TextEditingController(text: '0.00');
  double _conversionFactor = 1.0;

  // Rate, Discounts & Values
  final _rateCtrl = TextEditingController(text: '0.00');
  final _discPerCtrl = TextEditingController(text: '0.00');
  final _discRsCtrl = TextEditingController(text: '0.00');
  final _amtCtrl = TextEditingController(text: '0.00');

  // Duties & Allocations
  final _othersCtrl = TextEditingController(text: '0.00');
  final _freightCtrl = TextEditingController(text: '0.00');
  final _insuranceCtrl = TextEditingController(text: '0.00');

  // Taxes
  final _cgPerCtrl = TextEditingController(text: '0.00');
  final _sgPerCtrl = TextEditingController(text: '0.00');
  final _igPerCtrl = TextEditingController(text: '0.00');

  // Remarks
  final _remarksCtrl = TextEditingController();

  List<String> _shadesList = [];
  bool _isLoadingShades = false;

  @override
  void initState() {
    super.initState();
    _initDefaults();
    _loadShades();
  }

  void _initDefaults() {
    if (widget.lookups.departments.isNotEmpty) {
      _deptCode = widget.lookups.departments.first.code;
    }
    if (widget.lookups.costCenters.isNotEmpty) {
      _khCode = widget.lookups.costCenters.first.code;
    }

    if (widget.existingItem != null) {
      final it = widget.existingItem!;
      _pIdCtrl.text = it.mrdPId.toString();
      _gIdCtrl.text = it.mrdGId.toString();
      _poNoCtrl.text = it.poNo1;
      _geNoCtrl.text = it.geNo;
      _ordQtyCtrl.text = it.ordQty.toStringAsFixed(2);
      _pendQtyCtrl.text = it.pendQty.toStringAsFixed(2);

      _itemCodeCtrl.text = it.itemCode;
      _itemNameCtrl.text = it.itemName;
      _uom = it.uom;
      _unitNameCtrl.text = it.unitName;
      _matHsnCtrl.text = it.matHsn;
      _mergeNoCtrl.text = it.mrgNo;
      _shadeCtrl.text = it.shade;
      _makeCtrl.text = it.makeName ?? '';
      _gradeCtrl.text = it.mrdGrad;
      _deptCode = it.mrdDepCode;
      _khCode = it.khCode ?? (widget.lookups.costCenters.isNotEmpty ? widget.lookups.costCenters.first.code : 0);

      _chlnQtyCtrl.text = it.chlnQty.toStringAsFixed(2);
      _accQtyCtrl.text = it.accQty.toStringAsFixed(2);
      _accPcsCtrl.text = it.accPcs.toStringAsFixed(0);
      _accCopsCtrl.text = it.accCops.toStringAsFixed(0);
      _shortQtyCtrl.text = it.shortQty.toStringAsFixed(2);
      _rejQtyCtrl.text = it.rejQty.toStringAsFixed(2);
      _convUom = it.convUom;
      _convUnitCtrl.text = it.convUnitName ?? '';
      _convQtyCtrl.text = it.convQty.toStringAsFixed(2);

      _rateCtrl.text = it.rate.toStringAsFixed(2);
      _discRsCtrl.text = it.disc.toStringAsFixed(2);
      _amtCtrl.text = it.amt.toStringAsFixed(2);

      _othersCtrl.text = it.others.toStringAsFixed(2);
      _freightCtrl.text = it.freight.toStringAsFixed(2);
      _insuranceCtrl.text = it.insurance.toStringAsFixed(2);

      _cgPerCtrl.text = it.cgPer.toStringAsFixed(2);
      _sgPerCtrl.text = it.sgPer.toStringAsFixed(2);
      _igPerCtrl.text = it.igPer.toStringAsFixed(2);

      _remarksCtrl.text = it.mrdRemark;
    }
  }

  Future<void> _loadShades() async {
    setState(() => _isLoadingShades = true);
    try {
      final shades = await widget.service.fetchShades();
      if (mounted) {
        setState(() {
          _shadesList = shades;
          _isLoadingShades = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingShades = false);
    }
  }

  void _recalc() {
    final chlnQty = double.tryParse(_chlnQtyCtrl.text.trim()) ?? 0.0;
    final accQty = double.tryParse(_accQtyCtrl.text.trim()) ?? 0.0;
    final rate = double.tryParse(_rateCtrl.text.trim()) ?? 0.0;
    final discRs = double.tryParse(_discRsCtrl.text.trim()) ?? 0.0;

    // Short Qty
    final shortQty = (chlnQty > accQty) ? (chlnQty - accQty) : 0.0;
    _shortQtyCtrl.text = shortQty.toStringAsFixed(2);

    // Conv Qty
    if (_conversionFactor > 0 && accQty > 0) {
      final convQty = accQty * _conversionFactor;
      _convQtyCtrl.text = convQty.toStringAsFixed(2);
    }

    // Gross Amount
    double gross = accQty * rate;
    double net = gross - discRs;
    if (net < 0) net = 0.0;
    _amtCtrl.text = net.toStringAsFixed(2);

    setState(() {});
  }

  void _onDiscPerChanged(String val) {
    final per = double.tryParse(val) ?? 0.0;
    final accQty = double.tryParse(_accQtyCtrl.text.trim()) ?? 0.0;
    final rate = double.tryParse(_rateCtrl.text.trim()) ?? 0.0;
    final gross = accQty * rate;
    if (gross > 0 && per >= 0) {
      final discAmt = gross * (per / 100.0);
      _discRsCtrl.text = discAmt.toStringAsFixed(2);
    }
    _recalc();
  }

  Future<void> _openItemLookup() async {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => MaterialReceiptItemLookupModal(
        service: widget.service,
        onSelect: (selected) {
          if (!mounted) return;
          setState(() {
            _itemCodeCtrl.text = selected.itemCode;
            _itemNameCtrl.text = selected.itemName;
            _uom = selected.unitCode;
            _unitNameCtrl.text = selected.unitName;
            _matHsnCtrl.text = selected.hsn;
            if (selected.shade.isNotEmpty) _shadeCtrl.text = selected.shade;
            if (selected.grade.isNotEmpty) _gradeCtrl.text = selected.grade;
            if (selected.brand.isNotEmpty) _makeCtrl.text = selected.brand;
            if (selected.mrp > 0) _rateCtrl.text = selected.mrp.toStringAsFixed(2);

            _convUom = selected.secUCode;
            _convUnitCtrl.text = selected.secUnit;
            _conversionFactor = selected.conversion > 0 ? selected.conversion : 1.0;

            // Split Tax Slab
            if (selected.taxSlab > 0) {
              final half = selected.taxSlab / 2.0;
              _cgPerCtrl.text = half.toStringAsFixed(2);
              _sgPerCtrl.text = half.toStringAsFixed(2);
              _igPerCtrl.text = '0.00';
            }
          });
          _recalc();
        },
      ),
    );
  }

  void _onSave() {
    if (_itemCodeCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an item code'), backgroundColor: AppColors.error),
      );
      return;
    }

    final chlnQty = double.tryParse(_chlnQtyCtrl.text.trim()) ?? 0.0;
    final accQty = double.tryParse(_accQtyCtrl.text.trim()) ?? 0.0;
    final rate = double.tryParse(_rateCtrl.text.trim()) ?? 0.0;
    final disc = double.tryParse(_discRsCtrl.text.trim()) ?? 0.0;
    final amt = double.tryParse(_amtCtrl.text.trim()) ?? 0.0;

    final result = MaterialReceiptLineItem(
      mrdSrNo: widget.existingItem?.mrdSrNo ?? widget.nextSrNo,
      mrdPId: int.tryParse(_pIdCtrl.text.trim()) ?? 0,
      mrdGId: int.tryParse(_gIdCtrl.text.trim()) ?? 0,
      itemCode: _itemCodeCtrl.text.trim(),
      itemName: _itemNameCtrl.text.trim(),
      uom: _uom,
      unitName: _unitNameCtrl.text.trim(),
      matHsn: _matHsnCtrl.text.trim(),
      ordQty: double.tryParse(_ordQtyCtrl.text.trim()) ?? 0.0,
      pendQty: double.tryParse(_pendQtyCtrl.text.trim()) ?? 0.0,
      chlnQty: chlnQty,
      accPcs: double.tryParse(_accPcsCtrl.text.trim()) ?? 0.0,
      accCops: double.tryParse(_accCopsCtrl.text.trim()) ?? 0.0,
      accQty: accQty,
      shortQty: double.tryParse(_shortQtyCtrl.text.trim()) ?? 0.0,
      rejQty: double.tryParse(_rejQtyCtrl.text.trim()) ?? 0.0,
      rate: rate,
      disc: disc,
      amt: amt,
      others: double.tryParse(_othersCtrl.text.trim()) ?? 0.0,
      freight: double.tryParse(_freightCtrl.text.trim()) ?? 0.0,
      insurance: double.tryParse(_insuranceCtrl.text.trim()) ?? 0.0,
      totAssVal: amt,
      poNo1: _poNoCtrl.text.trim(),
      khCode: _khCode,
      khName: widget.lookups.costCenters.firstWhere((c) => c.code == _khCode, orElse: () => const ReceiptDropdownItem(code: 0, name: '')).name,
      geNo: _geNoCtrl.text.trim(),
      mrgNo: _mergeNoCtrl.text.trim(),
      shade: _shadeCtrl.text.trim().isEmpty ? '*' : _shadeCtrl.text.trim(),
      mrdGrad: _gradeCtrl.text.trim(),
      mrdRemark: _remarksCtrl.text.trim(),
      mrdMakeId: 0,
      makeName: _makeCtrl.text.trim(),
      mrdDepCode: _deptCode,
      departmentName: widget.lookups.departments.firstWhere((d) => d.code == _deptCode, orElse: () => const ReceiptDropdownItem(code: 0, name: '')).name,
      cgPer: double.tryParse(_cgPerCtrl.text.trim()) ?? 0.0,
      cgAmt: amt * ((double.tryParse(_cgPerCtrl.text.trim()) ?? 0.0) / 100.0),
      sgPer: double.tryParse(_sgPerCtrl.text.trim()) ?? 0.0,
      sgAmt: amt * ((double.tryParse(_sgPerCtrl.text.trim()) ?? 0.0) / 100.0),
      igPer: double.tryParse(_igPerCtrl.text.trim()) ?? 0.0,
      igAmt: amt * ((double.tryParse(_igPerCtrl.text.trim()) ?? 0.0) / 100.0),
      convUom: _convUom,
      convUnitName: _convUnitCtrl.text.trim(),
      convQty: double.tryParse(_convQtyCtrl.text.trim()) ?? 0.0,
      tcsPer: 0.0,
      tcsAmt: 0.0,
      goodsType: '',
      tolPer: 0.0,
      boxICode: '',
      copsICode: '',
    );

    Navigator.of(context).pop(result);
  }

  @override
  void dispose() {
    _pIdCtrl.dispose();
    _gIdCtrl.dispose();
    _poNoCtrl.dispose();
    _geNoCtrl.dispose();
    _ordQtyCtrl.dispose();
    _pendQtyCtrl.dispose();
    _itemCodeCtrl.dispose();
    _itemNameCtrl.dispose();
    _unitNameCtrl.dispose();
    _matHsnCtrl.dispose();
    _mergeNoCtrl.dispose();
    _shadeCtrl.dispose();
    _makeCtrl.dispose();
    _gradeCtrl.dispose();
    _chlnQtyCtrl.dispose();
    _accQtyCtrl.dispose();
    _accPcsCtrl.dispose();
    _accCopsCtrl.dispose();
    _shortQtyCtrl.dispose();
    _rejQtyCtrl.dispose();
    _convUnitCtrl.dispose();
    _convQtyCtrl.dispose();
    _rateCtrl.dispose();
    _discPerCtrl.dispose();
    _discRsCtrl.dispose();
    _amtCtrl.dispose();
    _othersCtrl.dispose();
    _freightCtrl.dispose();
    _insuranceCtrl.dispose();
    _cgPerCtrl.dispose();
    _sgPerCtrl.dispose();
    _igPerCtrl.dispose();
    _remarksCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isPoMode = widget.mode == 'AGAINST PO';
    final isGeMode = widget.mode == 'GATE ENTRY';

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      child: Container(
        width: 950,
        constraints: const BoxConstraints(maxHeight: 700),
        decoration: BoxDecoration(
          color: AppColors.surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.tableBorder, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: AppColors.neutralDark.withValues(alpha: 0.16),
              blurRadius: 30,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Mode-Specific Leading Section
                    if (isPoMode || isGeMode) ...[
                      _buildSectionTitle(
                        isPoMode ? 'Purchase Order Tracking Reference' : 'Gate Entry Tracking Reference',
                        Icons.link_rounded,
                      ),
                      const SizedBox(height: 10),
                      _buildModeSpecificRow(isPoMode, isGeMode),
                      const SizedBox(height: 18),
                    ],

                    // Section 1: Item Identification
                    _buildSectionTitle('Item Identification & Master Classification', Icons.inventory_2_outlined),
                    const SizedBox(height: 10),
                    _buildItemIdentificationGrid(),

                    const SizedBox(height: 18),

                    // Section 2: Quantities, Verification & Conversions
                    _buildSectionTitle('Challan, Acceptance, Shortage & Conversion', Icons.calculate_outlined),
                    const SizedBox(height: 10),
                    _buildQuantitiesGrid(),

                    const SizedBox(height: 18),

                    // Section 3: Pricing, Discount, Duties & Allocations
                    _buildSectionTitle('Rate, Discount, Taxes & Row Charges', Icons.payments_outlined),
                    const SizedBox(height: 10),
                    _buildPricingGrid(),

                    const SizedBox(height: 18),

                    // Section 4: Remarks
                    _buildSectionTitle('Row Remarks & Notes', Icons.notes_rounded),
                    const SizedBox(height: 8),
                    _buildRemarksRow(),
                  ],
                ),
              ),
            ),
            _buildFooter(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
      decoration: const BoxDecoration(
        color: AppColors.tableHeaderBg,
        borderRadius: BorderRadius.only(topLeft: Radius.circular(16), topRight: Radius.circular(16)),
        border: Border(bottom: BorderSide(color: AppColors.tableBorder)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primaryColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.playlist_add_rounded, color: AppColors.primaryColor, size: 20),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.existingItem != null ? 'Edit Line Item (Sr #${widget.existingItem!.mrdSrNo})' : 'Add Line Item (Sr #${widget.nextSrNo})',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.neutralDark),
              ),
              const SizedBox(height: 2),
              Text(
                'Active Mode: ${widget.mode} • Strict 1:1 Column Alignment',
                style: const TextStyle(fontSize: 11, color: AppColors.slateMuted),
              ),
            ],
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.primaryColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppColors.primaryColor.withValues(alpha: 0.2)),
            ),
            child: Text(
              widget.mode,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.primaryColor),
            ),
          ),
          const SizedBox(width: 12),
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded, color: AppColors.neutralDark, size: 18),
            tooltip: 'Cancel',
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.primaryColor),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.neutralDark),
        ),
      ],
    );
  }

  Widget _buildModeSpecificRow(bool isPoMode, bool isGeMode) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.tableRowHover,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.tableBorder),
      ),
      child: Row(
        children: [
          if (isPoMode) ...[
            Expanded(
              child: _buildTextField('PO Line ID (PID)', _pIdCtrl, readOnly: true),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: _buildTextField('PO Number', _poNoCtrl, readOnly: true),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildTextField('Ord Qty', _ordQtyCtrl, isNumeric: true, readOnly: true),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildTextField('Rem / Pend Qty', _pendQtyCtrl, isNumeric: true, readOnly: true),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: _buildTextField('Gate Entry Ref', _geNoCtrl),
            ),
          ] else if (isGeMode) ...[
            Expanded(
              child: _buildTextField('GE Line ID (GID)', _gIdCtrl, readOnly: true),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: _buildTextField('Gate Entry Number', _geNoCtrl, readOnly: true),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildItemIdentificationGrid() {
    return Column(
      children: [
        Row(
          children: [
            // Item Code with Lookup Button
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Item Code *', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.slateMuted)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 36,
                          child: TextField(
                            controller: _itemCodeCtrl,
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                            decoration: InputDecoration(
                              hintText: 'Code',
                              filled: true,
                              fillColor: AppColors.tableRowHover,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.tableBorder)),
                              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.tableBorder)),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      ElevatedButton(
                        onPressed: _openItemLookup,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          minimumSize: const Size(40, 36),
                        ),
                        child: const Text('***', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),

            // Item Name
            Expanded(
              flex: 5,
              child: _buildTextField('Item Description *', _itemNameCtrl),
            ),
            const SizedBox(width: 12),

            // UQC / Unit
            Expanded(
              flex: 2,
              child: _buildTextField('UQC / Unit', _unitNameCtrl, readOnly: true),
            ),
            const SizedBox(width: 12),

            // HSN
            Expanded(
              flex: 2,
              child: _buildTextField('HSN Code', _matHsnCtrl),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            // Department
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Department', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.slateMuted)),
                  const SizedBox(height: 4),
                  DropdownButtonFormField<int>(
                    isExpanded: true,
                    initialValue: widget.lookups.departments.any((d) => d.code == _deptCode) ? _deptCode : null,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: AppColors.tableRowHover,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.tableBorder)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.tableBorder)),
                    ),
                    items: widget.lookups.departments.map((d) {
                      return DropdownMenuItem<int>(
                        value: d.code,
                        child: Text(d.name, style: const TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _deptCode = val);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),

            // Cost Center (Khata)
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Cost Center (Khata)', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.slateMuted)),
                  const SizedBox(height: 4),
                  DropdownButtonFormField<int>(
                    isExpanded: true,
                    initialValue: widget.lookups.costCenters.any((c) => c.code == _khCode) ? _khCode : null,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: AppColors.tableRowHover,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.tableBorder)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.tableBorder)),
                    ),
                    items: widget.lookups.costCenters.map((c) {
                      return DropdownMenuItem<int>(
                        value: c.code,
                        child: Text(c.name, style: const TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _khCode = val);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),

            // Merge No
            Expanded(
              flex: 2,
              child: _buildTextField('Merge No', _mergeNoCtrl),
            ),
            const SizedBox(width: 12),

            // Shade
            Expanded(
              flex: 2,
              child: _buildShadeField(),
            ),
            const SizedBox(width: 12),

            // Make
            Expanded(
              flex: 2,
              child: _buildTextField('Make / Brand', _makeCtrl),
            ),
            const SizedBox(width: 12),

            // Grade
            Expanded(
              flex: 2,
              child: _buildTextField('Grade', _gradeCtrl),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildShadeField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Shade', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.slateMuted)),
            if (_isLoadingShades)
              const SizedBox(
                width: 10,
                height: 10,
                child: CircularProgressIndicator(strokeWidth: 1.5, color: AppColors.primaryColor),
              ),
          ],
        ),
        const SizedBox(height: 4),
        _shadesList.isNotEmpty
            ? DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _shadesList.contains(_shadeCtrl.text.trim()) ? _shadeCtrl.text.trim() : null,
                decoration: InputDecoration(
                  hintText: _shadeCtrl.text.isNotEmpty ? _shadeCtrl.text : '*',
                  filled: true,
                  fillColor: AppColors.tableRowHover,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.tableBorder)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.tableBorder)),
                ),
                items: _shadesList.map((s) {
                  return DropdownMenuItem<String>(
                    value: s,
                    child: Text(s, style: const TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _shadeCtrl.text = val);
                },
              )
            : _buildTextField('Shade', _shadeCtrl),
      ],
    );
  }

  Widget _buildQuantitiesGrid() {
    return Row(
      children: [
        // Challan Qty
        Expanded(
          child: _buildTextField('Challan Qty *', _chlnQtyCtrl, isNumeric: true, onChanged: (_) => _recalc()),
        ),
        const SizedBox(width: 10),

        // Accepted Qty
        Expanded(
          child: _buildTextField('Accepted Qty *', _accQtyCtrl, isNumeric: true, onChanged: (_) => _recalc()),
        ),
        const SizedBox(width: 10),

        // Acc Nos / Pcs
        Expanded(
          child: _buildTextField('Acc. Nos / Pcs', _accPcsCtrl, isNumeric: true),
        ),
        const SizedBox(width: 10),

        // Acc Cops
        Expanded(
          child: _buildTextField('Acc. Cops', _accCopsCtrl, isNumeric: true),
        ),
        const SizedBox(width: 10),

        // Short Qty (Auto calculated)
        Expanded(
          child: _buildTextField('Shortage Qty', _shortQtyCtrl, isNumeric: true, readOnly: true, textColor: AppColors.error),
        ),
        const SizedBox(width: 10),

        // Rejected Qty
        Expanded(
          child: _buildTextField('Rejected Qty', _rejQtyCtrl, isNumeric: true),
        ),
        const SizedBox(width: 10),

        // Conv Unit
        Expanded(
          child: _buildTextField('Conv. Unit', _convUnitCtrl, readOnly: true),
        ),
        const SizedBox(width: 10),

        // Conv Qty
        Expanded(
          child: _buildTextField('Conv. Qty', _convQtyCtrl, isNumeric: true),
        ),
      ],
    );
  }

  Widget _buildPricingGrid() {
    return Column(
      children: [
        Row(
          children: [
            // Rate
            Expanded(
              flex: 2,
              child: _buildTextField('Rate (₹) *', _rateCtrl, isNumeric: true, onChanged: (_) => _recalc()),
            ),
            const SizedBox(width: 10),

            // Disc %
            Expanded(
              flex: 2,
              child: _buildTextField('Disc %', _discPerCtrl, isNumeric: true, onChanged: _onDiscPerChanged),
            ),
            const SizedBox(width: 10),

            // Disc Rs
            Expanded(
              flex: 2,
              child: _buildTextField('Disc (₹)', _discRsCtrl, isNumeric: true, onChanged: (_) => _recalc()),
            ),
            const SizedBox(width: 10),

            // Row Amount
            Expanded(
              flex: 3,
              child: _buildTextField('Net Amount (₹)', _amtCtrl, isNumeric: true, readOnly: true, textColor: AppColors.primaryColor, isBold: true),
            ),
            const SizedBox(width: 10),

            // CGST %
            Expanded(
              flex: 2,
              child: _buildTextField('CGST %', _cgPerCtrl, isNumeric: true),
            ),
            const SizedBox(width: 10),

            // SGST %
            Expanded(
              flex: 2,
              child: _buildTextField('SGST %', _sgPerCtrl, isNumeric: true),
            ),
            const SizedBox(width: 10),

            // IGST %
            Expanded(
              flex: 2,
              child: _buildTextField('IGST %', _igPerCtrl, isNumeric: true),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            // Freight Allocation
            Expanded(
              child: _buildTextField('Freight (Allocated ₹)', _freightCtrl, isNumeric: true),
            ),
            const SizedBox(width: 12),

            // Insurance Allocation
            Expanded(
              child: _buildTextField('Insurance (Allocated ₹)', _insuranceCtrl, isNumeric: true),
            ),
            const SizedBox(width: 12),

            // Others Allocation
            Expanded(
              child: _buildTextField('Others (Allocated ₹)', _othersCtrl, isNumeric: true),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildRemarksRow() {
    return SizedBox(
      height: 38,
      child: TextField(
        controller: _remarksCtrl,
        style: const TextStyle(fontSize: 12),
        decoration: InputDecoration(
          hintText: 'Enter row-level remarks or processing notes...',
          filled: true,
          fillColor: AppColors.tableRowHover,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.tableBorder)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.tableBorder)),
        ),
      ),
    );
  }

  Widget _buildTextField(
    String label,
    TextEditingController ctrl, {
    bool isNumeric = false,
    bool readOnly = false,
    Color? textColor,
    bool isBold = false,
    ValueChanged<String>? onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.slateMuted)),
        const SizedBox(height: 4),
        SizedBox(
          height: 36,
          child: TextField(
            controller: ctrl,
            readOnly: readOnly,
            onChanged: onChanged,
            keyboardType: isNumeric ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
            inputFormatters: isNumeric ? [FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}'))] : null,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isBold ? FontWeight.w900 : (readOnly ? FontWeight.w600 : FontWeight.bold),
              color: textColor ?? (readOnly ? AppColors.neutralDark.withValues(alpha: 0.8) : AppColors.neutralDark),
            ),
            decoration: InputDecoration(
              filled: true,
              fillColor: readOnly ? AppColors.tableBorder.withValues(alpha: 0.3) : AppColors.tableRowHover,
              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.tableBorder)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.tableBorder)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.primaryColor, width: 1.5)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFooter() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
      decoration: const BoxDecoration(
        color: AppColors.tableHeaderBg,
        borderRadius: BorderRadius.only(bottomLeft: Radius.circular(16), bottomRight: Radius.circular(16)),
        border: Border(top: BorderSide(color: AppColors.tableBorder)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              side: const BorderSide(color: AppColors.tableBorder),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Cancel', style: TextStyle(color: AppColors.neutralDark, fontWeight: FontWeight.bold, fontSize: 12)),
          ),
          const SizedBox(width: 12),
          ElevatedButton.icon(
            onPressed: _onSave,
            icon: const Icon(Icons.check_rounded, size: 16),
            label: Text(widget.existingItem != null ? 'Update Row' : 'Add to Grid', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );
  }
}

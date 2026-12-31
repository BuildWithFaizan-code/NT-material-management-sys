import 'package:flutter/material.dart';
import '../../../design/app_colors.dart';
import '../gate_entry_models.dart';
import '../gate_entry_service.dart';
import 'gate_entry_item_lookup_modal.dart';
import 'gate_entry_po_selection_modal.dart';

/// Medium Add/Edit Row Modal with STRICT 1:1 column-to-field parity:
/// - Direct Mode: 8 fields (Srl., P_ID, Item_Code, Item Name, UQC, Department, Merge_No, Qty)
/// - PO Mode: 11 fields (Srl., P_ID, PO No., Item_Code, Item Name, UQC, Department, Merge_No, PO.Qty, Pend. Qty, Qty)
/// - Inter Company Mode: 10 fields (Srl., P_ID, PO No., Item_Code, Item Name, UQC, Department, Merge_No, PO.Qty, Pend. Qty)
/// - LR Mode: 8 fields (Srl., P_ID, Item_Code, Item Name, UQC, Department, Merge_No, Qty)
class AddGateEntryRowDialog extends StatefulWidget {
  final String mode;
  final int nextSrNo;
  final GateEntryLine? initialLine;
  final List<GateEntryLookupItem> departments;
  final GateEntryService service;
  final int? filterPartyCode;
  final ValueChanged<GateEntryPendingPoSummary>? onSupplierSelected;
  final ValueChanged<GateEntryPoSelectionResult>? onPoMultiSelected;

  const AddGateEntryRowDialog({
    super.key,
    required this.mode,
    required this.nextSrNo,
    this.initialLine,
    required this.departments,
    required this.service,
    this.filterPartyCode,
    this.onSupplierSelected,
    this.onPoMultiSelected,
  });

  @override
  State<AddGateEntryRowDialog> createState() => _AddGateEntryRowDialogState();
}

class _AddGateEntryRowDialogState extends State<AddGateEntryRowDialog> {
  late final TextEditingController _srNoCtrl;
  late final TextEditingController _pIdCtrl;
  late final TextEditingController _poNoCtrl;
  late final TextEditingController _itemCodeCtrl;
  late final TextEditingController _itemNameCtrl;
  late final TextEditingController _uqcCtrl;
  late final TextEditingController _mergeNoCtrl;
  late final TextEditingController _poQtyCtrl;
  late final TextEditingController _pendQtyCtrl;
  late final TextEditingController _qtyCtrl;

  int _uomCode = 0;
  int _selectedKhCode = 0;
  String _selectedDeptName = '';
  String? _validationError;

  bool get _hasPoFields => GateEntryModeSchema.hasPoColumn(widget.mode);
  bool get _hasPoQtyFields => GateEntryModeSchema.hasPoQtyColumns(widget.mode);
  bool get _hasQtyField => GateEntryModeSchema.hasQtyInputColumn(widget.mode);

  @override
  void initState() {
    super.initState();
    final line = widget.initialLine;
    _srNoCtrl = TextEditingController(text: '${line?.srNo ?? widget.nextSrNo}');
    _pIdCtrl = TextEditingController(text: '${line?.pId ?? 0}');
    _poNoCtrl = TextEditingController(text: line?.poNo ?? '');
    _itemCodeCtrl = TextEditingController(text: line?.itemCode ?? '');
    _itemNameCtrl = TextEditingController(text: line?.itemName ?? '');
    _uqcCtrl = TextEditingController(text: line?.uqc ?? '');
    _mergeNoCtrl = TextEditingController(text: line?.mergeNo ?? '');
    _poQtyCtrl = TextEditingController(text: line != null ? line.poQty.toStringAsFixed(2) : '0.00');
    _pendQtyCtrl = TextEditingController(text: line != null ? line.pendQty.toStringAsFixed(2) : '0.00');
    _qtyCtrl = TextEditingController(
      text: line != null && line.qty > 0 ? line.qty.toStringAsFixed(2) : '',
    );

    _uomCode = line?.uom ?? 0;
    if (line != null && line.khCode > 0) {
      _selectedKhCode = line.khCode;
      _selectedDeptName = line.departmentName;
    } else if (widget.departments.isNotEmpty) {
      _selectedKhCode = widget.departments.first.id;
      _selectedDeptName = widget.departments.first.name;
    }
  }

  @override
  void dispose() {
    _srNoCtrl.dispose();
    _pIdCtrl.dispose();
    _poNoCtrl.dispose();
    _itemCodeCtrl.dispose();
    _itemNameCtrl.dispose();
    _uqcCtrl.dispose();
    _mergeNoCtrl.dispose();
    _poQtyCtrl.dispose();
    _pendQtyCtrl.dispose();
    _qtyCtrl.dispose();
    super.dispose();
  }

  void _openPoLookup() {
    showDialog(
      context: context,
      builder: (_) => GateEntryPoSelectionModal(
        service: widget.service,
        filterPartyCode: widget.filterPartyCode,
        onConfirm: (result) {
          if (result.selectedLines.isEmpty) return;

          // If adding a new row and user selected multiple PO items, pass all directly to parent grid
          if (widget.initialLine == null &&
              result.selectedLines.length > 1 &&
              widget.onPoMultiSelected != null) {
            widget.onPoMultiSelected!(result);
            if (mounted) Navigator.of(context).pop();
            return;
          }

          final poLine = result.selectedLines.first;
          widget.onSupplierSelected?.call(result.poSummary);

          setState(() {
            _pIdCtrl.text = '${poLine.pId}';
            _poNoCtrl.text = poLine.poNo;
            _itemCodeCtrl.text = poLine.itemCode;
            _itemNameCtrl.text = poLine.itemName;
            _uqcCtrl.text = poLine.unitName;
            _uomCode = poLine.unitCode;
            if (poLine.khCode > 0) {
              _selectedKhCode = poLine.khCode;
              _selectedDeptName = poLine.departmentName;
            }
            _mergeNoCtrl.text = poLine.mergeNo;
            _poQtyCtrl.text = poLine.poQty.toStringAsFixed(2);
            _pendQtyCtrl.text = poLine.pendQty.toStringAsFixed(2);
            _qtyCtrl.text = poLine.pendQty.toStringAsFixed(2);
            _validationError = null;
          });
        },
      ),
    );
  }

  void _openItemLookup() {
    showDialog(
      context: context,
      builder: (_) => GateEntryItemLookupModal(
        service: widget.service,
        selectedItemCode: _itemCodeCtrl.text.trim(),
        onSelect: (item) {
          setState(() {
            _itemCodeCtrl.text = item.itemCode;
            _itemNameCtrl.text = item.itemName;
            _uqcCtrl.text = item.unitName;
            _uomCode = item.unitCode;
            _validationError = null;
          });
        },
      ),
    );
  }

  void _submit() {
    final itemCode = _itemCodeCtrl.text.trim();
    final itemName = _itemNameCtrl.text.trim();
    final poQty = double.tryParse(_poQtyCtrl.text.trim()) ?? 0.0;
    final pendQty = double.tryParse(_pendQtyCtrl.text.trim()) ?? 0.0;
    final qty = _hasQtyField ? (double.tryParse(_qtyCtrl.text.trim()) ?? 0.0) : pendQty;

    if (itemCode.isEmpty) {
      setState(() => _validationError = 'Please select an Item Code from the item catalog.');
      return;
    }
    if (_hasQtyField && qty <= 0) {
      setState(() => _validationError = 'Quantity (Qty) must be greater than 0.');
      return;
    }
    if (!_hasQtyField && pendQty <= 0) {
      setState(() => _validationError = 'Pending Quantity (Pend. Qty) must be greater than 0.');
      return;
    }
    if (widget.mode == 'PO' && pendQty > 0 && qty > pendQty + 0.0001) {
      setState(() => _validationError = 'Received Qty ($qty) cannot exceed Pending Qty (${pendQty.toStringAsFixed(2)}).');
      return;
    }

    final result = GateEntryLine(
      srNo: int.tryParse(_srNoCtrl.text.trim()) ?? widget.nextSrNo,
      pId: int.tryParse(_pIdCtrl.text.trim()) ?? 0,
      poNo: _hasPoFields ? _poNoCtrl.text.trim() : '',
      itemCode: itemCode,
      itemName: itemName,
      uom: _uomCode,
      uqc: _uqcCtrl.text.trim(),
      khCode: _selectedKhCode,
      departmentName: _selectedDeptName,
      mergeNo: _mergeNoCtrl.text.trim(),
      poQty: _hasPoQtyFields ? poQty : 0.0,
      pendQty: _hasPoQtyFields ? pendQty : 0.0,
      qty: qty,
    );

    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.initialLine != null;
    final colCount = GateEntryModeSchema.columnsForMode(widget.mode).length;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      child: Container(
        width: 720,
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
            mainAxisSize: MainAxisSize.min,
            children: [
              // Modal Header
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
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
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        isEdit ? Icons.edit_note_rounded : Icons.add_box_outlined,
                        color: AppColors.primaryColor,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isEdit ? 'Edit Line Item Row' : 'Add Line Item Row',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${widget.mode} • Strictly $colCount exact column fields',
                            style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
                      splashRadius: 18,
                    ),
                  ],
                ),
              ),

              // Inline Validation Error
              if (_validationError != null)
                Container(
                  margin: const EdgeInsets.fromLTRB(24, 14, 24, 0),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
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
                          _validationError!,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF991B1B)),
                        ),
                      ),
                    ],
                  ),
                ),

              // Strict Exact Column Form Body
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Row 1: Srl. | P_ID | (PO No. if PO / Inter Company)
                      Row(
                        children: [
                          Expanded(
                            child: _buildTextField(
                              label: 'Srl.',
                              controller: _srNoCtrl,
                              readOnly: true,
                              icon: Icons.tag_rounded,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: _buildTextField(
                              label: 'P_ID',
                              controller: _pIdCtrl,
                              readOnly: _hasPoFields,
                              keyboardType: TextInputType.number,
                              icon: Icons.key_outlined,
                            ),
                          ),
                          if (_hasPoFields) ...[
                            const SizedBox(width: 14),
                            Expanded(
                              flex: 2,
                              child: _buildTextField(
                                label: 'PO No.',
                                controller: _poNoCtrl,
                                readOnly: true,
                                hintText: 'Click to select PO...',
                                icon: Icons.receipt_long_outlined,
                                onTap: _openPoLookup,
                                suffixIcon: IconButton(
                                  onPressed: _openPoLookup,
                                  tooltip: 'Lookup Pending PO',
                                  icon: const Icon(
                                    Icons.search_rounded,
                                    size: 18,
                                    color: AppColors.primaryColor,
                                  ),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Row 2: Item_Code (with Lookup Button) | UQC
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            flex: 3,
                            child: _buildTextField(
                              label: 'Item_Code *',
                              controller: _itemCodeCtrl,
                              readOnly: true,
                              hintText: 'Click Lookup to select Item...',
                              icon: Icons.qr_code_2_rounded,
                              onTap: _openItemLookup,
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            height: 40,
                            child: ElevatedButton.icon(
                              onPressed: _openItemLookup,
                              icon: const Icon(Icons.search_rounded, size: 16, color: Colors.white),
                              label: const Text(
                                'Select Item',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primaryColor,
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            flex: 1,
                            child: _buildTextField(
                              label: 'UQC',
                              controller: _uqcCtrl,
                              readOnly: true,
                              icon: Icons.straighten_rounded,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Row 3: Item Name
                      _buildTextField(
                        label: 'Item Name',
                        controller: _itemNameCtrl,
                        readOnly: true,
                        icon: Icons.inventory_2_outlined,
                      ),
                      const SizedBox(height: 16),

                      // Row 4: Department | Merge_No
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: _buildDepartmentDropdown(),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            flex: 2,
                            child: _buildTextField(
                              label: 'Merge_No',
                              controller: _mergeNoCtrl,
                              hintText: 'Optional merge / lot no.',
                              icon: Icons.merge_type_rounded,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Row 5: Quantities strictly matching mode columns
                      Row(
                        children: [
                          if (_hasPoQtyFields) ...[
                            Expanded(
                              child: _buildTextField(
                                label: 'PO.Qty',
                                controller: _poQtyCtrl,
                                readOnly: widget.mode == 'PO' && (int.tryParse(_pIdCtrl.text) ?? 0) > 0,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                icon: Icons.shopping_cart_outlined,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: _buildTextField(
                                label: 'Pend. Qty',
                                controller: _pendQtyCtrl,
                                readOnly: widget.mode == 'PO' && (int.tryParse(_pIdCtrl.text) ?? 0) > 0,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                icon: Icons.pending_actions_rounded,
                              ),
                            ),
                          ],
                          if (_hasQtyField) ...[
                            if (_hasPoQtyFields) const SizedBox(width: 14),
                            Expanded(
                              child: _buildTextField(
                                label: 'Qty *',
                                controller: _qtyCtrl,
                                autofocus: true,
                                hintText: 'Enter quantity...',
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                icon: Icons.scale_rounded,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // Footer Actions
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                decoration: const BoxDecoration(
                  color: Color(0xFFF8FAFC),
                  border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      onPressed: _submit,
                      icon: Icon(isEdit ? Icons.check_rounded : Icons.add_rounded, size: 18, color: Colors.white),
                      label: Text(
                        isEdit ? 'Update Row' : 'Add Row',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryColor,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 2,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    bool readOnly = false,
    bool autofocus = false,
    String? hintText,
    TextInputType? keyboardType,
    IconData? icon,
    Widget? suffixIcon,
    VoidCallback? onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 40,
          child: TextField(
            controller: controller,
            readOnly: readOnly,
            autofocus: autofocus,
            onTap: onTap,
            mouseCursor: onTap != null ? SystemMouseCursors.click : null,
            keyboardType: keyboardType,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: (readOnly && onTap == null) ? const Color(0xFF475569) : const Color(0xFF0F172A),
            ),
            decoration: InputDecoration(
              prefixIcon: icon != null ? Icon(icon, size: 16, color: const Color(0xFF64748B)) : null,
              suffixIcon: suffixIcon,
              hintText: hintText,
              hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
              filled: true,
              fillColor: (readOnly && onTap == null) ? const Color(0xFFF8FAFC) : Colors.white,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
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

  Widget _buildDepartmentDropdown() {
    final validSelection = widget.departments.any((d) => d.id == _selectedKhCode)
        ? _selectedKhCode
        : (widget.departments.isNotEmpty ? widget.departments.first.id : null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Department',
          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
        ),
        const SizedBox(height: 6),
        Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<int>(
              value: validSelection,
              isExpanded: true,
              items: widget.departments
                  .map(
                    (d) => DropdownMenuItem<int>(
                      value: d.id,
                      child: Text(
                        d.name,
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (val) {
                if (val != null) {
                  final match = widget.departments.firstWhere((d) => d.id == val);
                  setState(() {
                    _selectedKhCode = match.id;
                    _selectedDeptName = match.name;
                  });
                }
              },
            ),
          ),
        ),
      ],
    );
  }
}

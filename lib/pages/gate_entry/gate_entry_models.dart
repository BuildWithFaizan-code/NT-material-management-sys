class GateEntryLookupItem {
  final int id;
  final String code;
  final String name;

  const GateEntryLookupItem({
    required this.id,
    required this.code,
    required this.name,
  });

  factory GateEntryLookupItem.fromJson(Map<String, dynamic> json) {
    return GateEntryLookupItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      code: (json['code'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
    );
  }
}

class GateEntrySupplier {
  final int partyCode;
  final String partyName;
  final String gstin;
  final String address;
  final String state;
  final String groupName;

  const GateEntrySupplier({
    required this.partyCode,
    required this.partyName,
    required this.gstin,
    required this.address,
    required this.state,
    required this.groupName,
  });

  factory GateEntrySupplier.fromJson(Map<String, dynamic> json) {
    return GateEntrySupplier(
      partyCode: (json['partyCode'] as num?)?.toInt() ?? 0,
      partyName: (json['partyName'] ?? '').toString(),
      gstin: (json['gstin'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      state: (json['state'] ?? '').toString(),
      groupName: (json['groupName'] ?? '').toString(),
    );
  }
}

class GateEntrySupplierPagedResult {
  final List<GateEntrySupplier> suppliers;
  final int totalCount;

  const GateEntrySupplierPagedResult({
    required this.suppliers,
    required this.totalCount,
  });

  factory GateEntrySupplierPagedResult.fromJson(Map<String, dynamic> json) {
    final list = (json['suppliers'] as List? ?? [])
        .map((e) => GateEntrySupplier.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    return GateEntrySupplierPagedResult(
      suppliers: list,
      totalCount: (json['totalCount'] as num?)?.toInt() ?? list.length,
    );
  }
}

class GateEntryItemCatalog {
  final String itemCode;
  final String itemName;
  final int unitCode;
  final String unitName;
  final String hsnCode;

  const GateEntryItemCatalog({
    required this.itemCode,
    required this.itemName,
    required this.unitCode,
    required this.unitName,
    required this.hsnCode,
  });

  factory GateEntryItemCatalog.fromJson(Map<String, dynamic> json) {
    return GateEntryItemCatalog(
      itemCode: (json['itemCode'] ?? '').toString(),
      itemName: (json['itemName'] ?? '').toString(),
      unitCode: (json['unitCode'] as num?)?.toInt() ?? 0,
      unitName: (json['unitName'] ?? '').toString(),
      hsnCode: (json['hsnCode'] ?? '').toString(),
    );
  }
}

class GateEntryLookups {
  final List<GateEntryLookupItem> stores;
  final List<GateEntryLookupItem> capModes;
  final List<GateEntryLookupItem> departments;
  final List<String> modes;
  final List<String> remarks;

  const GateEntryLookups({
    required this.stores,
    required this.capModes,
    required this.departments,
    required this.modes,
    required this.remarks,
  });

  factory GateEntryLookups.fromJson(Map<String, dynamic> json) {
    return GateEntryLookups(
      stores: (json['stores'] as List? ?? [])
          .map((e) => GateEntryLookupItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      capModes: (json['capModes'] as List? ?? [])
          .map((e) => GateEntryLookupItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      departments: (json['departments'] as List? ?? [])
          .map((e) => GateEntryLookupItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      modes: (json['modes'] as List? ?? ['Direct', 'PO', 'Inter Company', 'LR Mode'])
          .map((e) => e.toString())
          .toList(),
      remarks: (json['remarks'] as List? ?? []).map((e) => e.toString()).toList(),
    );
  }
}

class GateEntryNextNumbers {
  final String geNo;
  final int gateNo;
  final bool isDateLocked;
  final String gemLoc;

  const GateEntryNextNumbers({
    required this.geNo,
    required this.gateNo,
    required this.isDateLocked,
    required this.gemLoc,
  });

  factory GateEntryNextNumbers.fromJson(Map<String, dynamic> json) {
    return GateEntryNextNumbers(
      geNo: (json['geNo'] ?? '').toString(),
      gateNo: (json['gateNo'] as num?)?.toInt() ?? 1,
      isDateLocked: json['isDateLocked'] == true,
      gemLoc: (json['gemLoc'] ?? '').toString(),
    );
  }
}

class GateEntryPendingPoLine {
  final String poNo;
  final DateTime poDate;
  final int partyCode;
  final String partyName;
  final String gstin;
  final String address;
  final int pId;
  final int srNo;
  final String itemCode;
  final String itemName;
  final int unitCode;
  final String unitName;
  final int khCode;
  final String departmentName;
  final String mergeNo;
  final double poQty;
  final double gateQty;
  final double pendQty;

  const GateEntryPendingPoLine({
    required this.poNo,
    required this.poDate,
    required this.partyCode,
    required this.partyName,
    required this.gstin,
    required this.address,
    required this.pId,
    required this.srNo,
    required this.itemCode,
    required this.itemName,
    required this.unitCode,
    required this.unitName,
    required this.khCode,
    required this.departmentName,
    required this.mergeNo,
    required this.poQty,
    required this.gateQty,
    required this.pendQty,
  });

  factory GateEntryPendingPoLine.fromJson(Map<String, dynamic> json) {
    return GateEntryPendingPoLine(
      poNo: (json['poNo'] ?? '').toString(),
      poDate: DateTime.tryParse((json['poDate'] ?? '').toString()) ?? DateTime.now(),
      partyCode: (json['partyCode'] as num?)?.toInt() ?? 0,
      partyName: (json['partyName'] ?? '').toString(),
      gstin: (json['gstin'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      pId: (json['pId'] as num?)?.toInt() ?? 0,
      srNo: (json['srNo'] as num?)?.toInt() ?? 1,
      itemCode: (json['itemCode'] ?? '').toString(),
      itemName: (json['itemName'] ?? '').toString(),
      unitCode: (json['unitCode'] as num?)?.toInt() ?? 0,
      unitName: (json['unitName'] ?? '').toString(),
      khCode: (json['khCode'] as num?)?.toInt() ?? 0,
      departmentName: (json['departmentName'] ?? '').toString(),
      mergeNo: (json['mergeNo'] ?? '').toString(),
      poQty: (json['poQty'] as num?)?.toDouble() ?? 0.0,
      gateQty: (json['gateQty'] as num?)?.toDouble() ?? 0.0,
      pendQty: (json['pendQty'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class GateEntryPendingPoSummary {
  final String poNo;
  final DateTime poDate;
  final int partyCode;
  final String partyName;
  final String gstin;
  final String address;
  final int totalItems;
  final double totalPoQty;
  final double totalGateQty;
  final double totalPendQty;
  final List<GateEntryPendingPoLine> lines;

  const GateEntryPendingPoSummary({
    required this.poNo,
    required this.poDate,
    required this.partyCode,
    required this.partyName,
    required this.gstin,
    required this.address,
    required this.totalItems,
    required this.totalPoQty,
    required this.totalGateQty,
    required this.totalPendQty,
    required this.lines,
  });

  factory GateEntryPendingPoSummary.fromJson(Map<String, dynamic> json) {
    return GateEntryPendingPoSummary(
      poNo: (json['poNo'] ?? '').toString(),
      poDate: DateTime.tryParse((json['poDate'] ?? '').toString()) ?? DateTime.now(),
      partyCode: (json['partyCode'] as num?)?.toInt() ?? 0,
      partyName: (json['partyName'] ?? '').toString(),
      gstin: (json['gstin'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      totalItems: (json['totalItems'] as num?)?.toInt() ?? 0,
      totalPoQty: (json['totalPoQty'] as num?)?.toDouble() ?? 0.0,
      totalGateQty: (json['totalGateQty'] as num?)?.toDouble() ?? 0.0,
      totalPendQty: (json['totalPendQty'] as num?)?.toDouble() ?? 0.0,
      lines: (json['lines'] as List? ?? [])
          .map((e) => GateEntryPendingPoLine.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}

class GateEntryGridRecord {
  final String geNo;
  final DateTime geDate;
  final int gateNo;
  final String geMode;
  final int storeCode;
  final String storeName;
  final int capModeCode;
  final String capModeName;
  final int partyCode;
  final String partyName;
  final String gstin;
  final String address;
  final String personName;
  final String chNo;
  final String vehiNo;
  final DateTime? geTime;
  final bool isBill;
  final bool isRec;
  final double totItem;
  final double totQty;
  final String remark;
  final String gemLoc;
  final String createdBy;
  final DateTime? createdDate;

  const GateEntryGridRecord({
    required this.geNo,
    required this.geDate,
    required this.gateNo,
    required this.geMode,
    required this.storeCode,
    required this.storeName,
    required this.capModeCode,
    required this.capModeName,
    required this.partyCode,
    required this.partyName,
    required this.gstin,
    required this.address,
    required this.personName,
    required this.chNo,
    required this.vehiNo,
    this.geTime,
    required this.isBill,
    required this.isRec,
    required this.totItem,
    required this.totQty,
    required this.remark,
    required this.gemLoc,
    required this.createdBy,
    this.createdDate,
  });

  factory GateEntryGridRecord.fromJson(Map<String, dynamic> json) {
    return GateEntryGridRecord(
      geNo: (json['geNo'] ?? '').toString(),
      geDate: DateTime.tryParse((json['geDate'] ?? '').toString()) ?? DateTime.now(),
      gateNo: (json['gateNo'] as num?)?.toInt() ?? 0,
      geMode: (json['geMode'] ?? 'Direct').toString(),
      storeCode: (json['storeCode'] as num?)?.toInt() ?? 1,
      storeName: (json['storeName'] ?? '').toString(),
      capModeCode: (json['capModeCode'] as num?)?.toInt() ?? 0,
      capModeName: (json['capModeName'] ?? '').toString(),
      partyCode: (json['partyCode'] as num?)?.toInt() ?? 0,
      partyName: (json['partyName'] ?? '').toString(),
      gstin: (json['gstin'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      personName: (json['personName'] ?? '').toString(),
      chNo: (json['chNo'] ?? '').toString(),
      vehiNo: (json['vehiNo'] ?? '').toString(),
      geTime: json['geTime'] != null ? DateTime.tryParse(json['geTime'].toString()) : null,
      isBill: json['isBill'] == true,
      isRec: json['isRec'] == true,
      totItem: (json['totItem'] as num?)?.toDouble() ?? 0.0,
      totQty: (json['totQty'] as num?)?.toDouble() ?? 0.0,
      remark: (json['remark'] ?? '').toString(),
      gemLoc: (json['gemLoc'] ?? '').toString(),
      createdBy: (json['createdBy'] ?? '').toString(),
      createdDate: json['createdDate'] != null ? DateTime.tryParse(json['createdDate'].toString()) : null,
    );
  }
}

class GateEntryPagedList {
  final List<GateEntryGridRecord> records;
  final int totalCount;
  final int page;
  final int pageSize;
  final double kpiTotalQty;
  final double kpiTotalItems;
  final int kpiBillCount;
  final int kpiChallanCount;

  const GateEntryPagedList({
    required this.records,
    required this.totalCount,
    required this.page,
    required this.pageSize,
    required this.kpiTotalQty,
    required this.kpiTotalItems,
    required this.kpiBillCount,
    required this.kpiChallanCount,
  });

  factory GateEntryPagedList.fromJson(Map<String, dynamic> json) {
    return GateEntryPagedList(
      records: (json['records'] as List? ?? [])
          .map((e) => GateEntryGridRecord.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      totalCount: (json['totalCount'] as num?)?.toInt() ?? 0,
      page: (json['page'] as num?)?.toInt() ?? 1,
      pageSize: (json['pageSize'] as num?)?.toInt() ?? 25,
      kpiTotalQty: (json['kpiTotalQty'] as num?)?.toDouble() ?? 0.0,
      kpiTotalItems: (json['kpiTotalItems'] as num?)?.toDouble() ?? 0.0,
      kpiBillCount: (json['kpiBillCount'] as num?)?.toInt() ?? 0,
      kpiChallanCount: (json['kpiChallanCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class GateEntryLine {
  int srNo;
  int pId;
  String poNo;
  String itemCode;
  String itemName;
  int uom;
  String uqc;
  int khCode;
  String departmentName;
  String mergeNo;
  double poQty;
  double pendQty;
  double qty;
  double ex3;

  GateEntryLine({
    required this.srNo,
    this.pId = 0,
    this.poNo = '',
    required this.itemCode,
    required this.itemName,
    this.uom = 0,
    this.uqc = '',
    this.khCode = 0,
    this.departmentName = '',
    this.mergeNo = '',
    this.poQty = 0.0,
    this.pendQty = 0.0,
    this.qty = 0.0,
    this.ex3 = 0.0,
  });

  factory GateEntryLine.fromJson(Map<String, dynamic> json) {
    return GateEntryLine(
      srNo: (json['srNo'] as num?)?.toInt() ?? 1,
      pId: (json['pId'] as num?)?.toInt() ?? 0,
      poNo: (json['poNo'] ?? '').toString(),
      itemCode: (json['itemCode'] ?? '').toString(),
      itemName: (json['itemName'] ?? '').toString(),
      uom: (json['uom'] as num?)?.toInt() ?? 0,
      uqc: (json['uqc'] ?? '').toString(),
      khCode: (json['khCode'] as num?)?.toInt() ?? 0,
      departmentName: (json['departmentName'] ?? '').toString(),
      mergeNo: (json['mergeNo'] ?? '').toString(),
      poQty: (json['poQty'] as num?)?.toDouble() ?? 0.0,
      pendQty: (json['pendQty'] as num?)?.toDouble() ?? 0.0,
      qty: (json['qty'] as num?)?.toDouble() ?? 0.0,
      ex3: (json['ex3'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, dynamic> toJson() => {
        'srNo': srNo,
        'pId': pId,
        'poNo': poNo,
        'itemCode': itemCode,
        'itemName': itemName,
        'uom': uom,
        'uqc': uqc,
        'khCode': khCode,
        'departmentName': departmentName,
        'mergeNo': mergeNo,
        'poQty': poQty,
        'pendQty': pendQty,
        'qty': qty,
        'ex3': ex3,
      };

  GateEntryLine copyWith({
    int? srNo,
    int? pId,
    String? poNo,
    String? itemCode,
    String? itemName,
    int? uom,
    String? uqc,
    int? khCode,
    String? departmentName,
    String? mergeNo,
    double? poQty,
    double? pendQty,
    double? qty,
    double? ex3,
  }) {
    return GateEntryLine(
      srNo: srNo ?? this.srNo,
      pId: pId ?? this.pId,
      poNo: poNo ?? this.poNo,
      itemCode: itemCode ?? this.itemCode,
      itemName: itemName ?? this.itemName,
      uom: uom ?? this.uom,
      uqc: uqc ?? this.uqc,
      khCode: khCode ?? this.khCode,
      departmentName: departmentName ?? this.departmentName,
      mergeNo: mergeNo ?? this.mergeNo,
      poQty: poQty ?? this.poQty,
      pendQty: pendQty ?? this.pendQty,
      qty: qty ?? this.qty,
      ex3: ex3 ?? this.ex3,
    );
  }
}

class GateEntryDetail {
  final String geNo;
  final DateTime geDate;
  final int gateNo;
  final String geMode;
  final int storeCode;
  final String storeName;
  final int capModeCode;
  final String capModeName;
  final int partyCode;
  final String partyName;
  final String gstin;
  final String address;
  final String personName;
  final String chNo;
  final String vehiNo;
  final DateTime? geTime;
  final bool isBill;
  final bool isRec;
  final double totItem;
  final double totQty;
  final String remark;
  final String gemLoc;
  final String createdBy;
  final DateTime? createdDate;
  final List<GateEntryLine> lines;

  const GateEntryDetail({
    required this.geNo,
    required this.geDate,
    required this.gateNo,
    required this.geMode,
    required this.storeCode,
    required this.storeName,
    required this.capModeCode,
    required this.capModeName,
    required this.partyCode,
    required this.partyName,
    required this.gstin,
    required this.address,
    required this.personName,
    required this.chNo,
    required this.vehiNo,
    this.geTime,
    required this.isBill,
    required this.isRec,
    required this.totItem,
    required this.totQty,
    required this.remark,
    required this.gemLoc,
    required this.createdBy,
    this.createdDate,
    required this.lines,
  });

  factory GateEntryDetail.fromJson(Map<String, dynamic> json) {
    return GateEntryDetail(
      geNo: (json['geNo'] ?? '').toString(),
      geDate: DateTime.tryParse((json['geDate'] ?? '').toString()) ?? DateTime.now(),
      gateNo: (json['gateNo'] as num?)?.toInt() ?? 0,
      geMode: (json['geMode'] ?? 'Direct').toString(),
      storeCode: (json['storeCode'] as num?)?.toInt() ?? 1,
      storeName: (json['storeName'] ?? '').toString(),
      capModeCode: (json['capModeCode'] as num?)?.toInt() ?? 0,
      capModeName: (json['capModeName'] ?? '').toString(),
      partyCode: (json['partyCode'] as num?)?.toInt() ?? 0,
      partyName: (json['partyName'] ?? '').toString(),
      gstin: (json['gstin'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      personName: (json['personName'] ?? '').toString(),
      chNo: (json['chNo'] ?? '').toString(),
      vehiNo: (json['vehiNo'] ?? '').toString(),
      geTime: json['geTime'] != null ? DateTime.tryParse(json['geTime'].toString()) : null,
      isBill: json['isBill'] == true,
      isRec: json['isRec'] == true,
      totItem: (json['totItem'] as num?)?.toDouble() ?? 0.0,
      totQty: (json['totQty'] as num?)?.toDouble() ?? 0.0,
      remark: (json['remark'] ?? '').toString(),
      gemLoc: (json['gemLoc'] ?? '').toString(),
      createdBy: (json['createdBy'] ?? '').toString(),
      createdDate: json['createdDate'] != null ? DateTime.tryParse(json['createdDate'].toString()) : null,
      lines: (json['lines'] as List? ?? [])
          .map((e) => GateEntryLine.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}

class GateEntryCreateRequest {
  final String? geNo;
  final DateTime geDate;
  final int gateNo;
  final String geMode;
  final int storeCode;
  final int capModeCode;
  final int partyCode;
  final String personName;
  final String chNo;
  final String vehiNo;
  final DateTime? geTime;
  final bool isBill;
  final String remark;
  final List<GateEntryLine> lines;

  const GateEntryCreateRequest({
    this.geNo,
    required this.geDate,
    required this.gateNo,
    required this.geMode,
    required this.storeCode,
    required this.capModeCode,
    required this.partyCode,
    required this.personName,
    required this.chNo,
    required this.vehiNo,
    this.geTime,
    required this.isBill,
    required this.remark,
    required this.lines,
  });

  Map<String, dynamic> toJson() => {
        'geNo': geNo,
        'geDate': geDate.toIso8601String(),
        'gateNo': gateNo,
        'geMode': geMode,
        'storeCode': storeCode,
        'capModeCode': capModeCode,
        'partyCode': partyCode,
        'personName': personName,
        'chNo': chNo,
        'vehiNo': vehiNo,
        'geTime': geTime?.toIso8601String(),
        'isBill': isBill,
        'remark': remark,
        'lines': lines.map((l) => l.toJson()).toList(),
      };
}

/// Strict column schema definition per Mode (1:1 parity between Grid & Add-Row Modal)
class GateEntryModeSchema {
  static bool hasPoColumn(String mode) => mode == 'PO' || mode == 'Inter Company';
  static bool hasPoQtyColumns(String mode) => mode == 'PO' || mode == 'Inter Company';
  static bool hasQtyInputColumn(String mode) => mode != 'Inter Company';

  /// Exact column headers per Mode (no less, no more)
  static List<String> columnsForMode(String mode) {
    switch (mode) {
      case 'PO':
        // 11 Columns
        return const [
          'Srl.',
          'P_ID',
          'PO No.',
          'Item_Code',
          'Item Name',
          'UQC',
          'Department',
          'Merge_No',
          'PO.Qty',
          'Pend. Qty',
          'Qty',
        ];
      case 'Inter Company':
        // 10 Columns
        return const [
          'Srl.',
          'P_ID',
          'PO No.',
          'Item_Code',
          'Item Name',
          'UQC',
          'Department',
          'Merge_No',
          'PO.Qty',
          'Pend. Qty',
        ];
      case 'LR Mode':
      case 'Direct':
      default:
        // 8 Columns
        return const [
          'Srl.',
          'P_ID',
          'Item_Code',
          'Item Name',
          'UQC',
          'Department',
          'Merge_No',
          'Qty',
        ];
    }
  }
}

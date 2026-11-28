import 'package:flutter/material.dart';

// ============================================================================
// 1. Book Selection Model
// ============================================================================
class MaterialReceiptBook {
  final String bookCode;
  final String bookName;
  final String prefix;
  final String description;
  final bool isEnabled;
  final String statusBadge;
  final String iconName;
  final String colorHex;

  const MaterialReceiptBook({
    required this.bookCode,
    required this.bookName,
    required this.prefix,
    required this.description,
    required this.isEnabled,
    required this.statusBadge,
    required this.iconName,
    required this.colorHex,
  });

  factory MaterialReceiptBook.fromJson(Map<String, dynamic> json) {
    return MaterialReceiptBook(
      bookCode: json['bookCode']?.toString() ?? '',
      bookName: json['bookName']?.toString() ?? '',
      prefix: json['prefix']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      isEnabled: json['isEnabled'] == true,
      statusBadge: json['statusBadge']?.toString() ?? 'Under Development',
      iconName: json['iconName']?.toString() ?? 'inventory_2_rounded',
      colorHex: json['colorHex']?.toString() ?? '#2563EB',
    );
  }

  IconData get iconData {
    switch (bookCode) {
      case 'ROWM':
        return Icons.inventory_2_rounded;
      case 'CAPG':
        return Icons.precision_manufacturing_rounded;
      case 'DIRG':
        return Icons.flash_on_rounded;
      case 'RETG':
        return Icons.replay_rounded;
      case 'INTC':
        return Icons.sync_alt_rounded;
      case 'JOBM':
        return Icons.work_outline_rounded;
      case 'FOCM':
        return Icons.card_giftcard_rounded;
      case 'WIPM':
        return Icons.engineering_rounded;
      default:
        return Icons.category_rounded;
    }
  }
}

// ============================================================================
// 2. Summary Grid Record Model
// ============================================================================
class MaterialReceiptSummaryRecord {
  final String mrnNo;
  final DateTime mrnDate;
  final int deptCode;
  final String deptName;
  final int strCode;
  final String strName;
  final int partyCode;
  final String partyName;
  final String gstin;
  final String poNo;
  final DateTime? poDate;
  final int gateNo;
  final String billNo;
  final DateTime? billDate;
  final String chlnNo;
  final DateTime? chDate;
  final double totChln;
  final double totAcc;
  final double totOrdQty;
  final double totPnd;
  final String mode;
  final String goMode;
  final String grmMode;
  final double totAdd;
  final double totLess;
  final String exVendor;
  final String remark;
  final String vehicleNo;
  final double grossAmt;
  final double cgAmt;
  final double sgAmt;
  final double igAmt;
  final double netAmt;
  final int totalItems;
  final String createdBy;
  final DateTime? createdDate;

  const MaterialReceiptSummaryRecord({
    required this.mrnNo,
    required this.mrnDate,
    required this.deptCode,
    required this.deptName,
    required this.strCode,
    required this.strName,
    required this.partyCode,
    required this.partyName,
    required this.gstin,
    required this.poNo,
    this.poDate,
    required this.gateNo,
    required this.billNo,
    this.billDate,
    required this.chlnNo,
    this.chDate,
    required this.totChln,
    required this.totAcc,
    required this.totOrdQty,
    required this.totPnd,
    required this.mode,
    required this.goMode,
    required this.grmMode,
    required this.totAdd,
    required this.totLess,
    required this.exVendor,
    required this.remark,
    required this.vehicleNo,
    required this.grossAmt,
    required this.cgAmt,
    required this.sgAmt,
    required this.igAmt,
    required this.netAmt,
    required this.totalItems,
    required this.createdBy,
    this.createdDate,
  });

  factory MaterialReceiptSummaryRecord.fromJson(Map<String, dynamic> json) {
    return MaterialReceiptSummaryRecord(
      mrnNo: json['mrnNo']?.toString() ?? '',
      mrnDate: DateTime.tryParse(json['mrnDate']?.toString() ?? '') ?? DateTime.now(),
      deptCode: (json['deptCode'] as num?)?.toInt() ?? 1,
      deptName: json['deptName']?.toString() ?? 'WEAVING',
      strCode: (json['strCode'] as num?)?.toInt() ?? 1,
      strName: json['strName']?.toString() ?? 'MAIN STORE',
      partyCode: (json['partyCode'] as num?)?.toInt() ?? 0,
      partyName: json['partyName']?.toString() ?? '',
      gstin: json['gstin']?.toString() ?? '',
      poNo: json['poNo']?.toString() ?? '',
      poDate: json['poDate'] != null ? DateTime.tryParse(json['poDate'].toString()) : null,
      gateNo: (json['gateNo'] as num?)?.toInt() ?? 0,
      billNo: json['billNo']?.toString() ?? '',
      billDate: json['billDate'] != null ? DateTime.tryParse(json['billDate'].toString()) : null,
      chlnNo: json['chlnNo']?.toString() ?? '',
      chDate: json['chDate'] != null ? DateTime.tryParse(json['chDate'].toString()) : null,
      totChln: (json['totChln'] as num?)?.toDouble() ?? 0.0,
      totAcc: (json['totAcc'] as num?)?.toDouble() ?? 0.0,
      totOrdQty: (json['totOrdQty'] as num?)?.toDouble() ?? 0.0,
      totPnd: (json['totPnd'] as num?)?.toDouble() ?? 0.0,
      mode: json['mode']?.toString() ?? 'DIRECT',
      goMode: json['goMode']?.toString() ?? 'Row Material',
      grmMode: json['grmMode']?.toString() ?? 'LOCAL',
      totAdd: (json['totAdd'] as num?)?.toDouble() ?? 0.0,
      totLess: (json['totLess'] as num?)?.toDouble() ?? 0.0,
      exVendor: json['exVendor']?.toString() ?? '',
      remark: json['remark']?.toString() ?? '',
      vehicleNo: json['vehicleNo']?.toString() ?? '',
      grossAmt: (json['grossAmt'] as num?)?.toDouble() ?? 0.0,
      cgAmt: (json['cgAmt'] as num?)?.toDouble() ?? 0.0,
      sgAmt: (json['sgAmt'] as num?)?.toDouble() ?? 0.0,
      igAmt: (json['igAmt'] as num?)?.toDouble() ?? 0.0,
      netAmt: (json['netAmt'] as num?)?.toDouble() ?? 0.0,
      totalItems: (json['totalItems'] as num?)?.toInt() ?? 0,
      createdBy: json['createdBy']?.toString() ?? '',
      createdDate: json['createdDate'] != null ? DateTime.tryParse(json['createdDate'].toString()) : null,
    );
  }

  String get formattedDate {
    return '${mrnDate.day.toString().padLeft(2, '0')}/${mrnDate.month.toString().padLeft(2, '0')}/${mrnDate.year}';
  }
}

// ============================================================================
// 3. Paged Result List with KPIs
// ============================================================================
class MaterialReceiptPagedList {
  final List<MaterialReceiptSummaryRecord> records;
  final int totalCount;
  final int page;
  final int pageSize;
  final double kpiTotalChln;
  final double kpiTotalAcc;
  final double kpiTotalGross;
  final double kpiTotalNet;

  const MaterialReceiptPagedList({
    required this.records,
    required this.totalCount,
    required this.page,
    required this.pageSize,
    required this.kpiTotalChln,
    required this.kpiTotalAcc,
    required this.kpiTotalGross,
    required this.kpiTotalNet,
  });

  factory MaterialReceiptPagedList.fromJson(Map<String, dynamic> json) {
    return MaterialReceiptPagedList(
      records: (json['records'] as List<dynamic>?)
              ?.map((x) => MaterialReceiptSummaryRecord.fromJson(x as Map<String, dynamic>))
              .toList() ??
          [],
      totalCount: (json['totalCount'] as num?)?.toInt() ?? 0,
      page: (json['page'] as num?)?.toInt() ?? 1,
      pageSize: (json['pageSize'] as num?)?.toInt() ?? 50,
      kpiTotalChln: (json['kpiTotalChln'] as num?)?.toDouble() ?? 0.0,
      kpiTotalAcc: (json['kpiTotalAcc'] as num?)?.toDouble() ?? 0.0,
      kpiTotalGross: (json['kpiTotalGross'] as num?)?.toDouble() ?? 0.0,
      kpiTotalNet: (json['kpiTotalNet'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

// ============================================================================
// 4. Line Item Model
// ============================================================================
class MaterialReceiptLineItem {
  int mrdSrNo;
  int mrdPId;
  int mrdGId;
  String itemCode;
  String itemName;
  int uom;
  String unitName;
  String matHsn;
  double ordQty;
  double pendQty;
  double chlnQty;
  double accPcs;
  double accCops;
  double accQty;
  double shortQty;
  double rejQty;
  double rate;
  double disc;
  double amt;
  double others;
  double freight;
  double insurance;
  double totAssVal;
  String poNo1;
  int? khCode;
  String? khName;
  String geNo;
  String mrgNo;
  String shade;
  String mrdGrad;
  String mrdRemark;
  int mrdMakeId;
  String? makeName;
  int mrdDepCode;
  String? departmentName;
  double cgPer;
  double cgAmt;
  double sgPer;
  double sgAmt;
  double igPer;
  double igAmt;
  int convUom;
  String? convUnitName;
  double convQty;
  double tcsPer;
  double tcsAmt;
  String goodsType;
  double tolPer;
  String boxICode;
  String copsICode;

  MaterialReceiptLineItem({
    this.mrdSrNo = 1,
    this.mrdPId = 0,
    this.mrdGId = 0,
    required this.itemCode,
    required this.itemName,
    required this.uom,
    this.unitName = '',
    this.matHsn = '',
    this.ordQty = 0.0,
    this.pendQty = 0.0,
    this.chlnQty = 0.0,
    this.accPcs = 0.0,
    this.accCops = 0.0,
    this.accQty = 0.0,
    this.shortQty = 0.0,
    this.rejQty = 0.0,
    this.rate = 0.0,
    this.disc = 0.0,
    this.amt = 0.0,
    this.others = 0.0,
    this.freight = 0.0,
    this.insurance = 0.0,
    this.totAssVal = 0.0,
    this.poNo1 = '',
    this.khCode,
    this.khName,
    this.geNo = '',
    this.mrgNo = '',
    this.shade = '*',
    this.mrdGrad = '',
    this.mrdRemark = '',
    this.mrdMakeId = 0,
    this.makeName,
    this.mrdDepCode = 1,
    this.departmentName,
    this.cgPer = 0.0,
    this.cgAmt = 0.0,
    this.sgPer = 0.0,
    this.sgAmt = 0.0,
    this.igPer = 0.0,
    this.igAmt = 0.0,
    this.convUom = 0,
    this.convUnitName,
    this.convQty = 0.0,
    this.tcsPer = 0.0,
    this.tcsAmt = 0.0,
    this.goodsType = '',
    this.tolPer = 0.0,
    this.boxICode = '',
    this.copsICode = '',
  });

  factory MaterialReceiptLineItem.fromJson(Map<String, dynamic> json) {
    return MaterialReceiptLineItem(
      mrdSrNo: (json['mrdSrNo'] as num?)?.toInt() ?? 1,
      mrdPId: (json['mrdPId'] as num?)?.toInt() ?? 0,
      mrdGId: (json['mrdGId'] as num?)?.toInt() ?? 0,
      itemCode: json['itemCode']?.toString() ?? '',
      itemName: json['itemName']?.toString() ?? '',
      uom: (json['uom'] as num?)?.toInt() ?? 0,
      unitName: json['unitName']?.toString() ?? '',
      matHsn: json['matHsn']?.toString() ?? '',
      ordQty: (json['ordQty'] as num?)?.toDouble() ?? 0.0,
      pendQty: (json['pendQty'] as num?)?.toDouble() ?? 0.0,
      chlnQty: (json['chlnQty'] as num?)?.toDouble() ?? 0.0,
      accPcs: (json['accPcs'] as num?)?.toDouble() ?? 0.0,
      accCops: (json['accCops'] as num?)?.toDouble() ?? 0.0,
      accQty: (json['accQty'] as num?)?.toDouble() ?? 0.0,
      shortQty: (json['shortQty'] as num?)?.toDouble() ?? 0.0,
      rejQty: (json['rejQty'] as num?)?.toDouble() ?? 0.0,
      rate: (json['rate'] as num?)?.toDouble() ?? 0.0,
      disc: (json['disc'] as num?)?.toDouble() ?? 0.0,
      amt: (json['amt'] as num?)?.toDouble() ?? 0.0,
      others: (json['others'] as num?)?.toDouble() ?? 0.0,
      freight: (json['freight'] as num?)?.toDouble() ?? 0.0,
      insurance: (json['insurance'] as num?)?.toDouble() ?? 0.0,
      totAssVal: (json['totAssVal'] as num?)?.toDouble() ?? 0.0,
      poNo1: json['poNo1']?.toString() ?? '',
      khCode: (json['khCode'] as num?)?.toInt(),
      khName: json['khName']?.toString(),
      geNo: json['geNo']?.toString() ?? '',
      mrgNo: json['mrgNo']?.toString() ?? '',
      shade: json['shade']?.toString() ?? '*',
      mrdGrad: json['mrdGrad']?.toString() ?? '',
      mrdRemark: json['mrdRemark']?.toString() ?? '',
      mrdMakeId: (json['mrdMakeId'] as num?)?.toInt() ?? 0,
      makeName: json['makeName']?.toString(),
      mrdDepCode: (json['mrdDepCode'] as num?)?.toInt() ?? 1,
      departmentName: json['departmentName']?.toString(),
      cgPer: (json['cgPer'] as num?)?.toDouble() ?? 0.0,
      cgAmt: (json['cgAmt'] as num?)?.toDouble() ?? 0.0,
      sgPer: (json['sgPer'] as num?)?.toDouble() ?? 0.0,
      sgAmt: (json['sgAmt'] as num?)?.toDouble() ?? 0.0,
      igPer: (json['igPer'] as num?)?.toDouble() ?? 0.0,
      igAmt: (json['igAmt'] as num?)?.toDouble() ?? 0.0,
      convUom: (json['convUom'] as num?)?.toInt() ?? 0,
      convUnitName: json['convUnitName']?.toString(),
      convQty: (json['convQty'] as num?)?.toDouble() ?? 0.0,
      tcsPer: (json['tcsPer'] as num?)?.toDouble() ?? 0.0,
      tcsAmt: (json['tcsAmt'] as num?)?.toDouble() ?? 0.0,
      goodsType: json['goodsType']?.toString() ?? '',
      tolPer: (json['tolPer'] as num?)?.toDouble() ?? 0.0,
      boxICode: json['boxICode']?.toString() ?? '',
      copsICode: json['copsICode']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'mrdSrNo': mrdSrNo,
      'mrdPId': mrdPId,
      'mrdGId': mrdGId,
      'itemCode': itemCode,
      'itemName': itemName,
      'uom': uom,
      'unitName': unitName,
      'matHsn': matHsn,
      'ordQty': ordQty,
      'pendQty': pendQty,
      'chlnQty': chlnQty,
      'accPcs': accPcs,
      'accCops': accCops,
      'accQty': accQty,
      'shortQty': shortQty,
      'rejQty': rejQty,
      'rate': rate,
      'disc': disc,
      'amt': amt,
      'others': others,
      'freight': freight,
      'insurance': insurance,
      'totAssVal': totAssVal,
      'poNo1': poNo1,
      'khCode': khCode,
      'khName': khName,
      'geNo': geNo,
      'mrgNo': mrgNo,
      'shade': shade,
      'mrdGrad': mrdGrad,
      'mrdRemark': mrdRemark,
      'mrdMakeId': mrdMakeId,
      'makeName': makeName,
      'mrdDepCode': mrdDepCode,
      'departmentName': departmentName,
      'cgPer': cgPer,
      'cgAmt': cgAmt,
      'sgPer': sgPer,
      'sgAmt': sgAmt,
      'igPer': igPer,
      'igAmt': igAmt,
      'convUom': convUom,
      'convUnitName': convUnitName,
      'convQty': convQty,
      'tcsPer': tcsPer,
      'tcsAmt': tcsAmt,
      'goodsType': goodsType,
      'tolPer': tolPer,
      'boxICode': boxICode,
      'copsICode': copsICode,
    };
  }

  void recalculate() {
    shortQty = chlnQty > accQty ? (chlnQty - accQty) : 0.0;
    amt = (accQty * rate) - disc;
    if (amt < 0) amt = 0.0;
    cgAmt = amt * (cgPer / 100.0);
    sgAmt = amt * (sgPer / 100.0);
    igAmt = amt * (igPer / 100.0);
    tcsAmt = (amt + cgAmt + sgAmt + igAmt) * (tcsPer / 100.0);
  }
}

// ============================================================================
// 5. Landed Charge Model
// ============================================================================
class MaterialReceiptCharge {
  final int id;
  final int chgId;
  final String chgName;
  double per;
  double amt;
  final String addLess;
  final String? exp;
  final int priority;

  MaterialReceiptCharge({
    this.id = 0,
    required this.chgId,
    required this.chgName,
    this.per = 0.0,
    this.amt = 0.0,
    this.addLess = '+',
    this.exp,
    this.priority = 0,
  });

  factory MaterialReceiptCharge.fromJson(Map<String, dynamic> json) {
    return MaterialReceiptCharge(
      id: (json['id'] as num?)?.toInt() ?? 0,
      chgId: (json['chgId'] as num?)?.toInt() ?? 0,
      chgName: json['chgName']?.toString() ?? '',
      per: (json['per'] as num?)?.toDouble() ?? 0.0,
      amt: (json['amt'] as num?)?.toDouble() ?? 0.0,
      addLess: json['addLess']?.toString() ?? '+',
      exp: json['exp']?.toString(),
      priority: (json['priority'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'chgId': chgId,
      'chgName': chgName,
      'per': per,
      'amt': amt,
      'addLess': addLess,
      'exp': exp,
      'priority': priority,
    };
  }
}

// ============================================================================
// 6. Lookups Model
// ============================================================================
class MaterialReceiptLookups {
  final String nextMrnNo;
  final bool isDateLocked;
  final String? lockMessage;
  final List<ReceiptDropdownItem> stores;
  final List<ReceiptDropdownItem> departments;
  final List<ReceiptDropdownItem> labours;
  final List<ReceiptDropdownItem> costCenters;
  final List<ReceiptDropdownItem> capLocations;
  final List<String> modes;
  final List<MaterialReceiptCharge> defaultCharges;

  const MaterialReceiptLookups({
    required this.nextMrnNo,
    required this.isDateLocked,
    this.lockMessage,
    required this.stores,
    required this.departments,
    required this.labours,
    required this.costCenters,
    required this.capLocations,
    required this.modes,
    required this.defaultCharges,
  });

  factory MaterialReceiptLookups.fromJson(Map<String, dynamic> json) {
    return MaterialReceiptLookups(
      nextMrnNo: json['nextMrnNo']?.toString() ?? '',
      isDateLocked: json['isDateLocked'] == true,
      lockMessage: json['lockMessage']?.toString(),
      stores: (json['stores'] as List<dynamic>?)
              ?.map((x) => ReceiptDropdownItem.fromJson(x as Map<String, dynamic>))
              .toList() ??
          [],
      departments: (json['departments'] as List<dynamic>?)
              ?.map((x) => ReceiptDropdownItem.fromJson(x as Map<String, dynamic>))
              .toList() ??
          [],
      labours: (json['labours'] as List<dynamic>?)
              ?.map((x) => ReceiptDropdownItem.fromJson(x as Map<String, dynamic>))
              .toList() ??
          [],
      costCenters: (json['costCenters'] as List<dynamic>?)
              ?.map((x) => ReceiptDropdownItem.fromJson(x as Map<String, dynamic>))
              .toList() ??
          [],
      capLocations: (json['capLocations'] as List<dynamic>?)
              ?.map((x) => ReceiptDropdownItem.fromJson(x as Map<String, dynamic>))
              .toList() ??
          [],
      modes: (json['modes'] as List<dynamic>?)?.map((x) => x.toString()).toList() ??
          ['DIRECT', 'AGAINST PO', 'GATE ENTRY'],
      defaultCharges: (json['defaultCharges'] as List<dynamic>?)
              ?.map((x) => MaterialReceiptCharge.fromJson(x as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }
}

class ReceiptDropdownItem {
  final int code;
  final String name;
  final String? extra;

  const ReceiptDropdownItem({
    required this.code,
    required this.name,
    this.extra,
  });

  factory ReceiptDropdownItem.fromJson(Map<String, dynamic> json) {
    return ReceiptDropdownItem(
      code: (json['code'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      extra: json['extra']?.toString(),
    );
  }
}

// ============================================================================
// 7. Party Lookup Model (Line 7)
// ============================================================================
class MaterialReceiptPartyLookup {
  final int partyCode;
  final String partyName;
  final String contactPerson;
  final String gstin;
  final String state;
  final String address;
  final String partyGroup;
  final int? brokerCode;
  final String agentName;

  const MaterialReceiptPartyLookup({
    required this.partyCode,
    required this.partyName,
    required this.contactPerson,
    required this.gstin,
    required this.state,
    required this.address,
    required this.partyGroup,
    this.brokerCode,
    required this.agentName,
  });

  factory MaterialReceiptPartyLookup.fromJson(Map<String, dynamic> json) {
    return MaterialReceiptPartyLookup(
      partyCode: (json['partyCode'] as num?)?.toInt() ?? 0,
      partyName: json['partyName']?.toString() ?? '',
      contactPerson: json['contactPerson']?.toString() ?? '',
      gstin: json['gstin']?.toString() ?? '',
      state: json['state']?.toString() ?? '',
      address: json['address']?.toString() ?? '',
      partyGroup: json['partyGroup']?.toString() ?? '',
      brokerCode: (json['brokerCode'] as num?)?.toInt(),
      agentName: json['agentName']?.toString() ?? '',
    );
  }
}

// ============================================================================
// 8. Item Catalog Lookup Model (Line 14)
// ============================================================================
class MaterialReceiptItemLookup {
  final String itemCode;
  final String itemName;
  final int unitCode;
  final String unitName;
  final String hsn;
  final String location;
  final double mrp;
  final String design;
  final String brand;
  final String shade;
  final String grade;
  final String goodsType;
  final double taxSlab;
  final String state;
  final int secUCode;
  final String secUnit;
  final double conversion;

  const MaterialReceiptItemLookup({
    required this.itemCode,
    required this.itemName,
    required this.unitCode,
    required this.unitName,
    required this.hsn,
    required this.location,
    required this.mrp,
    required this.design,
    required this.brand,
    required this.shade,
    required this.grade,
    required this.goodsType,
    required this.taxSlab,
    required this.state,
    required this.secUCode,
    required this.secUnit,
    required this.conversion,
  });

  factory MaterialReceiptItemLookup.fromJson(Map<String, dynamic> json) {
    return MaterialReceiptItemLookup(
      itemCode: json['itemCode']?.toString() ?? '',
      itemName: json['itemName']?.toString() ?? '',
      unitCode: (json['unitCode'] as num?)?.toInt() ?? 0,
      unitName: json['unitName']?.toString() ?? '',
      hsn: json['hsn']?.toString() ?? '',
      location: json['location']?.toString() ?? '',
      mrp: (json['mrp'] as num?)?.toDouble() ?? 0.0,
      design: json['design']?.toString() ?? '',
      brand: json['brand']?.toString() ?? '',
      shade: json['shade']?.toString() ?? '',
      grade: json['grade']?.toString() ?? '',
      goodsType: json['goodsType']?.toString() ?? '',
      taxSlab: (json['taxSlab'] as num?)?.toDouble() ?? 0.0,
      state: json['state']?.toString() ?? '24',
      secUCode: (json['secUCode'] as num?)?.toInt() ?? 0,
      secUnit: json['secUnit']?.toString() ?? '',
      conversion: (json['conversion'] as num?)?.toDouble() ?? 1.0,
    );
  }
}

// ============================================================================
// 9. Pending PO Selection Models
// ============================================================================
class MaterialReceiptPendingPoSummary {
  final String poNo;
  final DateTime poDate;
  final int partyCode;
  final String partyName;
  final int totalItems;
  final double totalPoQty;
  final double totalPendQty;
  final List<MaterialReceiptPendingPoLine> lines;

  const MaterialReceiptPendingPoSummary({
    required this.poNo,
    required this.poDate,
    required this.partyCode,
    required this.partyName,
    required this.totalItems,
    required this.totalPoQty,
    required this.totalPendQty,
    required this.lines,
  });

  factory MaterialReceiptPendingPoSummary.fromJson(Map<String, dynamic> json) {
    return MaterialReceiptPendingPoSummary(
      poNo: json['poNo']?.toString() ?? '',
      poDate: DateTime.tryParse(json['poDate']?.toString() ?? '') ?? DateTime.now(),
      partyCode: (json['partyCode'] as num?)?.toInt() ?? 0,
      partyName: json['partyName']?.toString() ?? '',
      totalItems: (json['totalItems'] as num?)?.toInt() ?? 0,
      totalPoQty: (json['totalPoQty'] as num?)?.toDouble() ?? 0.0,
      totalPendQty: (json['totalPendQty'] as num?)?.toDouble() ?? 0.0,
      lines: (json['lines'] as List<dynamic>?)
              ?.map((x) => MaterialReceiptPendingPoLine.fromJson(x as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }

  String get formattedDate {
    return '${poDate.day.toString().padLeft(2, '0')}/${poDate.month.toString().padLeft(2, '0')}/${poDate.year}';
  }
}

class MaterialReceiptPendingPoLine {
  final String poNo;
  final DateTime poDate;
  final int partyCode;
  final String partyName;
  final int pId;
  final int srNo;
  final String itemCode;
  final String itemName;
  final int unitCode;
  final String unitName;
  final int khCode;
  final String khName;
  final String mergeNo;
  final String shade;
  final String grade;
  final String hsn;
  final double poQty;
  final double pendQty;
  final double rate;
  final double disc;
  final double amount;
  final double cgPer;
  final double sgPer;
  final double igPer;

  const MaterialReceiptPendingPoLine({
    required this.poNo,
    required this.poDate,
    required this.partyCode,
    required this.partyName,
    required this.pId,
    required this.srNo,
    required this.itemCode,
    required this.itemName,
    required this.unitCode,
    required this.unitName,
    required this.khCode,
    required this.khName,
    required this.mergeNo,
    required this.shade,
    required this.grade,
    required this.hsn,
    required this.poQty,
    required this.pendQty,
    required this.rate,
    required this.disc,
    required this.amount,
    required this.cgPer,
    required this.sgPer,
    required this.igPer,
  });

  factory MaterialReceiptPendingPoLine.fromJson(Map<String, dynamic> json) {
    return MaterialReceiptPendingPoLine(
      poNo: json['poNo']?.toString() ?? '',
      poDate: DateTime.tryParse(json['poDate']?.toString() ?? '') ?? DateTime.now(),
      partyCode: (json['partyCode'] as num?)?.toInt() ?? 0,
      partyName: json['partyName']?.toString() ?? '',
      pId: (json['pId'] as num?)?.toInt() ?? 0,
      srNo: (json['srNo'] as num?)?.toInt() ?? 1,
      itemCode: json['itemCode']?.toString() ?? '',
      itemName: json['itemName']?.toString() ?? '',
      unitCode: (json['unitCode'] as num?)?.toInt() ?? 0,
      unitName: json['unitName']?.toString() ?? '',
      khCode: (json['khCode'] as num?)?.toInt() ?? 0,
      khName: json['khName']?.toString() ?? '',
      mergeNo: json['mergeNo']?.toString() ?? '',
      shade: json['shade']?.toString() ?? '*',
      grade: json['grade']?.toString() ?? '',
      hsn: json['hsn']?.toString() ?? '',
      poQty: (json['poQty'] as num?)?.toDouble() ?? 0.0,
      pendQty: (json['pendQty'] as num?)?.toDouble() ?? 0.0,
      rate: (json['rate'] as num?)?.toDouble() ?? 0.0,
      disc: (json['disc'] as num?)?.toDouble() ?? 0.0,
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      cgPer: (json['cgPer'] as num?)?.toDouble() ?? 0.0,
      sgPer: (json['sgPer'] as num?)?.toDouble() ?? 0.0,
      igPer: (json['igPer'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

// ============================================================================
// 10. Pending Gate Entry Selection Models
// ============================================================================
class MaterialReceiptPendingGeSummary {
  final String geNo;
  final DateTime geDate;
  final int gateNo;
  final int partyCode;
  final String partyName;
  final String vehicleNo;
  final String chlnNo;
  final DateTime? chlnDate;
  final int totalItems;
  final double totalQty;
  final List<MaterialReceiptPendingGeLine> lines;

  const MaterialReceiptPendingGeSummary({
    required this.geNo,
    required this.geDate,
    required this.gateNo,
    required this.partyCode,
    required this.partyName,
    required this.vehicleNo,
    required this.chlnNo,
    this.chlnDate,
    required this.totalItems,
    required this.totalQty,
    required this.lines,
  });

  factory MaterialReceiptPendingGeSummary.fromJson(Map<String, dynamic> json) {
    return MaterialReceiptPendingGeSummary(
      geNo: json['geNo']?.toString() ?? '',
      geDate: DateTime.tryParse(json['geDate']?.toString() ?? '') ?? DateTime.now(),
      gateNo: (json['gateNo'] as num?)?.toInt() ?? 0,
      partyCode: (json['partyCode'] as num?)?.toInt() ?? 0,
      partyName: json['partyName']?.toString() ?? '',
      vehicleNo: json['vehicleNo']?.toString() ?? '',
      chlnNo: json['chlnNo']?.toString() ?? '',
      chlnDate: json['chlnDate'] != null ? DateTime.tryParse(json['chlnDate'].toString()) : null,
      totalItems: (json['totalItems'] as num?)?.toInt() ?? 0,
      totalQty: (json['totalQty'] as num?)?.toDouble() ?? 0.0,
      lines: (json['lines'] as List<dynamic>?)
              ?.map((x) => MaterialReceiptPendingGeLine.fromJson(x as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }

  String get formattedDate {
    return '${geDate.day.toString().padLeft(2, '0')}/${geDate.month.toString().padLeft(2, '0')}/${geDate.year}';
  }
}

class MaterialReceiptPendingGeLine {
  final String geNo;
  final int gId;
  final int srNo;
  final String poNo;
  final int pId;
  final String itemCode;
  final String itemName;
  final int unitCode;
  final String unitName;
  final int khCode;
  final String khName;
  final String mergeNo;
  final double gateQty;
  final double poQty;
  final double pendQty;

  const MaterialReceiptPendingGeLine({
    required this.geNo,
    required this.gId,
    required this.srNo,
    required this.poNo,
    required this.pId,
    required this.itemCode,
    required this.itemName,
    required this.unitCode,
    required this.unitName,
    required this.khCode,
    required this.khName,
    required this.mergeNo,
    required this.gateQty,
    required this.poQty,
    required this.pendQty,
  });

  factory MaterialReceiptPendingGeLine.fromJson(Map<String, dynamic> json) {
    return MaterialReceiptPendingGeLine(
      geNo: json['geNo']?.toString() ?? '',
      gId: (json['gId'] as num?)?.toInt() ?? 0,
      srNo: (json['srNo'] as num?)?.toInt() ?? 1,
      poNo: json['poNo']?.toString() ?? '',
      pId: (json['pId'] as num?)?.toInt() ?? 0,
      itemCode: json['itemCode']?.toString() ?? '',
      itemName: json['itemName']?.toString() ?? '',
      unitCode: (json['unitCode'] as num?)?.toInt() ?? 0,
      unitName: json['unitName']?.toString() ?? '',
      khCode: (json['khCode'] as num?)?.toInt() ?? 0,
      khName: json['khName']?.toString() ?? '',
      mergeNo: json['mergeNo']?.toString() ?? '',
      gateQty: (json['gateQty'] as num?)?.toDouble() ?? 0.0,
      poQty: (json['poQty'] as num?)?.toDouble() ?? 0.0,
      pendQty: (json['pendQty'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

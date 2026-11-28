import 'dart:convert';
import '../../config/api_config.dart';
import '../../services/api_client.dart';
import 'material_receipt_models.dart';

class MaterialReceiptService {
  String get baseUrl => '${ApiConfig.baseUrl}/MaterialReceipt';

  // 1. Fetch Books
  Future<List<MaterialReceiptBook>> fetchBooks() async {
    final resp = await ApiClient.instance.get('$baseUrl/books');
    if (resp.statusCode == 200) {
      final jsonMap = jsonDecode(resp.body) as Map<String, dynamic>;
      if (jsonMap['success'] == true && jsonMap['data'] != null) {
        final list = jsonMap['data'] as List<dynamic>;
        return list.map((x) => MaterialReceiptBook.fromJson(x as Map<String, dynamic>)).toList();
      }
      throw Exception(jsonMap['message']?.toString() ?? 'Failed to load books.');
    }
    throw Exception('Failed to load Material Receipt books (HTTP ${resp.statusCode}).');
  }

  // 2. Fetch Lookups
  Future<MaterialReceiptLookups> fetchLookups({String book = 'Row Material', DateTime? targetDate}) async {
    final qp = <String, String>{'book': book};
    if (targetDate != null) {
      qp['targetDate'] = targetDate.toIso8601String().substring(0, 10);
    }
    final resp = await ApiClient.instance.get('$baseUrl/lookups', queryParams: qp);
    if (resp.statusCode == 200) {
      final jsonMap = jsonDecode(resp.body) as Map<String, dynamic>;
      if (jsonMap['success'] == true && jsonMap['data'] != null) {
        return MaterialReceiptLookups.fromJson(Map<String, dynamic>.from(jsonMap['data'] as Map));
      }
      throw Exception(jsonMap['message']?.toString() ?? 'Failed to load lookups.');
    }
    throw Exception('Failed to load Material Receipt lookups (HTTP ${resp.statusCode}).');
  }

  // 3. Fetch Receipts List (Paged with KPIs)
  Future<MaterialReceiptPagedList> fetchReceipts({
    String book = 'Row Material',
    int page = 1,
    int pageSize = 50,
    String? search,
    DateTime? fromDate,
    DateTime? toDate,
  }) async {
    final qp = <String, String>{
      'book': book,
      'page': '$page',
      'pageSize': '$pageSize',
    };
    if (search != null && search.trim().isNotEmpty) {
      qp['search'] = search.trim();
    }
    if (fromDate != null) {
      qp['fromDate'] = fromDate.toIso8601String().substring(0, 10);
    }
    if (toDate != null) {
      qp['toDate'] = toDate.toIso8601String().substring(0, 10);
    }

    final resp = await ApiClient.instance.get('$baseUrl/list', queryParams: qp);
    if (resp.statusCode == 200) {
      final jsonMap = jsonDecode(resp.body) as Map<String, dynamic>;
      if (jsonMap['success'] == true && jsonMap['data'] != null) {
        return MaterialReceiptPagedList.fromJson(Map<String, dynamic>.from(jsonMap['data'] as Map));
      }
      throw Exception(jsonMap['message']?.toString() ?? 'Failed to fetch receipts list.');
    }
    throw Exception('Failed to fetch Material Receipts (HTTP ${resp.statusCode}).');
  }

  // 4. Fetch Receipt Detail
  Future<Map<String, dynamic>> fetchReceiptDetail(String mrnNo) async {
    final resp = await ApiClient.instance.get(
      '$baseUrl/detail',
      queryParams: {'mrnNo': mrnNo},
    );
    if (resp.statusCode == 200) {
      final jsonMap = jsonDecode(resp.body) as Map<String, dynamic>;
      if (jsonMap['success'] == true && jsonMap['data'] != null) {
        return Map<String, dynamic>.from(jsonMap['data'] as Map);
      }
      throw Exception(jsonMap['message']?.toString() ?? 'Failed to fetch receipt detail.');
    }
    throw Exception('Failed to load receipt detail (HTTP ${resp.statusCode}).');
  }

  // 5. Search Parties / Suppliers
  Future<List<MaterialReceiptPartyLookup>> searchParties({String? query}) async {
    final qp = <String, String>{};
    if (query != null && query.trim().isNotEmpty) {
      qp['query'] = query.trim();
    }
    final resp = await ApiClient.instance.get('$baseUrl/parties', queryParams: qp);
    if (resp.statusCode == 200) {
      final jsonMap = jsonDecode(resp.body) as Map<String, dynamic>;
      if (jsonMap['success'] == true && jsonMap['data'] != null) {
        final list = jsonMap['data'] as List<dynamic>;
        return list.map((x) => MaterialReceiptPartyLookup.fromJson(x as Map<String, dynamic>)).toList();
      }
      throw Exception(jsonMap['message']?.toString() ?? 'Failed to search parties.');
    }
    throw Exception('Failed to search parties (HTTP ${resp.statusCode}).');
  }

  // 6. Search Items Catalog
  Future<List<MaterialReceiptItemLookup>> searchItems({String? query}) async {
    final qp = <String, String>{};
    if (query != null && query.trim().isNotEmpty) {
      qp['query'] = query.trim();
    }
    final resp = await ApiClient.instance.get('$baseUrl/items', queryParams: qp);
    if (resp.statusCode == 200) {
      final jsonMap = jsonDecode(resp.body) as Map<String, dynamic>;
      if (jsonMap['success'] == true && jsonMap['data'] != null) {
        final list = jsonMap['data'] as List<dynamic>;
        return list.map((x) => MaterialReceiptItemLookup.fromJson(x as Map<String, dynamic>)).toList();
      }
      throw Exception(jsonMap['message']?.toString() ?? 'Failed to search items.');
    }
    throw Exception('Failed to search items (HTTP ${resp.statusCode}).');
  }

  // 7. Fetch Merge Numbers
  Future<List<String>> fetchMergeNumbers(String itemCode) async {
    final resp = await ApiClient.instance.get(
      '$baseUrl/merge-numbers',
      queryParams: {'itemCode': itemCode},
    );
    if (resp.statusCode == 200) {
      final jsonMap = jsonDecode(resp.body) as Map<String, dynamic>;
      if (jsonMap['success'] == true && jsonMap['data'] != null) {
        final list = jsonMap['data'] as List<dynamic>;
        return list.map((e) => e.toString()).toList();
      }
      return [];
    }
    return [];
  }

  // 8. Fetch Shades
  Future<List<String>> fetchShades() async {
    final resp = await ApiClient.instance.get('$baseUrl/shades');
    if (resp.statusCode == 200) {
      final jsonMap = jsonDecode(resp.body) as Map<String, dynamic>;
      if (jsonMap['success'] == true && jsonMap['data'] != null) {
        final list = jsonMap['data'] as List<dynamic>;
        return list.map((e) => e.toString()).toList();
      }
      return [];
    }
    return [];
  }

  // 9. Fetch Remarks Autocomplete
  Future<List<String>> fetchRemarks({String? query}) async {
    final qp = <String, String>{};
    if (query != null && query.trim().isNotEmpty) {
      qp['query'] = query.trim();
    }
    final resp = await ApiClient.instance.get('$baseUrl/remarks', queryParams: qp);
    if (resp.statusCode == 200) {
      final jsonMap = jsonDecode(resp.body) as Map<String, dynamic>;
      if (jsonMap['success'] == true && jsonMap['data'] != null) {
        final list = jsonMap['data'] as List<dynamic>;
        return list.map((e) => e.toString()).toList();
      }
      return [];
    }
    return [];
  }

  // 10. Fetch Pending Purchase Orders
  Future<List<MaterialReceiptPendingPoSummary>> fetchPendingPos({int? partyCode, String? search}) async {
    final qp = <String, String>{};
    if (partyCode != null && partyCode > 0) {
      qp['partyCode'] = '$partyCode';
    }
    if (search != null && search.trim().isNotEmpty) {
      qp['search'] = search.trim();
    }
    final resp = await ApiClient.instance.get('$baseUrl/pending-pos', queryParams: qp);
    if (resp.statusCode == 200) {
      final jsonMap = jsonDecode(resp.body) as Map<String, dynamic>;
      if (jsonMap['success'] == true && jsonMap['data'] != null) {
        final list = jsonMap['data'] as List<dynamic>;
        return list.map((x) => MaterialReceiptPendingPoSummary.fromJson(x as Map<String, dynamic>)).toList();
      }
      throw Exception(jsonMap['message']?.toString() ?? 'Failed to fetch pending POs.');
    }
    throw Exception('Failed to fetch pending POs (HTTP ${resp.statusCode}).');
  }

  // 11. Fetch Pending Gate Entries
  Future<List<MaterialReceiptPendingGeSummary>> fetchPendingGateEntries({int? partyCode, String? search}) async {
    final qp = <String, String>{};
    if (partyCode != null && partyCode > 0) {
      qp['partyCode'] = '$partyCode';
    }
    if (search != null && search.trim().isNotEmpty) {
      qp['search'] = search.trim();
    }
    final resp = await ApiClient.instance.get('$baseUrl/pending-ges', queryParams: qp);
    if (resp.statusCode == 200) {
      final jsonMap = jsonDecode(resp.body) as Map<String, dynamic>;
      if (jsonMap['success'] == true && jsonMap['data'] != null) {
        final list = jsonMap['data'] as List<dynamic>;
        return list.map((x) => MaterialReceiptPendingGeSummary.fromJson(x as Map<String, dynamic>)).toList();
      }
      throw Exception(jsonMap['message']?.toString() ?? 'Failed to fetch pending Gate Entries.');
    }
    throw Exception('Failed to fetch pending Gate Entries (HTTP ${resp.statusCode}).');
  }

  // 12. Fetch Charges
  Future<List<MaterialReceiptCharge>> fetchCharges({String? mrnNo}) async {
    final qp = <String, String>{};
    if (mrnNo != null && mrnNo.trim().isNotEmpty) {
      qp['mrnNo'] = mrnNo.trim();
    }
    final resp = await ApiClient.instance.get('$baseUrl/charges', queryParams: qp);
    if (resp.statusCode == 200) {
      final jsonMap = jsonDecode(resp.body) as Map<String, dynamic>;
      if (jsonMap['success'] == true && jsonMap['data'] != null) {
        final list = jsonMap['data'] as List<dynamic>;
        return list.map((x) => MaterialReceiptCharge.fromJson(x as Map<String, dynamic>)).toList();
      }
      return [];
    }
    return [];
  }

  // 13. Save Receipt
  Future<String> saveReceipt(Map<String, dynamic> payload) async {
    final resp = await ApiClient.instance.post(
      '$baseUrl/save',
      body: jsonEncode(payload),
      headers: {'Content-Type': 'application/json'},
    );
    final jsonMap = jsonDecode(resp.body) as Map<String, dynamic>;
    if (resp.statusCode == 200 && jsonMap['success'] == true) {
      return jsonMap['data']?.toString() ?? 'SAVED';
    }
    throw Exception(jsonMap['message']?.toString() ?? 'Failed to save Material Receipt.');
  }

  // 14. Delete Receipt
  Future<bool> deleteReceipt(String mrnNo) async {
    final url = '$baseUrl?mrnNo=${Uri.encodeQueryComponent(mrnNo)}';
    final resp = await ApiClient.instance.delete(url);
    final jsonMap = jsonDecode(resp.body) as Map<String, dynamic>;
    if (resp.statusCode == 200 && jsonMap['success'] == true) {
      return true;
    }
    throw Exception(jsonMap['message']?.toString() ?? 'Failed to delete Material Receipt.');
  }
}

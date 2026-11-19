import 'dart:convert';
import '../../config/api_config.dart';
import '../../services/api_client.dart';
import 'gate_entry_models.dart';

class GateEntryService {
  String get baseUrl => '${ApiConfig.baseUrl}/GateEntry';

  Future<GateEntryLookups> fetchLookups() async {
    final resp = await ApiClient.instance.get('$baseUrl/lookups');
    if (resp.statusCode == 200) {
      final jsonMap = jsonDecode(resp.body) as Map<String, dynamic>;
      if (jsonMap['success'] == true && jsonMap['data'] != null) {
        return GateEntryLookups.fromJson(Map<String, dynamic>.from(jsonMap['data'] as Map));
      }
      throw Exception(jsonMap['message']?.toString() ?? 'Failed to load lookups.');
    }
    throw Exception('Failed to load Gate Entry lookups (HTTP ${resp.statusCode}).');
  }

  Future<GateEntryNextNumbers> fetchNextNumbers(DateTime date) async {
    final resp = await ApiClient.instance.get(
      '$baseUrl/next-numbers',
      queryParams: {'date': date.toIso8601String().substring(0, 10)},
    );
    if (resp.statusCode == 200) {
      final jsonMap = jsonDecode(resp.body) as Map<String, dynamic>;
      if (jsonMap['success'] == true && jsonMap['data'] != null) {
        return GateEntryNextNumbers.fromJson(Map<String, dynamic>.from(jsonMap['data'] as Map));
      }
      throw Exception(jsonMap['message']?.toString() ?? 'Failed to generate next Gate Entry numbers.');
    }
    throw Exception('Failed to fetch next numbers (HTTP ${resp.statusCode}).');
  }

  Future<GateEntrySupplierPagedResult> fetchSuppliers({
    String? search,
    int page = 1,
    int pageSize = 100,
  }) async {
    final qp = <String, String>{
      'page': '$page',
      'pageSize': '$pageSize',
    };
    if (search != null && search.trim().isNotEmpty) {
      qp['search'] = search.trim();
    }

    final resp = await ApiClient.instance.get('$baseUrl/suppliers', queryParams: qp);
    if (resp.statusCode == 200) {
      final jsonMap = jsonDecode(resp.body) as Map<String, dynamic>;
      if (jsonMap['success'] == true && jsonMap['data'] != null) {
        return GateEntrySupplierPagedResult.fromJson(Map<String, dynamic>.from(jsonMap['data'] as Map));
      }
      throw Exception(jsonMap['message']?.toString() ?? 'Failed to fetch suppliers.');
    }
    throw Exception('Failed to fetch suppliers (HTTP ${resp.statusCode}).');
  }

  Future<GateEntrySupplier?> fetchSupplierById(int partyCode) async {
    final resp = await ApiClient.instance.get('$baseUrl/suppliers/$partyCode');
    if (resp.statusCode == 200) {
      final jsonMap = jsonDecode(resp.body) as Map<String, dynamic>;
      if (jsonMap['success'] == true && jsonMap['data'] != null) {
        return GateEntrySupplier.fromJson(Map<String, dynamic>.from(jsonMap['data'] as Map));
      }
    }
    return null;
  }

  Future<List<GateEntryItemCatalog>> fetchItems({String? search, int limit = 150}) async {
    final qp = <String, String>{'limit': '$limit'};
    if (search != null && search.trim().isNotEmpty) {
      qp['search'] = search.trim();
    }

    final resp = await ApiClient.instance.get('$baseUrl/items', queryParams: qp);
    if (resp.statusCode == 200) {
      final jsonMap = jsonDecode(resp.body) as Map<String, dynamic>;
      if (jsonMap['success'] == true && jsonMap['data'] != null) {
        return (jsonMap['data'] as List)
            .map((e) => GateEntryItemCatalog.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
      throw Exception(jsonMap['message']?.toString() ?? 'Failed to fetch item catalog.');
    }
    throw Exception('Failed to fetch item catalog (HTTP ${resp.statusCode}).');
  }

  Future<List<String>> fetchRemarks({String? search}) async {
    final qp = <String, String>{};
    if (search != null && search.trim().isNotEmpty) {
      qp['search'] = search.trim();
    }

    final resp = await ApiClient.instance.get('$baseUrl/remarks', queryParams: qp);
    if (resp.statusCode == 200) {
      final jsonMap = jsonDecode(resp.body) as Map<String, dynamic>;
      if (jsonMap['success'] == true && jsonMap['data'] != null) {
        return (jsonMap['data'] as List).map((e) => e.toString()).toList();
      }
    }
    return [];
  }

  Future<List<GateEntryPendingPoSummary>> fetchPendingPos({int? partyCode, String? search}) async {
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
        return (jsonMap['data'] as List)
            .map((e) => GateEntryPendingPoSummary.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
      throw Exception(jsonMap['message']?.toString() ?? 'Failed to load pending POs.');
    }
    throw Exception('Failed to load pending POs (HTTP ${resp.statusCode}).');
  }

  Future<GateEntryPagedList> fetchRecords({
    String? search,
    String? mode,
    DateTime? fromDate,
    DateTime? toDate,
    int page = 1,
    int pageSize = 25,
  }) async {
    final qp = <String, String>{
      'page': '$page',
      'pageSize': '$pageSize',
    };
    if (search != null && search.trim().isNotEmpty) qp['search'] = search.trim();
    if (mode != null && mode != 'All') qp['mode'] = mode;
    if (fromDate != null) qp['fromDate'] = fromDate.toIso8601String().substring(0, 10);
    if (toDate != null) qp['toDate'] = toDate.toIso8601String().substring(0, 10);

    final resp = await ApiClient.instance.get(baseUrl, queryParams: qp);
    if (resp.statusCode == 200) {
      final jsonMap = jsonDecode(resp.body) as Map<String, dynamic>;
      if (jsonMap['success'] == true && jsonMap['data'] != null) {
        return GateEntryPagedList.fromJson(Map<String, dynamic>.from(jsonMap['data'] as Map));
      }
      throw Exception(jsonMap['message']?.toString() ?? 'Failed to fetch gate entries.');
    }
    throw Exception('Failed to fetch gate entries (HTTP ${resp.statusCode}).');
  }

  Future<GateEntryDetail> fetchByCode(String code) async {
    final resp = await ApiClient.instance.get('$baseUrl/detail', queryParams: {'code': code});
    if (resp.statusCode == 200) {
      final jsonMap = jsonDecode(resp.body) as Map<String, dynamic>;
      if (jsonMap['success'] == true && jsonMap['data'] != null) {
        return GateEntryDetail.fromJson(Map<String, dynamic>.from(jsonMap['data'] as Map));
      }
      throw Exception(jsonMap['message']?.toString() ?? 'Gate Entry not found.');
    }
    throw Exception('Failed to load Gate Entry $code (HTTP ${resp.statusCode}).');
  }

  Future<GateEntryDetail> createEntry(GateEntryCreateRequest req) async {
    final resp = await ApiClient.instance.post(baseUrl, body: req.toJson());
    final jsonMap = jsonDecode(resp.body) as Map<String, dynamic>;
    if (resp.statusCode == 200 && jsonMap['success'] == true && jsonMap['data'] != null) {
      return GateEntryDetail.fromJson(Map<String, dynamic>.from(jsonMap['data'] as Map));
    }
    throw Exception(jsonMap['message']?.toString() ?? 'Failed to save Gate Entry.');
  }

  Future<GateEntryDetail> updateEntry(String code, GateEntryCreateRequest req) async {
    final resp = await ApiClient.instance.put(
      '$baseUrl?code=${Uri.encodeQueryComponent(code)}',
      body: req.toJson(),
    );
    final jsonMap = jsonDecode(resp.body) as Map<String, dynamic>;
    if (resp.statusCode == 200 && jsonMap['success'] == true && jsonMap['data'] != null) {
      return GateEntryDetail.fromJson(Map<String, dynamic>.from(jsonMap['data'] as Map));
    }
    throw Exception(jsonMap['message']?.toString() ?? 'Failed to update Gate Entry.');
  }

  Future<void> deleteEntry(String code) async {
    final resp = await ApiClient.instance.delete(baseUrl, queryParams: {'code': code});
    final jsonMap = jsonDecode(resp.body) as Map<String, dynamic>;
    if (resp.statusCode == 200 && jsonMap['success'] == true) {
      return;
    }
    throw Exception(jsonMap['message']?.toString() ?? 'Failed to delete Gate Entry.');
  }
}

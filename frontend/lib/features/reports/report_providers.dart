import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/config/env.dart';
import 'report_models.dart';

class ReportsRepository {
  ReportsRepository(this._api);
  final ApiClient _api;

  Future<List<ReportMetadata>> listMine() async {
    final res = await _api.getJson('/reports');
    return (res['items'] as List? ?? [])
        .whereType<Map>()
        .map((e) => ReportMetadata.fromJson(e.cast<String, dynamic>()))
        .toList();
  }

  Future<ReportMetadata> generate() async {
    final res = await _api.postJson('/reports');
    return ReportMetadata.fromJson(res);
  }

  Future<void> delete(String id) async {
    await _api.delete('/reports/$id');
  }

  /// Direct download URL. On web this opens in a new tab so the user keeps
  /// the app open.
  String downloadUrl(String id) => '${Env.apiBaseUrl}/api/reports/$id/download';
}

final reportsRepositoryProvider = Provider<ReportsRepository>(
  (ref) => ReportsRepository(ref.watch(apiClientProvider)),
);

final myReportsProvider = FutureProvider.autoDispose<List<ReportMetadata>>(
  (ref) => ref.watch(reportsRepositoryProvider).listMine(),
);

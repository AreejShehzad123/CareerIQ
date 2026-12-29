import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import 'scholarships_models.dart';

final scholarshipFilterProvider = StateProvider<ScholarshipFilter>(
  (_) => const ScholarshipFilter(),
);

/// Loaded again on every visit, so new live scholarships appear.
final scholarshipsListProvider = FutureProvider.autoDispose<List<Scholarship>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final filter = ref.watch(scholarshipFilterProvider);
  final res = await api.getJson(
    '/scholarships',
    query: {'per_page': 100, ...filter.toQueryParams()},
  );
  final items = (res['items'] as List? ?? [])
      .cast<Map<String, dynamic>>()
      .map(Scholarship.fromJson)
      .toList();
  return items;
});

final scholarshipStatsProvider = FutureProvider.autoDispose<ScholarshipStats>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.getJson('/scholarships/stats');
  return ScholarshipStats.fromJson(res);
});

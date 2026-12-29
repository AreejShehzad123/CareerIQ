import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import 'internships_models.dart';

final internshipFilterProvider =
    StateProvider<InternshipFilter>((_) => const InternshipFilter());

/// autoDispose so a failed or older list is fetched again on the next visit.
final internshipsListProvider =
    FutureProvider.autoDispose<List<Internship>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final filter = ref.watch(internshipFilterProvider);
  final res = await api.getJson(
    '/internships',
    query: {'per_page': 100, ...filter.toQueryParams()},
  );
  return (res['items'] as List? ?? [])
      .cast<Map<String, dynamic>>()
      .map(Internship.fromJson)
      .toList();
});

final internshipStatsProvider =
    FutureProvider.autoDispose<InternshipStats>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.getJson('/internships/stats');
  return InternshipStats.fromJson(res);
});

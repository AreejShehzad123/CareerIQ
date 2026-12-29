import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import 'universities_models.dart';

final universityFilterProvider = StateProvider<UniversityFilter>(
  (_) => const UniversityFilter(),
);

final universitiesListProvider = FutureProvider<List<University>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final filter = ref.watch(universityFilterProvider);
  final res = await api.getJson(
    '/universities',
    query: {'per_page': 50, ...filter.toQueryParams()},
  );
  return (res['items'] as List? ?? [])
      .cast<Map<String, dynamic>>()
      .map(University.fromJson)
      .toList();
});

final universityStatsProvider = FutureProvider<UniversityStats>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.getJson('/universities/stats');
  return UniversityStats.fromJson(res);
});

final universityPreferencesProvider = StateProvider<UniversityPreferences>(
  (_) => const UniversityPreferences(),
);

/// autoDispose so a newly completed assessment shows up on the next visit.
final recommendedUniversitiesProvider =
    FutureProvider.autoDispose<RecommendedUniversities>((ref) async {
  final api = ref.watch(apiClientProvider);
  final prefs = ref.watch(universityPreferencesProvider);
  final res = await api.getJson(
    '/universities/recommended',
    query: prefs.toQueryParams(),
  );
  return RecommendedUniversities.fromJson(res);
});

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import 'compare_models.dart';

const maxComparedCareers = 3;

/// The careers ticked in the picker.
final selectedCareerSlugsProvider = StateProvider<List<String>>((_) => []);

/// The careers the user pressed "Compare Careers" for.
final comparedCareerSlugsProvider = StateProvider<List<String>>((_) => []);

final comparisonProvider =
    FutureProvider<List<ComparisonItem>>((ref) async {
  final slugs = ref.watch(comparedCareerSlugsProvider);
  if (slugs.length < 2) return [];
  final api = ref.watch(apiClientProvider);
  final res = await api.getJson('/compare/careers',
      query: {'slugs': slugs.join(',')});
  return (res['items'] as List? ?? [])
      .cast<Map<String, dynamic>>()
      .map(ComparisonItem.fromJson)
      .toList();
});

final popularPairsProvider = FutureProvider<List<PopularPair>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.getJson('/compare/popular-pairs');
  return (res['pairs'] as List? ?? [])
      .cast<Map<String, dynamic>>()
      .map(PopularPair.fromJson)
      .toList();
});

/// Every career in the catalog, for the picker. The server sends at most 50 at a time.
final allCareersProvider = FutureProvider<List<Map<String, String>>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final careers = <Map<String, String>>[];
  for (var page = 1;; page++) {
    final res = await api.getJson('/catalog/careers', query: {'per_page': 50, 'page': page});
    final items = (res['items'] as List? ?? []).cast<Map<String, dynamic>>();
    careers.addAll([
      for (final c in items) {'slug': c['slug']?.toString() ?? '', 'title': c['title']?.toString() ?? ''},
    ]);
    if (items.isEmpty || careers.length >= ((res['total'] as num?) ?? 0)) return careers;
  }
});

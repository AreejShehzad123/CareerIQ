import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import 'recommendation_models.dart';

class RecommendationsRepository {
  RecommendationsRepository(this._api);
  final ApiClient _api;

  Future<RecommendationsResponse> list({
    int page = 1,
    int perPage = 20,
    double? minScore,
  }) async {
    final res = await _api.getJson(
      '/recommendations',
      query: {
        'page': page,
        'per_page': perPage,
        if (minScore != null) 'min_score': minScore,
      },
    );
    return RecommendationsResponse.fromJson(res);
  }

  Future<RecommendationsResponse> regenerate() async {
    final res = await _api.postJson('/recommendations/generate');
    // The POST returns the FRESH list with items under `items`. Tests expect
    // the same shape as GET.
    return RecommendationsResponse.fromJson({
      'status': res['status'],
      'items': res['items'] ?? [],
      'total': (res['items'] as List? ?? []).length,
      'components_used': res['components_used'] ?? [],
      'generated_at': res['generated_at'],
      'message': res['message'],
    });
  }

  Future<CareerMatch> detail(String slug) async {
    final res = await _api.getJson('/recommendations/$slug');
    return CareerMatch.fromJson(res);
  }
}

final recommendationsRepositoryProvider = Provider<RecommendationsRepository>(
  (ref) => RecommendationsRepository(ref.watch(apiClientProvider)),
);

/// Current user's ranked matches (first page by default). Refresh by invalidating.
final recommendationsProvider =
    FutureProvider.autoDispose<RecommendationsResponse>((ref) async {
  return ref.watch(recommendationsRepositoryProvider).list(perPage: 100);
});

final recommendationDetailProvider =
    FutureProvider.autoDispose.family<CareerMatch, String>((ref, slug) async {
  return ref.watch(recommendationsRepositoryProvider).detail(slug);
});

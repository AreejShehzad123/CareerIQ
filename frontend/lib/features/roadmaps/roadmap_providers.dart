import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import 'roadmap_models.dart';

class RoadmapsRepository {
  RoadmapsRepository(this._api);
  final ApiClient _api;

  Future<GapAnalysis> gaps(String careerSlug) async {
    final res = await _api.getJson('/gaps/$careerSlug');
    return GapAnalysis.fromJson(res);
  }

  Future<Roadmap> generate(String careerSlug) async {
    final res = await _api.postJson('/roadmaps/$careerSlug');
    return Roadmap.fromJson(res);
  }

  Future<Roadmap> get(String careerSlug) async {
    final res = await _api.getJson('/roadmaps/$careerSlug');
    return Roadmap.fromJson(res);
  }

  Future<void> delete(String careerSlug) async {
    await _api.delete('/roadmaps/$careerSlug');
  }

  Future<List<RoadmapSummary>> listMine() async {
    final res = await _api.getJson('/roadmaps');
    return (res['items'] as List? ?? [])
        .whereType<Map>()
        .map((e) => RoadmapSummary.fromJson(e.cast<String, dynamic>()))
        .toList();
  }

  Future<Roadmap> toggleStep(String careerSlug, String stepId) async {
    final res = await _api.postJson('/roadmaps/$careerSlug/steps/$stepId/toggle');
    return Roadmap.fromJson(res);
  }
}

final roadmapsRepositoryProvider = Provider<RoadmapsRepository>(
  (ref) => RoadmapsRepository(ref.watch(apiClientProvider)),
);

final gapAnalysisProvider =
    FutureProvider.autoDispose.family<GapAnalysis, String>((ref, slug) async {
  return ref.watch(roadmapsRepositoryProvider).gaps(slug);
});

final myRoadmapsProvider = FutureProvider.autoDispose<List<RoadmapSummary>>(
  (ref) => ref.watch(roadmapsRepositoryProvider).listMine(),
);

/// Returns the saved roadmap for a career, or null if none exists yet.
final roadmapProvider =
    FutureProvider.autoDispose.family<Roadmap?, String>((ref, slug) async {
  try {
    return await ref.watch(roadmapsRepositoryProvider).get(slug);
  } on ApiException catch (e) {
    if (e.statusCode == 404) return null;
    rethrow;
  }
});

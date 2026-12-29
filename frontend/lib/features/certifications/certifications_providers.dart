import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../recommendations/for_field.dart';
import 'certifications_models.dart';

final certFilterProvider = StateProvider<CertFilter>((_) => const CertFilter());

final certCatalogProvider =
    FutureProvider.autoDispose<List<Certification>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final filter = ref.watch(certFilterProvider);
  final res = await api.getJson('/certifications',
      query: filter.toQueryParams());
  return (res['items'] as List? ?? [])
      .cast<Map<String, dynamic>>()
      .map(Certification.fromJson)
      .toList();
});

final myCertsProvider = FutureProvider.autoDispose<MyCertsData>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.getJson('/certifications/mine');
  return MyCertsData.fromJson(res);
});

/// autoDispose so a newly completed assessment shows up on the next visit.
final recommendedCertsProvider =
    FutureProvider.autoDispose<RecommendedCertifications>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.getJson('/certifications/recommended');
  return RecommendedCertifications.fromJson(res);
});

class CertActions {
  CertActions(this.ref);
  final Ref ref;

  /// Adds a certification to the tracker, or changes one that is already there.
  Future<void> add(String slug, {String status = 'planned', int progress = 0}) async {
    final api = ref.read(apiClientProvider);
    await api.postJson('/certifications/mine/$slug',
        body: {'status': status, 'progress_percent': progress});
    _reload();
  }

  Future<void> remove(String slug) async {
    await ref.read(apiClientProvider).delete('/certifications/mine/$slug');
    _reload();
  }

  void _reload() {
    ref.invalidate(myCertsProvider);
    ref.invalidate(recommendedCertsProvider);
    ref.invalidate(forFieldProvider('certifications'));
  }
}

final certActionsProvider = Provider<CertActions>((ref) => CertActions(ref));

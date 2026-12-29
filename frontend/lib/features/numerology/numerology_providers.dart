import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import 'numerology_models.dart';

final numerologyProfileProvider =
    FutureProvider.autoDispose<NumerologyProfile?>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.getJson('/numerology/profile');
  return NumerologyProfile.fromJson(res);
});

final numberCatalogProvider =
    FutureProvider.autoDispose<List<NumberCatalogItem>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.getJson('/numerology/numbers');
  return (res['items'] as List? ?? [])
      .cast<Map<String, dynamic>>()
      .map(NumberCatalogItem.fromJson)
      .toList();
});

final careerInsightsProvider =
    FutureProvider.autoDispose<CareerInsights>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.getJson('/numerology/career-insights');
  return CareerInsights.fromJson(res);
});

class NumerologyActions {
  NumerologyActions(this.ref);
  final Ref ref;

  Future<void> save({required String fullName, required String birthDate}) async {
    final api = ref.read(apiClientProvider);
    await api.postJson('/numerology/profile',
        body: {'full_name': fullName, 'birth_date': birthDate});
    ref.invalidate(numerologyProfileProvider);
    ref.invalidate(careerInsightsProvider);
  }
}

final numerologyActionsProvider =
    Provider<NumerologyActions>((ref) => NumerologyActions(ref));

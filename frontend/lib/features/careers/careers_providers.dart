import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import 'career_models.dart';

const int careersPerPage = 12;

final careersProvider = FutureProvider.autoDispose.family<CareerPage, CareersQuery>((ref, query) async {
  final api = ref.watch(apiClientProvider);
  final json = await api.getJson('/catalog/careers', query: {
    'page': query.page,
    'per_page': careersPerPage,
    if (query.q.isNotEmpty) 'q': query.q,
    if (query.field.isNotEmpty) 'field': query.field,
  });
  return CareerPage.fromJson(json);
});

final fieldsProvider = FutureProvider.autoDispose<FieldsSummary>((ref) async {
  final api = ref.watch(apiClientProvider);
  return FieldsSummary.fromJson(await api.getJson('/catalog/fields'));
});

final careerDetailProvider = FutureProvider.autoDispose.family<CareerDetail, String>((ref, slug) async {
  final api = ref.watch(apiClientProvider);
  return CareerDetail.fromJson(await api.getJson('/catalog/careers/$slug'));
});

class HealthStatus {
  HealthStatus({required this.apiUp, required this.databaseUp});

  final bool apiUp;
  final bool databaseUp;
}

/// Checks the backend and database; used by the dashboard connection card.
final healthProvider = FutureProvider.autoDispose<HealthStatus>((ref) async {
  final api = ref.watch(apiClientProvider);
  try {
    final json = await api.getJson('/health');
    return HealthStatus(apiUp: true, databaseUp: json['database'] == 'up');
  } on ApiException catch (e) {
    // A 503 from /health still means the API itself answered.
    return HealthStatus(apiUp: e.statusCode != null, databaseUp: false);
  }
});

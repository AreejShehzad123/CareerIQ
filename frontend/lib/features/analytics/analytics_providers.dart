import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import 'analytics_models.dart';

final analyticsProvider = FutureProvider.autoDispose<AnalyticsData>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.getJson('/analytics/me');
  return AnalyticsData.fromJson(res);
});

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import 'insights_models.dart';

final insightsListProvider = FutureProvider.autoDispose<List<MarketInsight>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.getJson('/insights');
  return (res['items'] as List? ?? [])
      .cast<Map<String, dynamic>>()
      .map(MarketInsight.fromJson)
      .toList();
});

final topGrowingProvider = FutureProvider.autoDispose<List<MarketInsight>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.getJson('/insights/top-growing');
  return (res['items'] as List? ?? [])
      .cast<Map<String, dynamic>>()
      .map(MarketInsight.fromJson)
      .toList();
});

final topPayingProvider = FutureProvider.autoDispose<List<MarketInsight>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.getJson('/insights/top-paying');
  return (res['items'] as List? ?? [])
      .cast<Map<String, dynamic>>()
      .map(MarketInsight.fromJson)
      .toList();
});

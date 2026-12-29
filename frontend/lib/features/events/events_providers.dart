import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import 'events_models.dart';

final eventFilterProvider = StateProvider<EventFilter>((_) => const EventFilter());

/// autoDispose so a failed or older list is fetched again on the next visit.
final eventsListProvider = FutureProvider.autoDispose<List<Event>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final filter = ref.watch(eventFilterProvider);
  final res = await api.getJson('/events', query: filter.toQueryParams());
  return (res['items'] as List? ?? [])
      .cast<Map<String, dynamic>>()
      .map(Event.fromJson)
      .toList();
});

final recommendedEventsProvider =
    FutureProvider.autoDispose<RecommendedEvents>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.getJson('/events/recommended');
  return RecommendedEvents.fromJson(res);
});

final eventStatsProvider = FutureProvider.autoDispose<EventStats>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.getJson('/events/stats');
  return EventStats.fromJson(res);
});

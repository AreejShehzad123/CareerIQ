import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import 'mentors_models.dart';

final mentorFilterProvider =
    StateProvider<MentorFilter>((_) => const MentorFilter());

/// autoDispose so a failed or older list is fetched again on the next visit.
final mentorsListProvider = FutureProvider.autoDispose<List<Mentor>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final filter = ref.watch(mentorFilterProvider);
  final res = await api.getJson('/mentors', query: filter.toQueryParams());
  return (res['items'] as List? ?? [])
      .cast<Map<String, dynamic>>()
      .map(Mentor.fromJson)
      .toList();
});

final recommendedMentorsProvider =
    FutureProvider.autoDispose<RecommendedMentors>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.getJson('/mentors/recommended');
  return RecommendedMentors.fromJson(res);
});

final mentorStatsProvider = FutureProvider.autoDispose<MentorStats>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.getJson('/mentors/stats');
  return MentorStats.fromJson(res);
});

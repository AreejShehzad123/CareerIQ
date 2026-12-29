import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import 'achievements_models.dart';

final myAchievementsProvider =
    FutureProvider.autoDispose<AchievementsSummary>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.getJson('/achievements/my');
  return AchievementsSummary.fromJson(res);
});

final leaderboardProvider =
    FutureProvider.autoDispose<List<LeaderboardEntry>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.getJson('/achievements/leaderboard');
  return (res['items'] as List? ?? [])
      .cast<Map<String, dynamic>>()
      .map(LeaderboardEntry.fromJson)
      .toList();
});

/// Tells the server about something only the app can see, such as an opened
/// mentor page. It counts towards badges and must never disturb the student.
Future<void> trackActivity(ApiClient api, String event, {String? item}) async {
  try {
    await api.postJson('/achievements/track/$event', body: {if (item != null) 'item': item});
  } on ApiException {
    // Not worth an error message.
  }
}

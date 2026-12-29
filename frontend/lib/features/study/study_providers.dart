import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import 'study_models.dart';

final studyOverviewProvider = FutureProvider.autoDispose<StudyOverview>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.getJson('/study/overview');
  return StudyOverview.fromJson(res);
});

class StudyActions {
  StudyActions(this.ref);
  final Ref ref;

  Future<void> logSession(int minutes, {String kind = 'pomodoro'}) async {
    final api = ref.read(apiClientProvider);
    await api.postJson('/study/session',
        body: {'minutes': minutes, 'kind': kind});
    ref.invalidate(studyOverviewProvider);
  }

  Future<void> setGoal(int minutes) async {
    final api = ref.read(apiClientProvider);
    await api.postJson('/study/goal', body: {'minutes': minutes});
    ref.invalidate(studyOverviewProvider);
  }
}

final studyActionsProvider =
    Provider<StudyActions>((ref) => StudyActions(ref));

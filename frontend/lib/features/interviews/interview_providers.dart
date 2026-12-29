import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import 'interview_models.dart';

class InterviewsRepository {
  InterviewsRepository(this._api);
  final ApiClient _api;

  Future<List<String>> categories() async {
    final res = await _api.getJson('/interviews/categories');
    return (res['items'] as List? ?? []).map((e) => e.toString()).toList();
  }

  Future<List<InterviewSummaryRow>> listMine() async {
    final res = await _api.getJson('/interviews');
    return (res['items'] as List? ?? [])
        .whereType<Map>()
        .map((e) => InterviewSummaryRow.fromJson(e.cast<String, dynamic>()))
        .toList();
  }

  Future<InterviewSession> start({int questionCount = 5, String? category}) async {
    final res = await _api.postJson('/interviews', body: {
      'question_count': questionCount,
      if (category != null) 'category': category,
    });
    return InterviewSession.fromJson(res);
  }

  Future<InterviewSession> get(String id) async {
    final res = await _api.getJson('/interviews/$id');
    return InterviewSession.fromJson(res);
  }

  Future<Map<String, dynamic>> submitAnswer({
    required String sessionId,
    required String questionId,
    required String transcript,
    required double durationSeconds,
  }) async {
    return _api.postJson('/interviews/$sessionId/answer', body: {
      'question_id': questionId,
      'transcript': transcript,
      'duration_seconds': durationSeconds,
    });
  }

  Future<InterviewSession> complete(String id) async {
    final res = await _api.postJson('/interviews/$id/complete');
    return InterviewSession.fromJson(res);
  }
}

final interviewsRepositoryProvider = Provider<InterviewsRepository>(
  (ref) => InterviewsRepository(ref.watch(apiClientProvider)),
);

final interviewCategoriesProvider = FutureProvider.autoDispose<List<String>>(
  (ref) => ref.watch(interviewsRepositoryProvider).categories(),
);

final myInterviewsProvider = FutureProvider.autoDispose<List<InterviewSummaryRow>>(
  (ref) => ref.watch(interviewsRepositoryProvider).listMine(),
);

final interviewSessionProvider =
    FutureProvider.autoDispose.family<InterviewSession, String>(
  (ref, id) => ref.watch(interviewsRepositoryProvider).get(id),
);

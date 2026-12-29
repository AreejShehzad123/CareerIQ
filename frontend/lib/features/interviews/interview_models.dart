/// Interview session models.
library;

class InterviewQuestion {
  const InterviewQuestion({required this.id, required this.text, required this.category});
  final String id;
  final String text;
  final String category;

  factory InterviewQuestion.fromJson(Map<String, dynamic> json) => InterviewQuestion(
        id: (json['id'] ?? '').toString(),
        text: (json['text'] ?? '').toString(),
        category: (json['category'] ?? '').toString(),
      );
}

class AnswerScores {
  const AnswerScores({
    required this.overall,
    required this.delivery,
    required this.content,
    required this.metrics,
  });

  final double overall;
  final double delivery;
  final double content;
  final Map<String, dynamic> metrics;

  factory AnswerScores.fromJson(Map<String, dynamic> json) => AnswerScores(
        overall: (json['overall'] as num?)?.toDouble() ?? 0,
        delivery: (json['delivery'] as num?)?.toDouble() ?? 0,
        content: (json['content'] as num?)?.toDouble() ?? 0,
        metrics: (json['metrics'] as Map?)?.cast<String, dynamic>() ?? {},
      );
}

class InterviewAnswer {
  const InterviewAnswer({
    required this.questionId,
    required this.questionText,
    required this.category,
    required this.transcript,
    required this.durationSeconds,
    required this.scores,
  });

  final String questionId;
  final String questionText;
  final String category;
  final String transcript;
  final double durationSeconds;
  final AnswerScores scores;

  factory InterviewAnswer.fromJson(Map<String, dynamic> json) => InterviewAnswer(
        questionId: (json['question_id'] ?? '').toString(),
        questionText: (json['question_text'] ?? '').toString(),
        category: (json['category'] ?? '').toString(),
        transcript: (json['transcript'] ?? '').toString(),
        durationSeconds: (json['duration_seconds'] as num?)?.toDouble() ?? 0,
        scores: AnswerScores.fromJson(
            (json['scores'] as Map?)?.cast<String, dynamic>() ?? {}),
      );
}

class InterviewSummary {
  const InterviewSummary({
    required this.overall,
    required this.delivery,
    required this.content,
    required this.answeredCount,
    required this.topFillers,
  });

  final double overall;
  final double delivery;
  final double content;
  final int answeredCount;
  final List<Map<String, dynamic>> topFillers;

  factory InterviewSummary.fromJson(Map<String, dynamic> json) => InterviewSummary(
        overall: (json['overall'] as num?)?.toDouble() ?? 0,
        delivery: (json['delivery'] as num?)?.toDouble() ?? 0,
        content: (json['content'] as num?)?.toDouble() ?? 0,
        answeredCount: (json['answered_count'] as num?)?.toInt() ?? 0,
        topFillers: (json['top_fillers'] as List? ?? [])
            .whereType<Map>()
            .map((e) => e.cast<String, dynamic>())
            .toList(),
      );
}

class InterviewSession {
  const InterviewSession({
    required this.id,
    required this.status,
    required this.questions,
    required this.answers,
    this.category,
    this.summary,
    this.createdAt,
    this.completedAt,
  });

  final String id;
  final String status;
  final String? category;
  final List<InterviewQuestion> questions;
  final List<InterviewAnswer> answers;
  final InterviewSummary? summary;
  final DateTime? createdAt;
  final DateTime? completedAt;

  bool get isCompleted => status == 'completed';

  factory InterviewSession.fromJson(Map<String, dynamic> json) {
    DateTime? parse(dynamic v) {
      if (v == null) return null;
      try {
        return DateTime.parse(v.toString());
      } catch (_) {
        return null;
      }
    }

    return InterviewSession(
      id: (json['id'] ?? '').toString(),
      status: (json['status'] ?? 'in_progress').toString(),
      category: json['category']?.toString(),
      questions: (json['questions'] as List? ?? [])
          .whereType<Map>()
          .map((e) => InterviewQuestion.fromJson(e.cast<String, dynamic>()))
          .toList(),
      answers: (json['answers'] as List? ?? [])
          .whereType<Map>()
          .map((e) => InterviewAnswer.fromJson(e.cast<String, dynamic>()))
          .toList(),
      summary: json['summary'] is Map
          ? InterviewSummary.fromJson((json['summary'] as Map).cast<String, dynamic>())
          : null,
      createdAt: parse(json['created_at']),
      completedAt: parse(json['completed_at']),
    );
  }
}

class InterviewSummaryRow {
  const InterviewSummaryRow({
    required this.id,
    required this.status,
    required this.questionCount,
    this.category,
    this.overall,
    this.createdAt,
    this.completedAt,
  });

  final String id;
  final String status;
  final String? category;
  final int questionCount;
  final double? overall;
  final DateTime? createdAt;
  final DateTime? completedAt;

  factory InterviewSummaryRow.fromJson(Map<String, dynamic> json) {
    DateTime? parse(dynamic v) {
      if (v == null) return null;
      try {
        return DateTime.parse(v.toString());
      } catch (_) {
        return null;
      }
    }

    return InterviewSummaryRow(
      id: (json['id'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      category: json['category']?.toString(),
      questionCount: (json['question_count'] as num?)?.toInt() ?? 0,
      overall: (json['overall'] as num?)?.toDouble(),
      createdAt: parse(json['created_at']),
      completedAt: parse(json['completed_at']),
    );
  }
}

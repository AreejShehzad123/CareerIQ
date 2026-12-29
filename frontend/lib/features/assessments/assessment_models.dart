/// Models shared by the three assessment flows.
library;

/// A personality question from the backend. Shape:
/// `{id, text, dimension, pole}`.
class PersonalityQuestion {
  const PersonalityQuestion({
    required this.id,
    required this.text,
    required this.dimension,
    required this.pole,
  });

  final String id;
  final String text;
  final String dimension; // EI | SN | TF | JP
  final String pole; // E|I|S|N|T|F|J|P

  factory PersonalityQuestion.fromJson(Map<String, dynamic> json) => PersonalityQuestion(
        id: (json['id'] ?? '').toString(),
        text: (json['text'] ?? '').toString(),
        dimension: (json['dimension'] ?? '').toString(),
        pole: (json['pole'] ?? '').toString(),
      );
}

/// A single skill the user can rate.
class SkillItem {
  const SkillItem({
    required this.id,
    required this.name,
    required this.type,
    required this.category,
  });

  final String id;
  final String name;
  final String type; // technical | soft
  final String category;

  factory SkillItem.fromJson(Map<String, dynamic> json) => SkillItem(
        id: (json['id'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        type: (json['type'] ?? '').toString(),
        category: (json['category'] ?? '').toString(),
      );
}

/// A RIASEC interest question.
class InterestQuestion {
  const InterestQuestion({required this.id, required this.text, required this.code});

  final String id;
  final String text;
  final String code; // R|I|A|S|E|C

  factory InterestQuestion.fromJson(Map<String, dynamic> json) => InterestQuestion(
        id: (json['id'] ?? '').toString(),
        text: (json['text'] ?? '').toString(),
        code: (json['code'] ?? '').toString(),
      );
}

/// A saved or completed assessment document returned by the server.
/// `status`: `not_started | in_progress | completed`.
class AssessmentDoc {
  const AssessmentDoc({
    required this.status,
    this.type = '',
    this.answersDraft = const [],
    this.result,
    this.completedAt,
  });

  final String status;
  final String type;
  final List<Map<String, dynamic>> answersDraft;
  final Map<String, dynamic>? result;
  final DateTime? completedAt;

  bool get isCompleted => status == 'completed';
  bool get isInProgress => status == 'in_progress';

  factory AssessmentDoc.fromJson(Map<String, dynamic> json) {
    DateTime? parse(dynamic v) {
      if (v == null) return null;
      try {
        return DateTime.parse(v.toString());
      } catch (_) {
        return null;
      }
    }

    final drafts = (json['answers_draft'] as List? ?? [])
        .whereType<Map>()
        .map((m) => m.cast<String, dynamic>())
        .toList();
    final result = (json['result'] as Map?)?.cast<String, dynamic>();
    return AssessmentDoc(
      status: (json['status'] ?? 'not_started').toString(),
      type: (json['type'] ?? '').toString(),
      answersDraft: drafts,
      result: result,
      completedAt: parse(json['completed_at']),
    );
  }
}

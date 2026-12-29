import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import 'assessment_models.dart';

class AssessmentRepository {
  AssessmentRepository(this._api);
  final ApiClient _api;

  // Personality
  Future<List<PersonalityQuestion>> personalityQuestions() async {
    final res = await _api.getJson('/assessments/personality/questions');
    return (res['items'] as List? ?? [])
        .whereType<Map>()
        .map((e) => PersonalityQuestion.fromJson(e.cast<String, dynamic>()))
        .toList();
  }

  Future<AssessmentDoc> personalityStatus() async {
    final res = await _api.getJson('/assessments/personality');
    return AssessmentDoc.fromJson(res);
  }

  Future<AssessmentDoc> savePersonalityProgress(List<Map<String, dynamic>> answers) async {
    final res = await _api.postJson(
      '/assessments/personality/progress',
      body: {'answers': answers},
    );
    return AssessmentDoc.fromJson(res);
  }

  Future<AssessmentDoc> submitPersonality(List<Map<String, dynamic>> answers) async {
    final res = await _api.postJson(
      '/assessments/personality/submit',
      body: {'answers': answers},
    );
    return AssessmentDoc.fromJson(res);
  }

  // Skills
  Future<List<SkillItem>> skillsItems() async {
    final res = await _api.getJson('/assessments/skills/items');
    return (res['items'] as List? ?? [])
        .whereType<Map>()
        .map((e) => SkillItem.fromJson(e.cast<String, dynamic>()))
        .toList();
  }

  Future<AssessmentDoc> skillsStatus() async {
    final res = await _api.getJson('/assessments/skills');
    return AssessmentDoc.fromJson(res);
  }

  Future<AssessmentDoc> saveSkillsProgress(List<Map<String, dynamic>> ratings) async {
    final res = await _api.postJson(
      '/assessments/skills/progress',
      body: {'answers': ratings},
    );
    return AssessmentDoc.fromJson(res);
  }

  Future<AssessmentDoc> submitSkills(List<Map<String, dynamic>> ratings) async {
    final res = await _api.postJson(
      '/assessments/skills/submit',
      body: {'ratings': ratings},
    );
    return AssessmentDoc.fromJson(res);
  }

  // Interests
  Future<List<InterestQuestion>> interestQuestions() async {
    final res = await _api.getJson('/assessments/interests/questions');
    return (res['items'] as List? ?? [])
        .whereType<Map>()
        .map((e) => InterestQuestion.fromJson(e.cast<String, dynamic>()))
        .toList();
  }

  Future<AssessmentDoc> interestsStatus() async {
    final res = await _api.getJson('/assessments/interests');
    return AssessmentDoc.fromJson(res);
  }

  Future<AssessmentDoc> saveInterestsProgress(List<Map<String, dynamic>> answers) async {
    final res = await _api.postJson(
      '/assessments/interests/progress',
      body: {'answers': answers},
    );
    return AssessmentDoc.fromJson(res);
  }

  Future<AssessmentDoc> submitInterests(List<Map<String, dynamic>> answers) async {
    final res = await _api.postJson(
      '/assessments/interests/submit',
      body: {'answers': answers},
    );
    return AssessmentDoc.fromJson(res);
  }
}

final assessmentRepositoryProvider = Provider<AssessmentRepository>(
  (ref) => AssessmentRepository(ref.watch(apiClientProvider)),
);

// Bundles used by the screens. Each one fetches the question bank AND the
// current saved state so the UI can resume where the user left off.

class PersonalityBundle {
  const PersonalityBundle({required this.questions, required this.doc});
  final List<PersonalityQuestion> questions;
  final AssessmentDoc doc;
}

class SkillsBundle {
  const SkillsBundle({required this.items, required this.doc});
  final List<SkillItem> items;
  final AssessmentDoc doc;
}

class InterestsBundle {
  const InterestsBundle({required this.questions, required this.doc});
  final List<InterestQuestion> questions;
  final AssessmentDoc doc;
}

final personalityBundleProvider = FutureProvider.autoDispose<PersonalityBundle>((ref) async {
  final repo = ref.watch(assessmentRepositoryProvider);
  final results = await Future.wait([repo.personalityQuestions(), repo.personalityStatus()]);
  return PersonalityBundle(
    questions: results[0] as List<PersonalityQuestion>,
    doc: results[1] as AssessmentDoc,
  );
});

final skillsBundleProvider = FutureProvider.autoDispose<SkillsBundle>((ref) async {
  final repo = ref.watch(assessmentRepositoryProvider);
  final results = await Future.wait([repo.skillsItems(), repo.skillsStatus()]);
  return SkillsBundle(
    items: results[0] as List<SkillItem>,
    doc: results[1] as AssessmentDoc,
  );
});

final interestsBundleProvider = FutureProvider.autoDispose<InterestsBundle>((ref) async {
  final repo = ref.watch(assessmentRepositoryProvider);
  final results = await Future.wait([repo.interestQuestions(), repo.interestsStatus()]);
  return InterestsBundle(
    questions: results[0] as List<InterestQuestion>,
    doc: results[1] as AssessmentDoc,
  );
});

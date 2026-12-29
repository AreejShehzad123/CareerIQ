/// Admin-facing models.
library;

class PlatformStats {
  const PlatformStats({
    required this.usersTotal,
    required this.usersActive,
    required this.admins,
    required this.newUsers7d,
    required this.careers,
    required this.skills,
    required this.assessmentsCompleted,
    required this.recommendationsGenerated,
    required this.interviewsCompleted,
    required this.roadmapsSaved,
    required this.reportsGenerated,
    required this.numerologyProfiles,
  });

  final int usersTotal;
  final int usersActive;
  final int admins;
  final int newUsers7d;
  final int careers;
  final int skills;
  final int assessmentsCompleted;
  final int recommendationsGenerated;
  final int interviewsCompleted;
  final int roadmapsSaved;
  final int reportsGenerated;
  final int numerologyProfiles;

  factory PlatformStats.fromJson(Map<String, dynamic> json) {
    final users = (json['users'] as Map?)?.cast<String, dynamic>() ?? {};
    final content = (json['content'] as Map?)?.cast<String, dynamic>() ?? {};
    final activity = (json['activity'] as Map?)?.cast<String, dynamic>() ?? {};
    int i(dynamic v) => (v as num?)?.toInt() ?? 0;
    return PlatformStats(
      usersTotal: i(users['total']),
      usersActive: i(users['active']),
      admins: i(users['admins']),
      newUsers7d: i(users['new_7d']),
      careers: i(content['careers']),
      skills: i(content['skills']),
      assessmentsCompleted: i(activity['assessments_completed']),
      recommendationsGenerated: i(activity['recommendations_generated']),
      interviewsCompleted: i(activity['interviews_completed']),
      roadmapsSaved: i(activity['roadmaps_saved']),
      reportsGenerated: i(activity['reports_generated']),
      numerologyProfiles: i(activity['numerology_profiles']),
    );
  }
}

class AdminUser {
  const AdminUser({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
    required this.isActive,
    this.educationLevel = 'other',
    this.fieldOfStudy = '',
    this.createdAt,
  });

  final String id;
  final String email;
  final String fullName;
  final String role;
  final bool isActive;
  final String educationLevel;
  final String fieldOfStudy;
  final DateTime? createdAt;

  factory AdminUser.fromJson(Map<String, dynamic> json) {
    DateTime? parse(dynamic v) {
      if (v == null) return null;
      try {
        return DateTime.parse(v.toString());
      } catch (_) {
        return null;
      }
    }

    return AdminUser(
      id: (json['id'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      fullName: (json['full_name'] ?? '').toString(),
      role: (json['role'] ?? 'student').toString(),
      isActive: json['is_active'] != false,
      educationLevel: (json['education_level'] ?? 'other').toString(),
      fieldOfStudy: (json['field_of_study'] ?? '').toString(),
      createdAt: parse(json['created_at']),
    );
  }
}

class AdminUserDetail {
  const AdminUserDetail({required this.user, required this.stats});
  final AdminUser user;
  final Map<String, dynamic> stats;

  factory AdminUserDetail.fromJson(Map<String, dynamic> json) {
    return AdminUserDetail(
      user: AdminUser.fromJson(json),
      stats: (json['stats'] as Map?)?.cast<String, dynamic>() ?? {},
    );
  }
}

class AdminCareer {
  const AdminCareer({
    required this.slug,
    required this.title,
    required this.field,
    required this.description,
    this.growthOutlook,
    this.riasec = '',
    this.mbtiFit = const [],
    this.requiredSkills = const {},
    this.sectors = const [],
  });

  final String slug;
  final String title;
  final String field;
  final String description;
  final String? growthOutlook;
  final String riasec;
  final List<String> mbtiFit;
  final Map<String, int> requiredSkills;
  final List<String> sectors;

  factory AdminCareer.fromJson(Map<String, dynamic> json) {
    final skills = <String, int>{};
    (json['required_skills'] as Map? ?? {}).forEach((k, v) {
      if (v is num) skills[k.toString()] = v.toInt();
    });
    return AdminCareer(
      slug: (json['slug'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      field: (json['field'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      growthOutlook: json['growth_outlook']?.toString(),
      riasec: (json['riasec'] ?? '').toString(),
      mbtiFit: (json['mbti_fit'] as List? ?? []).map((e) => e.toString()).toList(),
      requiredSkills: skills,
      sectors: (json['sectors'] as List? ?? []).map((e) => e.toString()).toList(),
    );
  }
}

/// What the career form needs: the career to edit (null for a new one) and the choices.
class CareerFormData {
  const CareerFormData({this.career, required this.fields, required this.skillNames});
  final AdminCareer? career;
  final List<String> fields;

  /// Skill id to name, in the order of the catalog.
  final Map<String, String> skillNames;
}

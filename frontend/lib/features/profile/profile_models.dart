/// Profile and dashboard models mirroring /api/profile and /api/profile/dashboard.
library;

String? _str(dynamic v) {
  if (v == null) return null;
  final s = v.toString();
  return s.isEmpty ? null : s;
}

class UserProfile {
  const UserProfile({
    required this.id,
    required this.email,
    required this.role,
    this.fullName = '',
    this.educationLevel = 'other',
    this.fieldOfStudy = '',
    this.phone,
    this.dateOfBirth,
    this.gender,
    this.city,
    this.country,
    this.bio,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String email;
  final String role;
  final String fullName;
  final String educationLevel;
  final String fieldOfStudy;
  final String? phone;
  final DateTime? dateOfBirth;
  final String? gender;
  final String? city;
  final String? country;
  final String? bio;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    DateTime? parse(dynamic v) {
      if (v == null) return null;
      try {
        return DateTime.parse(v.toString());
      } catch (_) {
        return null;
      }
    }

    return UserProfile(
      id: (json['id'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      role: (json['role'] ?? 'student').toString(),
      fullName: (json['full_name'] ?? '').toString(),
      educationLevel: (json['education_level'] ?? 'other').toString(),
      fieldOfStudy: (json['field_of_study'] ?? '').toString(),
      phone: _str(json['phone']),
      dateOfBirth: parse(json['date_of_birth']),
      gender: _str(json['gender']),
      city: _str(json['city']),
      country: _str(json['country']),
      bio: _str(json['bio']),
      createdAt: parse(json['created_at']),
      updatedAt: parse(json['updated_at']),
    );
  }
}

/// Status for one of the three self-assessments shown on the dashboard.
class AssessmentStatus {
  const AssessmentStatus({required this.type, required this.status, this.completedAt});
  final String type; // personality | skills | interests
  final String status; // not_started | in_progress | completed
  final DateTime? completedAt;

  bool get isCompleted => status == 'completed';
  bool get isInProgress => status == 'in_progress';

  factory AssessmentStatus.fromJson(Map<String, dynamic> json) {
    DateTime? parse(dynamic v) {
      if (v == null) return null;
      try {
        return DateTime.parse(v.toString());
      } catch (_) {
        return null;
      }
    }

    return AssessmentStatus(
      type: (json['type'] ?? '').toString(),
      status: (json['status'] ?? 'not_started').toString(),
      completedAt: parse(json['completed_at']),
    );
  }
}

class NextAction {
  const NextAction({required this.title, required this.description, required this.action});
  final String title;
  final String description;
  final String action;

  factory NextAction.fromJson(Map<String, dynamic> json) => NextAction(
        title: (json['title'] ?? '').toString(),
        description: (json['description'] ?? '').toString(),
        action: (json['action'] ?? '').toString(),
      );
}

class DashboardData {
  const DashboardData({
    required this.fullName,
    required this.email,
    required this.profileCompleteness,
    required this.assessments,
    required this.assessmentsCompleted,
    required this.assessmentsTotal,
    required this.hasRecommendations,
    required this.recommendationCount,
    required this.interviewCount,
    required this.nextAction,
  });

  final String fullName;
  final String email;
  final int profileCompleteness;
  final List<AssessmentStatus> assessments;
  final int assessmentsCompleted;
  final int assessmentsTotal;
  final bool hasRecommendations;
  final int recommendationCount;
  final int interviewCount;
  final NextAction nextAction;

  factory DashboardData.fromJson(Map<String, dynamic> json) {
    final userMap = (json['user'] as Map?)?.cast<String, dynamic>() ?? {};
    final rawAssessments = (json['assessments'] as List? ?? []);
    return DashboardData(
      fullName: (userMap['full_name'] ?? '').toString(),
      email: (userMap['email'] ?? '').toString(),
      profileCompleteness: (json['profile_completeness'] as num?)?.toInt() ?? 0,
      assessments: rawAssessments
          .whereType<Map>()
          .map((e) => AssessmentStatus.fromJson(e.cast<String, dynamic>()))
          .toList(),
      assessmentsCompleted: (json['assessments_completed'] as num?)?.toInt() ?? 0,
      assessmentsTotal: (json['assessments_total'] as num?)?.toInt() ?? 3,
      hasRecommendations: json['has_recommendations'] == true,
      recommendationCount: (json['recommendation_count'] as num?)?.toInt() ?? 0,
      interviewCount: (json['interview_count'] as num?)?.toInt() ?? 0,
      nextAction: NextAction.fromJson(
        ((json['next_action'] as Map?)?.cast<String, dynamic>()) ?? {},
      ),
    );
  }
}

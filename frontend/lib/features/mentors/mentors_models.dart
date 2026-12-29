import '../../shared/models/match_reason.dart';

class Mentor {
  Mentor({
    required this.slug,
    required this.name,
    required this.role,
    required this.company,
    required this.city,
    required this.isVerified,
    required this.expertise,
    required this.yearsExperience,
    required this.linkedinUrl,
    required this.bio,
    required this.languages,
    required this.mentorshipFocus,
    required this.sessionRatePkr,
    required this.available,
    required this.imageInitial,
    required this.rating,
    required this.sessionsCount,
  });

  final String slug;
  final String name;
  final String role;
  final String company;
  final String city;

  /// A real public figure. The others are sample profiles.
  final bool isVerified;
  final List<String> expertise;
  final int yearsExperience;

  /// The person's own profile, or a search for similar people for a sample.
  final String linkedinUrl;
  final String bio;
  final List<String> languages;
  final String mentorshipFocus;
  final int? sessionRatePkr;
  final bool available;
  final String imageInitial;

  /// Null for verified public profiles, who have no sessions on CareerIQ.
  final double? rating;
  final int sessionsCount;

  bool get isFree => sessionRatePkr == 0;

  factory Mentor.fromJson(Map<String, dynamic> j) => Mentor(
        slug: j['slug'] as String,
        name: j['name'] as String? ?? '',
        role: j['role'] as String? ?? '',
        company: j['company'] as String? ?? '',
        city: j['city'] as String? ?? '',
        isVerified: (j['is_verified'] as bool?) ?? false,
        expertise: (j['expertise'] as List?)?.cast<String>() ?? const [],
        yearsExperience: (j['years_experience'] as num?)?.toInt() ?? 0,
        linkedinUrl: j['linkedin_url'] as String? ?? '',
        bio: j['bio'] as String? ?? '',
        languages: (j['languages'] as List?)?.cast<String>() ?? const [],
        mentorshipFocus: j['mentorship_focus'] as String? ?? '',
        sessionRatePkr: (j['session_rate_pkr'] as num?)?.toInt(),
        available: (j['available'] as bool?) ?? false,
        imageInitial: j['image_initial'] as String? ?? '?',
        rating: (j['rating'] as num?)?.toDouble(),
        sessionsCount: (j['sessions_count'] as num?)?.toInt() ?? 0,
      );
}

class MentorMatch {
  MentorMatch({required this.mentor, required this.percent, required this.reasons});
  final Mentor mentor;
  final int percent;
  final List<MatchReason> reasons;

  factory MentorMatch.fromJson(Map<String, dynamic> j) => MentorMatch(
        mentor: Mentor.fromJson(j),
        percent: (j['match_percentage'] as num?)?.toInt() ?? 0,
        reasons: (j['match_reasons'] as List? ?? [])
            .cast<Map<String, dynamic>>()
            .map(MatchReason.fromJson)
            .toList(),
      );
}

class RecommendedMentors {
  RecommendedMentors({
    required this.needsInfo,
    required this.items,
    required this.basedOn,
    required this.fieldOfStudy,
  });

  /// True when the student has no assessment and no known field of study.
  final bool needsInfo;
  final List<MentorMatch> items;
  final List<String> basedOn;
  final String fieldOfStudy;

  factory RecommendedMentors.fromJson(Map<String, dynamic> j) => RecommendedMentors(
        needsInfo: j['status'] == 'needs_info',
        items: (j['items'] as List? ?? [])
            .cast<Map<String, dynamic>>()
            .map(MentorMatch.fromJson)
            .toList(),
        basedOn: (j['based_on'] as List?)?.cast<String>() ?? const [],
        fieldOfStudy: j['field_of_study'] as String? ?? '',
      );
}

class MentorStats {
  MentorStats({
    required this.totalMentors,
    required this.verifiedMentors,
    required this.availableNow,
    required this.freeMentors,
    required this.sessionsDelivered,
  });
  final int totalMentors;
  final int verifiedMentors;
  final int availableNow;
  final int freeMentors;
  final int sessionsDelivered;

  factory MentorStats.fromJson(Map<String, dynamic> j) => MentorStats(
        totalMentors: (j['total_mentors'] as num?)?.toInt() ?? 0,
        verifiedMentors: (j['verified_mentors'] as num?)?.toInt() ?? 0,
        availableNow: (j['available_now'] as num?)?.toInt() ?? 0,
        freeMentors: (j['free_mentors'] as num?)?.toInt() ?? 0,
        sessionsDelivered: (j['sessions_delivered'] as num?)?.toInt() ?? 0,
      );
}

class MentorFilter {
  const MentorFilter({this.query = '', this.category = ''});
  final String query;
  final String category;
  MentorFilter copyWith({String? query, String? category}) => MentorFilter(
        query: query ?? this.query,
        category: category ?? this.category,
      );
  Map<String, dynamic> toQueryParams() => {
        if (query.isNotEmpty) 'q': query,
        if (category.isNotEmpty) 'category': category,
      };
}

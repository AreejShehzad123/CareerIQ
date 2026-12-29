import '../../shared/models/match_reason.dart';

class Certification {
  Certification({
    required this.slug,
    required this.name,
    required this.provider,
    required this.fields,
    required this.level,
    required this.durationMonths,
    required this.costUsd,
    required this.hours,
    required this.hasExam,
    required this.industryRecognition,
    required this.skills,
    required this.providerUrl,
    required this.logoColor,
    this.retired = false,
    this.status,
    this.progressPercent,
    this.liveSource = '',
    this.kind = '',
  });

  final String slug;
  final String name;
  final String provider;
  final List<String> fields;
  final String level;
  final int durationMonths;
  final int costUsd;
  final int hours;
  final bool hasExam;
  final int industryRecognition;
  final List<String> skills;
  final String providerUrl; // official page of the provider
  final String logoColor;
  final bool retired; // no longer open to new candidates

  // User-specific (when in /mine endpoint)
  final String? status;
  final int? progressPercent;

  // Read from another website, which does not tell price, length or recognition.
  final String liveSource; // that website, else empty
  final String kind; // Certification / Professional Certificate / Specialization

  bool get isLive => liveSource.isNotEmpty;
  bool get isFree => costUsd == 0;

  factory Certification.fromJson(Map<String, dynamic> j) => Certification(
        slug: j['slug'] as String? ?? '',
        name: j['name'] as String? ?? '',
        provider: j['provider'] as String? ?? '',
        fields: (j['fields'] as List?)?.cast<String>() ?? const [],
        level: j['level'] as String? ?? 'beginner',
        durationMonths: (j['duration_months'] as num?)?.toInt() ?? 0,
        costUsd: (j['cost_usd'] as num?)?.toInt() ?? 0,
        hours: (j['hours'] as num?)?.toInt() ?? 0,
        hasExam: (j['has_exam'] as bool?) ?? false,
        industryRecognition:
            (j['industry_recognition'] as num?)?.toInt() ?? 5,
        skills: (j['skills'] as List?)?.cast<String>() ?? const [],
        providerUrl: j['provider_url'] as String? ?? '',
        logoColor: j['logo_color'] as String? ?? '#8B5CF6',
        retired: (j['retired'] as bool?) ?? false,
        status: j['status'] as String?,
        progressPercent: (j['progress_percent'] as num?)?.toInt(),
        liveSource: j['is_live'] == true ? j['source'] as String? ?? '' : '',
        kind: j['kind'] as String? ?? '',
      );
}

class MyCertsData {
  MyCertsData({
    required this.items,
    required this.total,
    required this.planned,
    required this.inProgress,
    required this.completed,
    required this.totalHours,
  });

  final List<Certification> items;
  final int total;
  final int planned;
  final int inProgress;
  final int completed;
  final int totalHours;

  factory MyCertsData.fromJson(Map<String, dynamic> j) {
    final stats = (j['stats'] as Map<String, dynamic>?) ?? {};
    return MyCertsData(
      items: (j['items'] as List? ?? [])
          .cast<Map<String, dynamic>>()
          .map(Certification.fromJson)
          .toList(),
      total: (stats['total'] as num?)?.toInt() ?? 0,
      planned: (stats['planned'] as num?)?.toInt() ?? 0,
      inProgress: (stats['in_progress'] as num?)?.toInt() ?? 0,
      completed: (stats['completed'] as num?)?.toInt() ?? 0,
      totalHours: (stats['total_hours'] as num?)?.toInt() ?? 0,
    );
  }
}

class CertificationMatch {
  CertificationMatch({
    required this.certification,
    required this.percent,
    required this.reasons,
  });
  final Certification certification;
  final int percent;
  final List<MatchReason> reasons;

  factory CertificationMatch.fromJson(Map<String, dynamic> j) =>
      CertificationMatch(
        certification: Certification.fromJson(j),
        percent: (j['match_percent'] as num?)?.round() ?? 0,
        reasons: (j['reasons'] as List? ?? [])
            .cast<Map<String, dynamic>>()
            .map(MatchReason.fromJson)
            .toList(),
      );
}

class RecommendedCertifications {
  RecommendedCertifications({
    required this.items,
    required this.basedOn,
    required this.skillLevelUsed,
    required this.hasCareerMatch,
  });
  final List<CertificationMatch> items;
  final List<String> basedOn;

  /// False until the skills assessment is done.
  final bool skillLevelUsed;

  /// False when the catalog has nothing for the student's careers.
  final bool hasCareerMatch;

  factory RecommendedCertifications.fromJson(Map<String, dynamic> j) =>
      RecommendedCertifications(
        items: (j['items'] as List? ?? [])
            .cast<Map<String, dynamic>>()
            .map(CertificationMatch.fromJson)
            .toList(),
        basedOn: (j['based_on'] as List? ?? []).cast<String>(),
        skillLevelUsed: (j['skill_level_used'] as bool?) ?? false,
        hasCareerMatch: (j['has_career_match'] as bool?) ?? false,
      );
}

class CertFilter {
  const CertFilter({
    this.query = '',
    this.level = '',
    this.freeOnly = false,
  });
  final String query;
  final String level;
  final bool freeOnly;
  CertFilter copyWith({String? query, String? level, bool? freeOnly}) =>
      CertFilter(
        query: query ?? this.query,
        level: level ?? this.level,
        freeOnly: freeOnly ?? this.freeOnly,
      );
  Map<String, dynamic> toQueryParams() => {
        if (query.isNotEmpty) 'q': query,
        if (level.isNotEmpty) 'level': level,
        if (freeOnly) 'free': 'true',
      };
}

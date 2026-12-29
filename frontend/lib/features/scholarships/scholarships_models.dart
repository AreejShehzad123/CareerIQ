/// Scholarship data classes (Phase 11).
class Scholarship {
  Scholarship({
    required this.slug,
    required this.name,
    required this.provider,
    required this.level,
    required this.country,
    required this.regions,
    required this.fundingType,
    required this.amountUsd,
    required this.deadline,
    required this.fields,
    required this.eligibility,
    required this.benefits,
    required this.applicationUrl,
    required this.tags,
    this.deadlineText = '',
    this.source = '',
    this.isLive = false,
  });

  final String slug;
  final String name;
  final String provider;
  final String level;
  final String country;
  final List<String> regions;
  final String fundingType; // full / partial
  final int amountUsd;
  final String deadline;
  final List<String> fields;
  final String eligibility;
  final List<String> benefits;
  final String applicationUrl;
  final List<String> tags;
  final String deadlineText; // as the live source words it, e.g. "Varies by faculty"
  final String source;
  final bool isLive;

  bool get isFullyFunded => fundingType == 'full';
  bool get isLocal => country == 'Pakistan';

  String get levelLabel => switch (level) {
        'undergraduate' => 'Undergraduate',
        'masters' => 'Masters',
        'masters_phd' => 'Masters / PhD',
        'phd' => 'PhD',
        'undergraduate_masters' => 'Undergrad / Masters',
        'undergraduate_masters_phd' => 'UG / Masters / PhD',
        'certification' => 'Certification',
        _ => level,
      };

  factory Scholarship.fromJson(Map<String, dynamic> j) => Scholarship(
        slug: j['slug'] as String,
        name: j['name'] as String,
        provider: j['provider'] as String,
        level: j['level'] as String? ?? '',
        country: j['country'] as String? ?? '',
        regions: (j['regions'] as List?)?.cast<String>() ?? const [],
        fundingType: j['funding_type'] as String? ?? 'partial',
        amountUsd: (j['amount_usd'] as num?)?.toInt() ?? 0,
        deadline: j['deadline'] as String? ?? '',
        fields: (j['fields'] as List?)?.cast<String>() ?? const [],
        eligibility: j['eligibility'] as String? ?? '',
        benefits: (j['benefits'] as List?)?.cast<String>() ?? const [],
        applicationUrl: j['application_url'] as String? ?? '',
        tags: (j['tags'] as List?)?.cast<String>() ?? const [],
        deadlineText: j['deadline_text'] as String? ?? '',
        source: j['source'] as String? ?? '',
        isLive: j['is_live'] as bool? ?? false,
      );
}

class ScholarshipStats {
  ScholarshipStats({
    required this.total,
    required this.fullyFunded,
    required this.local,
    required this.international,
    required this.live,
  });
  final int total;
  final int fullyFunded;
  final int local;
  final int international;
  final int live;

  factory ScholarshipStats.fromJson(Map<String, dynamic> j) => ScholarshipStats(
        total: (j['total'] as num?)?.toInt() ?? 0,
        fullyFunded: (j['fully_funded'] as num?)?.toInt() ?? 0,
        local: (j['local'] as num?)?.toInt() ?? 0,
        international: (j['international'] as num?)?.toInt() ?? 0,
        live: (j['live_count'] as num?)?.toInt() ?? 0,
      );
}

class ScholarshipFilter {
  const ScholarshipFilter({
    this.query = '',
    this.level = '',
    this.country = '',
    this.fundingType = '',
  });
  final String query;
  final String level;
  final String country;
  final String fundingType;

  ScholarshipFilter copyWith({
    String? query,
    String? level,
    String? country,
    String? fundingType,
  }) =>
      ScholarshipFilter(
        query: query ?? this.query,
        level: level ?? this.level,
        country: country ?? this.country,
        fundingType: fundingType ?? this.fundingType,
      );

  Map<String, dynamic> toQueryParams() => {
        if (query.isNotEmpty) 'q': query,
        if (level.isNotEmpty) 'level': level,
        if (country.isNotEmpty) 'country': country,
        if (fundingType.isNotEmpty) 'funding_type': fundingType,
      };
}

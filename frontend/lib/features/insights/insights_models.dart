class MarketInsight {
  MarketInsight({
    required this.careerSlug,
    this.catalogTitle = '',
    required this.demandLevel,
    required this.growthPercent,
    required this.entrySalaryPkr,
    required this.midSalaryPkr,
    required this.seniorSalaryPkr,
    required this.entrySalaryAbroadUsd,
    required this.seniorSalaryAbroadUsd,
    required this.jobOpenings12m,
    required this.remoteFriendly,
    required this.topHiringCities,
    required this.topEmployers,
    required this.inDemandSkills,
    required this.outlookSummary,
  });

  final String careerSlug;

  /// The name of the career in the catalog, if the server knows it.
  final String catalogTitle;
  final String demandLevel;
  final int growthPercent;
  final int entrySalaryPkr;
  final int midSalaryPkr;
  final int seniorSalaryPkr;
  final int entrySalaryAbroadUsd;
  final int seniorSalaryAbroadUsd;
  final int jobOpenings12m;
  final bool remoteFriendly;
  final List<String> topHiringCities;
  final List<String> topEmployers;
  final List<String> inDemandSkills;
  final String outlookSummary;

  String get careerTitle => catalogTitle.isNotEmpty ? catalogTitle : careerSlug
      .split('-')
      .map((p) => p.isEmpty ? p : '${p[0].toUpperCase()}${p.substring(1)}')
      .join(' ');

  String get demandLabel => switch (demandLevel) {
        'very_high' => 'Very High',
        'high' => 'High',
        'medium' => 'Medium',
        'low' => 'Low',
        _ => demandLevel,
      };

  factory MarketInsight.fromJson(Map<String, dynamic> j) => MarketInsight(
        careerSlug: j['career_slug'] as String,
        catalogTitle: j['career_title'] as String? ?? '',
        demandLevel: j['demand_level'] as String? ?? 'medium',
        growthPercent: (j['growth_percent'] as num?)?.toInt() ?? 0,
        entrySalaryPkr: (j['entry_salary_pkr'] as num?)?.toInt() ?? 0,
        midSalaryPkr: (j['mid_salary_pkr'] as num?)?.toInt() ?? 0,
        seniorSalaryPkr: (j['senior_salary_pkr'] as num?)?.toInt() ?? 0,
        entrySalaryAbroadUsd:
            (j['entry_salary_abroad_usd'] as num?)?.toInt() ?? 0,
        seniorSalaryAbroadUsd:
            (j['senior_salary_abroad_usd'] as num?)?.toInt() ?? 0,
        jobOpenings12m: (j['job_openings_12m'] as num?)?.toInt() ?? 0,
        remoteFriendly: (j['remote_friendly'] as bool?) ?? false,
        topHiringCities:
            (j['top_hiring_cities'] as List?)?.cast<String>() ?? const [],
        topEmployers:
            (j['top_employers'] as List?)?.cast<String>() ?? const [],
        inDemandSkills:
            (j['in_demand_skills'] as List?)?.cast<String>() ?? const [],
        outlookSummary: j['outlook_summary'] as String? ?? '',
      );
}

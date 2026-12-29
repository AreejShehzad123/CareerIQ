class RequiredSkill {
  RequiredSkill({required this.name, required this.level});

  final String name;

  /// How strong the career needs it, 1 to 5.
  final int level;

  factory RequiredSkill.fromJson(Map<String, dynamic> j) => RequiredSkill(
        name: j['name'] as String? ?? '',
        level: (j['level'] as num?)?.toInt() ?? 0,
      );
}

class ComparisonItem {
  ComparisonItem({
    required this.slug,
    required this.title,
    required this.field,
    required this.personalityFit,
    required this.riasecCode,
    required this.description,
    required this.requiredSkills,
    required this.hasMarketData,
    required this.entrySalaryPkr,
    required this.midSalaryPkr,
    required this.seniorSalaryPkr,
    required this.demandLevel,
    required this.growthPercent,
    required this.remoteFriendly,
    required this.topEmployers,
    required this.inDemandSkills,
  });

  final String slug;
  final String title;
  final String field;
  final String personalityFit;
  final String riasecCode;
  final String description;

  /// The most important first.
  final List<RequiredSkill> requiredSkills;

  /// Market figures exist for some careers only.
  final bool hasMarketData;
  final int entrySalaryPkr;
  final int midSalaryPkr;
  final int seniorSalaryPkr;
  final String demandLevel;
  final int growthPercent;
  final bool remoteFriendly;
  final List<String> topEmployers;
  final List<String> inDemandSkills;

  factory ComparisonItem.fromJson(Map<String, dynamic> j) => ComparisonItem(
        slug: j['slug'] as String,
        title: j['title'] as String? ?? '',
        field: j['field'] as String? ?? '',
        personalityFit: j['personality_fit'] as String? ?? 'N/A',
        riasecCode: j['riasec_code'] as String? ?? 'N/A',
        description: j['description'] as String? ?? '',
        requiredSkills:
            (j['required_skills_detail'] as List? ?? const [])
                .cast<Map<String, dynamic>>()
                .map(RequiredSkill.fromJson)
                .toList(),
        hasMarketData: j['has_market_data'] as bool? ?? false,
        entrySalaryPkr: (j['entry_salary_pkr'] as num?)?.toInt() ?? 0,
        midSalaryPkr: (j['mid_salary_pkr'] as num?)?.toInt() ?? 0,
        seniorSalaryPkr: (j['senior_salary_pkr'] as num?)?.toInt() ?? 0,
        demandLevel: j['demand_level'] as String? ?? 'unknown',
        growthPercent: (j['growth_percent'] as num?)?.toInt() ?? 0,
        remoteFriendly: (j['remote_friendly'] as bool?) ?? false,
        topEmployers:
            (j['top_employers'] as List?)?.cast<String>() ?? const [],
        inDemandSkills:
            (j['in_demand_skills'] as List?)?.cast<String>() ?? const [],
      );
}

class PopularPair {
  PopularPair({required this.title, required this.slugs});
  final String title;
  final List<String> slugs;
  factory PopularPair.fromJson(Map<String, dynamic> j) => PopularPair(
        title: j['title'] as String? ?? '',
        slugs: (j['slugs'] as List?)?.cast<String>() ?? const [],
      );
}

import '../../shared/models/match_reason.dart';

class University {
  University({
    required this.slug,
    required this.name,
    required this.short,
    required this.city,
    required this.province,
    required this.sector,
    required this.rankingQs,
    required this.feeRange,
    required this.programs,
    required this.admissionTest,
    required this.website,
    required this.hasHostel,
    required this.hostelType,
    required this.hasScholarships,
    required this.hasTransport,
    required this.genderPolicy,
  });

  final String slug;
  final String name;
  final String short;
  final String city;
  final String province;
  final String sector;
  final int? rankingQs;
  final String feeRange;
  final List<String> programs;
  final String admissionTest;
  final String website;
  final bool hasHostel;
  final String hostelType; // Boys & Girls separate / Only Boys / Only Girls / N/A
  final bool hasScholarships;
  final bool hasTransport;
  final String genderPolicy; // Co-ed / Boys-only / Girls-only

  bool get isPublic => sector == 'public';

  factory University.fromJson(Map<String, dynamic> j) => University(
        slug: j['slug'] as String,
        name: j['name'] as String,
        short: j['short'] as String? ?? '',
        city: j['city'] as String? ?? '',
        province: j['province'] as String? ?? '',
        sector: j['sector'] as String? ?? '',
        rankingQs: (j['ranking_qs'] as num?)?.toInt(),
        feeRange: j['fee_range'] as String? ?? '',
        programs: (j['programs'] as List?)?.cast<String>() ?? const [],
        admissionTest: j['admission_test'] as String? ?? '',
        website: j['website'] as String? ?? '',
        hasHostel: (j['has_hostel'] as bool?) ?? false,
        hostelType: j['hostel_type'] as String? ?? '',
        hasScholarships: (j['has_scholarships'] as bool?) ?? false,
        hasTransport: (j['has_transport'] as bool?) ?? false,
        genderPolicy: j['gender_policy'] as String? ?? '',
      );
}

class UniversityStats {
  UniversityStats({
    required this.total,
    required this.public,
    required this.private,
    required this.provincesCovered,
  });
  final int total;
  final int public;
  final int private;
  final int provincesCovered;

  factory UniversityStats.fromJson(Map<String, dynamic> j) => UniversityStats(
        total: (j['total'] as num?)?.toInt() ?? 0,
        public: (j['public'] as num?)?.toInt() ?? 0,
        private: (j['private'] as num?)?.toInt() ?? 0,
        provincesCovered: (j['provinces_covered'] as num?)?.toInt() ?? 0,
      );
}

class UniversityFilter {
  const UniversityFilter({
    this.query = '',
    this.province = '',
    this.sector = '',
    this.program = '',
  });
  final String query;
  final String province;
  final String sector;
  final String program;

  UniversityFilter copyWith({
    String? query,
    String? province,
    String? sector,
    String? program,
  }) =>
      UniversityFilter(
        query: query ?? this.query,
        province: province ?? this.province,
        sector: sector ?? this.sector,
        program: program ?? this.program,
      );

  Map<String, dynamic> toQueryParams() => {
        if (query.isNotEmpty) 'q': query,
        if (province.isNotEmpty) 'province': province,
        if (sector.isNotEmpty) 'sector': sector,
        if (program.isNotEmpty) 'program': program,
      };
}

class UniversityMatch {
  UniversityMatch({
    required this.university,
    required this.percent,
    required this.reasons,
  });
  final University university;
  final int percent;
  final List<MatchReason> reasons;

  factory UniversityMatch.fromJson(Map<String, dynamic> j) => UniversityMatch(
        university: University.fromJson(j),
        percent: (j['match_percent'] as num?)?.round() ?? 0,
        reasons: (j['reasons'] as List? ?? [])
            .cast<Map<String, dynamic>>()
            .map(MatchReason.fromJson)
            .toList(),
      );
}

class RecommendedUniversities {
  RecommendedUniversities({
    required this.items,
    required this.basedOn,
    required this.province,
  });
  final List<UniversityMatch> items;
  final List<String> basedOn;

  /// The province the server used, which may come from the profile city.
  final String province;

  factory RecommendedUniversities.fromJson(Map<String, dynamic> j) =>
      RecommendedUniversities(
        items: (j['items'] as List? ?? [])
            .cast<Map<String, dynamic>>()
            .map(UniversityMatch.fromJson)
            .toList(),
        basedOn: (j['based_on'] as List? ?? []).cast<String>(),
        province: (j['preferences'] as Map?)?['province'] as String? ?? '',
      );
}

class UniversityPreferences {
  const UniversityPreferences({
    this.province,
    this.budgetMax = 0,
    this.sector = '',
    this.needsHostel = false,
  });

  /// Null until chosen, so the server can use the profile city; '' means any.
  final String? province;
  final int budgetMax; // PKR per year, 0 = any
  final String sector;
  final bool needsHostel;

  UniversityPreferences copyWith({
    String? province,
    int? budgetMax,
    String? sector,
    bool? needsHostel,
  }) =>
      UniversityPreferences(
        province: province ?? this.province,
        budgetMax: budgetMax ?? this.budgetMax,
        sector: sector ?? this.sector,
        needsHostel: needsHostel ?? this.needsHostel,
      );

  Map<String, dynamic> toQueryParams() => {
        if (province != null) 'province': province!.isEmpty ? 'any' : province,
        if (budgetMax > 0) 'budget_max': budgetMax,
        if (sector.isNotEmpty) 'sector': sector,
        if (needsHostel) 'needs_hostel': 'true',
      };
}

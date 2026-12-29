class Career {
  Career({
    required this.slug,
    required this.title,
    required this.field,
    required this.description,
    required this.sectors,
    required this.growthOutlook,
    required this.riasec,
    required this.mbtiFit,
    required this.requiredSkills,
  });

  final String slug;
  final String title;
  final String field;
  final String description;
  final List<String> sectors;
  final String growthOutlook;
  final String riasec;
  final List<String> mbtiFit;

  /// Skill id -> required level (1-5 stars).
  final Map<String, int> requiredSkills;

  factory Career.fromJson(Map<String, dynamic> json) {
    final skills = <String, int>{};
    final raw = json['required_skills'];
    if (raw is Map) {
      raw.forEach((k, v) => skills[k.toString()] = (v as num).toInt());
    }
    return Career(
      slug: json['slug'] as String,
      title: json['title'] as String,
      field: json['field'] as String,
      description: (json['description'] ?? '') as String,
      sectors: List<String>.from(json['sectors'] ?? const []),
      growthOutlook: (json['growth_outlook'] ?? '') as String,
      riasec: (json['riasec'] ?? '') as String,
      mbtiFit: List<String>.from(json['mbti_fit'] ?? const []),
      requiredSkills: skills,
    );
  }
}

class CareerSkillRequirement {
  CareerSkillRequirement({required this.id, required this.name, required this.level});

  final String id;
  final String name;
  final int level;

  factory CareerSkillRequirement.fromJson(Map<String, dynamic> json) => CareerSkillRequirement(
        id: json['id'] as String,
        name: json['name'] as String,
        level: (json['level'] as num).toInt(),
      );
}

class CareerDetail {
  CareerDetail({required this.career, required this.skills});

  final Career career;
  final List<CareerSkillRequirement> skills;

  factory CareerDetail.fromJson(Map<String, dynamic> json) => CareerDetail(
        career: Career.fromJson(json),
        skills: ((json['required_skills_detail'] ?? const []) as List)
            .map((e) => CareerSkillRequirement.fromJson(e as Map<String, dynamic>))
            .toList()
          ..sort((a, b) => b.level.compareTo(a.level)),
      );
}

class CareerPage {
  CareerPage({required this.items, required this.total, required this.page, required this.perPage});

  final List<Career> items;
  final int total;
  final int page;
  final int perPage;

  int get totalPages => total == 0 ? 1 : (total + perPage - 1) ~/ perPage;

  factory CareerPage.fromJson(Map<String, dynamic> json) => CareerPage(
        items: (json['items'] as List).map((e) => Career.fromJson(e as Map<String, dynamic>)).toList(),
        total: (json['total'] as num).toInt(),
        page: (json['page'] as num).toInt(),
        perPage: (json['per_page'] as num).toInt(),
      );
}

class FieldCount {
  FieldCount({required this.field, required this.count});

  final String field;
  final int count;
}

class FieldsSummary {
  FieldsSummary({required this.fields, required this.totalCareers});

  final List<FieldCount> fields;
  final int totalCareers;

  factory FieldsSummary.fromJson(Map<String, dynamic> json) => FieldsSummary(
        fields: (json['items'] as List)
            .map((e) => FieldCount(field: e['field'] as String, count: (e['count'] as num).toInt()))
            .toList(),
        totalCareers: (json['total_careers'] as num).toInt(),
      );
}

class CareersQuery {
  const CareersQuery({this.q = '', this.field = '', this.page = 1});

  final String q;
  final String field;
  final int page;

  CareersQuery copyWith({String? q, String? field, int? page}) =>
      CareersQuery(q: q ?? this.q, field: field ?? this.field, page: page ?? this.page);

  @override
  bool operator ==(Object other) =>
      other is CareersQuery && other.q == q && other.field == field && other.page == page;

  @override
  int get hashCode => Object.hash(q, field, page);
}

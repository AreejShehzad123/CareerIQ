/// Numerology data classes (Phase 9 — replaces Astrology).
library;

List<String> _strings(Object? value) => (value as List?)?.cast<String>() ?? const [];

List<T> _list<T>(Object? value, T Function(Map<String, dynamic>) parse) =>
    (value as List? ?? []).cast<Map<String, dynamic>>().map(parse).toList();

int _int(Object? value) => (value as num?)?.toInt() ?? 0;

class NumberMeaning {
  NumberMeaning.fromJson(Map<String, dynamic> j)
      : title = j['title'] as String? ?? '',
        meaning = j['meaning'] as String? ?? '',
        keywords = _strings(j['keywords']),
        strengths = _strings(j['strengths']),
        challenges = _strings(j['challenges']),
        guidance = j['guidance'] as String? ?? '',
        careerPaths = _strings(j['career_paths']),
        workStyle = j['work_style'] as String? ?? '',
        isMaster = j['is_master'] as bool? ?? false;

  final String title;
  final String meaning;
  final List<String> keywords;
  final List<String> strengths;
  final List<String> challenges;
  final String guidance;
  final List<String> careerPaths;
  final String workStyle;
  final bool isMaster;
}

/// One of the five numbers of a student, with its meaning.
class ProfileNumber {
  ProfileNumber.fromJson(Map<String, dynamic> j)
      : key = j['key'] as String? ?? '',
        label = j['label'] as String? ?? '',
        number = (j['number'] as num?)?.toInt(),
        about = j['about'] as String? ?? '',
        source = j['source'] as String? ?? '',
        calculation = j['calculation'] as String? ?? '',
        meaning = NumberMeaning.fromJson(j['meaning'] as Map<String, dynamic>? ?? {});

  final String key;
  final String label;

  /// Null if the name has no letters of this kind, e.g. no consonants.
  final int? number;
  final String about;
  final String source;
  final String calculation;
  final NumberMeaning meaning;
}

class LuckyColor {
  LuckyColor.fromJson(Map<String, dynamic> j)
      : name = j['name'] as String? ?? '',
        value = 0xFF000000 |
            (int.tryParse((j['hex'] as String? ?? '').replaceFirst('#', ''), radix: 16) ?? 0);

  final String name;

  /// 0xAARRGGBB
  final int value;
}

class LuckyFeatures {
  LuckyFeatures.fromJson(Map<String, dynamic> j)
      : numbers = (j['numbers'] as List?)?.cast<int>() ?? const [],
        colors = _list(j['colors'], LuckyColor.fromJson),
        gemstones = _strings(j['gemstones']),
        days = _strings(j['days']);

  final List<int> numbers;
  final List<LuckyColor> colors;
  final List<String> gemstones;
  final List<String> days;
}

class PersonalYear {
  PersonalYear.fromJson(Map<String, dynamic> j)
      : year = _int(j['year']),
        number = _int(j['number']),
        theme = j['theme'] as String? ?? '',
        summary = j['summary'] as String? ?? '',
        opportunities = _strings(j['opportunities']),
        challenges = _strings(j['challenges']);

  final int year;
  final int number;
  final String theme;
  final String summary;
  final List<String> opportunities;
  final List<String> challenges;
}

class AlignedCareer {
  AlignedCareer.fromJson(Map<String, dynamic> j)
      : title = j['title'] as String? ?? '',
        matches = _strings(j['matches']);

  final String title;

  /// The numbers it belongs to: "Life Path", "Destiny" or both.
  final List<String> matches;
}

class AlignedCareers {
  AlignedCareers.fromJson(Map<String, dynamic> j)
      : top = _list(j['top'], AlignedCareer.fromJson),
        complementary = _strings(j['complementary']),
        why = _strings(j['why']),
        note = j['note'] as String? ?? '';

  final List<AlignedCareer> top;
  final List<String> complementary;
  final List<String> why;
  final String note;
}

class NumerologyProfile {
  NumerologyProfile._(Map<String, dynamic> profile, Map<String, dynamic> j)
      : fullName = profile['full_name'] as String? ?? '',
        birthDate = profile['birth_date'] as String? ?? '',
        numbers = _list(j['numbers'], ProfileNumber.fromJson),
        lucky = LuckyFeatures.fromJson(j['lucky'] as Map<String, dynamic>? ?? {}),
        years = _list(j['personal_years'], PersonalYear.fromJson),
        careers = AlignedCareers.fromJson(j['careers'] as Map<String, dynamic>? ?? {}),
        note = j['note'] as String? ?? '';

  /// Null if the student has not entered a name and birth date yet.
  static NumerologyProfile? fromJson(Map<String, dynamic> j) => j['has_profile'] == true
      ? NumerologyProfile._(j['profile'] as Map<String, dynamic>? ?? {}, j)
      : null;

  final String fullName;
  final String birthDate;
  final List<ProfileNumber> numbers;
  final LuckyFeatures lucky;

  /// The year to show first comes first.
  final List<PersonalYear> years;
  final AlignedCareers careers;
  final String note;

  /// Leaves out the birth date, which is private. That also means leaving out how
  /// the numbers are calculated.
  String get shareText => [
        'My numerology numbers ($fullName)',
        for (final n in numbers)
          if (n.number != null) '${n.label}: ${n.number} - ${n.meaning.title}',
        'Lucky numbers: ${lucky.numbers.join(', ')}',
        if (years.isNotEmpty) 'My ${years.first.year}: ${years.first.theme}',
        'Careers linked with my numbers: ${careers.top.map((c) => c.title).join(', ')}',
        '',
        'From CareerIQ. A traditional reflection tool, not a career assessment.',
      ].join('\n');
}

class NumberCatalogItem {
  NumberCatalogItem({
    required this.number,
    required this.isMaster,
    required this.meaning,
  });
  final int number;
  final bool isMaster;
  final NumberMeaning meaning;

  factory NumberCatalogItem.fromJson(Map<String, dynamic> j) =>
      NumberCatalogItem(
        number: (j['number'] as num?)?.toInt() ?? 0,
        isMaster: (j['is_master'] as bool?) ?? false,
        meaning: NumberMeaning.fromJson(j),
      );
}

class CareerInsights {
  CareerInsights({
    required this.hasProfile,
    required this.lifePath,
    required this.destiny,
    required this.lifePathTitle,
    required this.destinyTitle,
    required this.recommendedCareers,
    required this.combinedStrengths,
    required this.workStyleNotes,
    required this.disclaimer,
  });

  final bool hasProfile;
  final int lifePath;
  final int destiny;
  final String lifePathTitle;
  final String destinyTitle;
  final List<String> recommendedCareers;
  final List<String> combinedStrengths;
  final List<String> workStyleNotes;
  final String disclaimer;

  factory CareerInsights.fromJson(Map<String, dynamic> j) => CareerInsights(
        hasProfile: (j['has_profile'] as bool?) ?? false,
        lifePath: (j['life_path'] as num?)?.toInt() ?? 0,
        destiny: (j['destiny'] as num?)?.toInt() ?? 0,
        lifePathTitle: j['life_path_title'] as String? ?? '',
        destinyTitle: j['destiny_title'] as String? ?? '',
        recommendedCareers:
            (j['recommended_careers'] as List?)?.cast<String>() ?? const [],
        combinedStrengths:
            (j['combined_strengths'] as List?)?.cast<String>() ?? const [],
        workStyleNotes:
            (j['work_style_notes'] as List?)?.cast<String>() ?? const [],
        disclaimer: j['disclaimer'] as String? ?? '',
      );
}

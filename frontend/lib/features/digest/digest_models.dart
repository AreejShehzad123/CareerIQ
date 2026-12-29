class DigestTip {
  const DigestTip({
    required this.id,
    required this.icon,
    required this.category,
    required this.title,
    required this.body,
  });
  final String id;
  final String icon;
  final String category;
  final String title;
  final String body;

  factory DigestTip.fromJson(Map<String, dynamic> j) => DigestTip(
        id: j['id'] as String? ?? '',
        icon: j['icon'] as String? ?? 'lightbulb',
        category: j['category'] as String? ?? '',
        title: j['title'] as String? ?? '',
        body: j['body'] as String? ?? '',
      );

  String get categoryLabel => category.replaceAll('_', ' ').toUpperCase();
}

/// The quote or the fact of the day.
class DailyText {
  const DailyText({
    required this.body,
    this.author = '',
    this.source = 'CareerIQ',
    this.sourceUrl = '',
    this.isLive = false,
    this.updatedAt,
  });
  final String body;
  final String author;
  final String source;
  final String sourceUrl;

  /// True if it came from an outside service, false for CareerIQ's own collection.
  final bool isLive;
  final DateTime? updatedAt;

  factory DailyText.fromJson(Map<String, dynamic> j) => DailyText(
        body: j['body'] as String? ?? '',
        author: j['author'] as String? ?? '',
        source: j['source'] as String? ?? 'CareerIQ',
        sourceUrl: j['source_url'] as String? ?? '',
        isLive: j['is_live'] as bool? ?? false,
        updatedAt: _time(j['updated_at']),
      );
}

/// A tip for the student's own field of study.
class FieldTip {
  const FieldTip({required this.label, required this.tip});
  final String label;
  final DigestTip tip;

  factory FieldTip.fromJson(Map<String, dynamic> j) => FieldTip(
        label: j['label'] as String? ?? '',
        tip: DigestTip.fromJson((j['tip'] as Map<String, dynamic>?) ?? {}),
      );
}

class DailyDigest {
  const DailyDigest({
    required this.date,
    required this.tipOfDay,
    required this.fieldTip,
    required this.weeklyTips,
    required this.updatedAt,
    required this.nextUpdateAt,
  });
  final String date;
  final DigestTip tipOfDay;

  /// Null if there are no tips for the student's field.
  final FieldTip? fieldTip;
  final List<DigestTip> weeklyTips;
  final DateTime? updatedAt;
  final DateTime? nextUpdateAt;

  factory DailyDigest.fromJson(Map<String, dynamic> j) => DailyDigest(
        date: j['date'] as String? ?? '',
        tipOfDay: DigestTip.fromJson((j['tip_of_day'] as Map<String, dynamic>?) ?? {}),
        fieldTip: j['field_tip'] == null
            ? null
            : FieldTip.fromJson(j['field_tip'] as Map<String, dynamic>),
        weeklyTips: (j['more_tips'] as List? ?? [])
            .cast<Map<String, dynamic>>()
            .map(DigestTip.fromJson)
            .toList(),
        updatedAt: _time(j['updated_at']),
        nextUpdateAt: _time(j['next_update_at']),
      );
}

DateTime? _time(Object? value) => value is String ? DateTime.tryParse(value) : null;

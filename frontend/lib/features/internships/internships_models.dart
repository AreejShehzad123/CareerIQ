class Internship {
  Internship({
    required this.slug,
    required this.title,
    required this.company,
    required this.location,
    required this.mode,
    required this.durationMonths,
    required this.stipendPkr,
    required this.field,
    required this.level,
    required this.deadline,
    required this.postedDate,
    required this.requirements,
    required this.responsibilities,
    required this.applicationUrl,
    required this.tags,
    this.isLive = false,
    bool? isPaid,
    this.salaryText = '',
    this.source = '',
    this.fetchedAt,
  }) : isPaid = isPaid ?? stipendPkr > 0;

  final String slug;
  final String title;
  final String company;
  final String location;
  final String mode;

  /// Null when the source does not say.
  final int? durationMonths;
  final int stipendPkr;
  final String field;
  final String level;
  final String deadline;
  final String postedDate;
  final List<String> requirements;
  final String responsibilities;
  final String applicationUrl;
  final List<String> tags;

  /// True for internships fetched from an external API, false for curated ones.
  final bool isLive;
  final bool isPaid;

  /// Pay in its original currency, for live internships that state it.
  final String salaryText;
  final String source;
  final DateTime? fetchedAt;

  bool get isRemote => mode == 'remote';
  bool get isHybrid => mode == 'hybrid';

  factory Internship.fromJson(Map<String, dynamic> j) => Internship(
        slug: j['slug'] as String,
        title: j['title'] as String? ?? '',
        company: j['company'] as String? ?? '',
        location: j['location'] as String? ?? '',
        mode: j['mode'] as String? ?? 'onsite',
        durationMonths: (j['duration_months'] as num?)?.toInt(),
        stipendPkr: (j['stipend_pkr'] as num?)?.toInt() ?? 0,
        field: j['field'] as String? ?? '',
        level: j['level'] as String? ?? '',
        deadline: j['deadline'] as String? ?? '',
        postedDate: j['posted_date'] as String? ?? '',
        requirements: (j['requirements'] as List?)?.cast<String>() ?? const [],
        responsibilities: j['responsibilities'] as String? ?? '',
        applicationUrl: (j['apply_url'] ?? j['application_url']) as String? ?? '',
        tags: (j['tags'] as List?)?.cast<String>() ?? const [],
        isLive: j['is_live'] as bool? ?? false,
        isPaid: j['is_paid'] as bool?,
        salaryText: j['salary_text'] as String? ?? '',
        source: j['source'] as String? ?? '',
        fetchedAt: DateTime.tryParse(j['fetched_at'] as String? ?? ''),
      );
}

/// 'Updated 3 hours ago'
String updatedAgo(DateTime time, {DateTime? now}) {
  final age = (now ?? DateTime.now()).difference(time);
  String ago(int n, String unit) => 'Updated $n $unit${n == 1 ? '' : 's'} ago';
  if (age.inMinutes < 1) return 'Updated just now';
  if (age.inHours < 1) return ago(age.inMinutes, 'minute');
  if (age.inDays < 1) return ago(age.inHours, 'hour');
  return ago(age.inDays, 'day');
}

class InternshipStats {
  InternshipStats({
    required this.liveCount,
    required this.featuredCount,
    required this.paid,
    required this.remote,
    required this.hybrid,
  });
  final int liveCount;
  final int featuredCount;
  final int paid;
  final int remote;
  final int hybrid;

  factory InternshipStats.fromJson(Map<String, dynamic> j) => InternshipStats(
        liveCount: (j['live_count'] as num?)?.toInt() ?? 0,
        featuredCount: ((j['featured_count'] ?? j['total']) as num?)?.toInt() ?? 0,
        paid: (j['paid'] as num?)?.toInt() ?? 0,
        remote: (j['remote'] as num?)?.toInt() ?? 0,
        hybrid: (j['hybrid'] as num?)?.toInt() ?? 0,
      );
}

class InternshipFilter {
  const InternshipFilter({
    this.query = '',
    this.mode = '',
    this.paidOnly = false,
  });
  final String query;
  final String mode;
  final bool paidOnly;

  InternshipFilter copyWith({String? query, String? mode, bool? paidOnly}) =>
      InternshipFilter(
        query: query ?? this.query,
        mode: mode ?? this.mode,
        paidOnly: paidOnly ?? this.paidOnly,
      );

  Map<String, dynamic> toQueryParams() => {
        if (query.isNotEmpty) 'q': query,
        if (mode.isNotEmpty) 'mode': mode,
        if (paidOnly) 'paid': 'true',
      };
}

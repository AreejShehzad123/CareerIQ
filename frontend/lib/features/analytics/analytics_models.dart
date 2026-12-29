class HeadlineStats {
  HeadlineStats({
    required this.assessmentsDone,
    required this.topMatchPercent,
    required this.interviewAvg,
    required this.interviewTrend,
    required this.roadmapTotal,
    required this.roadmapDone,
    required this.roadmapPercent,
  });

  final int assessmentsDone;
  final double topMatchPercent;
  final double interviewAvg;
  final double interviewTrend;
  final int roadmapTotal;
  final int roadmapDone;
  final double roadmapPercent;

  factory HeadlineStats.fromJson(Map<String, dynamic> j) => HeadlineStats(
        assessmentsDone: (j['assessments_done'] as num?)?.toInt() ?? 0,
        topMatchPercent: (j['top_match_percent'] as num?)?.toDouble() ?? 0,
        interviewAvg: (j['interview_avg'] as num?)?.toDouble() ?? 0,
        interviewTrend: (j['interview_trend'] as num?)?.toDouble() ?? 0,
        roadmapTotal: (j['roadmap_total'] as num?)?.toInt() ?? 0,
        roadmapDone: (j['roadmap_done'] as num?)?.toInt() ?? 0,
        roadmapPercent: (j['roadmap_percent'] as num?)?.toDouble() ?? 0,
      );
}

class WeeklyActivity {
  WeeklyActivity({required this.week, required this.activity});
  final String week;
  final int activity;
  factory WeeklyActivity.fromJson(Map<String, dynamic> j) => WeeklyActivity(
        week: j['week'] as String? ?? '',
        activity: (j['activity'] as num?)?.toInt() ?? 0,
      );
}

class RadarPoint {
  RadarPoint({required this.label, required this.value, required this.max});
  final String label;
  final double value;
  final double max;
  factory RadarPoint.fromJson(Map<String, dynamic> j) => RadarPoint(
        label: j['label'] as String? ?? '',
        value: (j['value'] as num?)?.toDouble() ?? 0,
        max: (j['max'] as num?)?.toDouble() ?? 5,
      );
}

class InterviewHistoryPoint {
  InterviewHistoryPoint({required this.date, required this.score});
  final String date;
  final double score;
  factory InterviewHistoryPoint.fromJson(Map<String, dynamic> j) =>
      InterviewHistoryPoint(
        date: j['date'] as String? ?? '',
        score: (j['score'] as num?)?.toDouble() ?? 0,
      );
}

class Insight {
  Insight({
    required this.icon,
    required this.color,
    required this.title,
    required this.text,
  });
  final String icon;
  final String color;
  final String title;
  final String text;
  factory Insight.fromJson(Map<String, dynamic> j) => Insight(
        icon: j['icon'] as String? ?? 'lightbulb',
        color: j['color'] as String? ?? 'primary',
        title: j['title'] as String? ?? '',
        text: j['text'] as String? ?? '',
      );
}

class AnalyticsData {
  AnalyticsData({
    required this.headline,
    required this.weekly,
    required this.radar,
    required this.interviewHistory,
    required this.insights,
  });

  final HeadlineStats headline;
  final List<WeeklyActivity> weekly;
  final List<RadarPoint> radar;
  final List<InterviewHistoryPoint> interviewHistory;
  final List<Insight> insights;

  factory AnalyticsData.fromJson(Map<String, dynamic> j) => AnalyticsData(
        headline: HeadlineStats.fromJson(
            j['headline'] as Map<String, dynamic>? ?? {}),
        weekly: (j['weekly_activity'] as List? ?? [])
            .cast<Map<String, dynamic>>()
            .map(WeeklyActivity.fromJson)
            .toList(),
        radar: (j['skills_radar'] as List? ?? [])
            .cast<Map<String, dynamic>>()
            .map(RadarPoint.fromJson)
            .toList(),
        interviewHistory: (j['interview_history'] as List? ?? [])
            .cast<Map<String, dynamic>>()
            .map(InterviewHistoryPoint.fromJson)
            .toList(),
        insights: (j['insights'] as List? ?? [])
            .cast<Map<String, dynamic>>()
            .map(Insight.fromJson)
            .toList(),
      );
}

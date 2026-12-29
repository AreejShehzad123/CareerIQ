class StudyDay {
  StudyDay({required this.day, required this.minutes, required this.sessions});
  final String day;
  final int minutes;
  final int sessions;
  factory StudyDay.fromJson(Map<String, dynamic> j) => StudyDay(
        day: j['day'] as String? ?? '',
        minutes: (j['minutes'] as num?)?.toInt() ?? 0,
        sessions: (j['sessions'] as num?)?.toInt() ?? 0,
      );
}

class StudyOverview {
  StudyOverview({
    required this.todayMinutes,
    required this.weekMinutes,
    required this.streakDays,
    required this.dailyGoalMinutes,
    required this.goalPercent,
    required this.sessionsToday,
    required this.chart,
  });
  final int todayMinutes;
  final int weekMinutes;
  final int streakDays;
  final int dailyGoalMinutes;
  final double goalPercent;
  final int sessionsToday;
  final List<StudyDay> chart;

  factory StudyOverview.fromJson(Map<String, dynamic> j) => StudyOverview(
        todayMinutes: (j['today_minutes'] as num?)?.toInt() ?? 0,
        weekMinutes: (j['week_minutes'] as num?)?.toInt() ?? 0,
        streakDays: (j['streak_days'] as num?)?.toInt() ?? 0,
        dailyGoalMinutes: (j['daily_goal_minutes'] as num?)?.toInt() ?? 60,
        goalPercent: (j['goal_percent'] as num?)?.toDouble() ?? 0,
        sessionsToday: (j['sessions_today'] as num?)?.toInt() ?? 0,
        chart: (j['chart'] as List? ?? [])
            .cast<Map<String, dynamic>>()
            .map(StudyDay.fromJson)
            .toList(),
      );
}

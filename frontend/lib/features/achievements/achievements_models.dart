class Achievement {
  Achievement({
    required this.slug,
    required this.name,
    required this.description,
    required this.icon,
    required this.category,
    required this.xp,
    required this.rarity,
    this.xpLabel,
    this.progress,
  });

  final String slug;
  final String name;
  final String description;
  final String icon;
  final String category;
  final int xp;
  final String rarity;

  /// Shown instead of the XP, for badges that are rewarded in another way.
  final String? xpLabel;

  /// How far a locked badge is. Null if it is earned in a single step.
  final Progress? progress;

  factory Achievement.fromJson(Map<String, dynamic> j) => Achievement(
        slug: j['slug'] as String,
        name: j['name'] as String,
        description: j['description'] as String? ?? '',
        icon: j['icon'] as String? ?? 'emoji_events',
        category: j['category'] as String? ?? '',
        xp: (j['xp'] as num?)?.toInt() ?? 0,
        rarity: j['rarity'] as String? ?? 'common',
        xpLabel: j['xp_label'] as String?,
        progress: j['progress'] == null ? null : Progress.fromJson(j['progress'] as Map<String, dynamic>),
      );
}

class AchievementsSummary {
  AchievementsSummary({
    required this.level,
    required this.totalXp,
    required this.xpInLevel,
    required this.xpLevelCap,
    required this.xpToNext,
    required this.unlocked,
    required this.locked,
    required this.unlockedCount,
    required this.totalCount,
    required this.newBadges,
    required this.streak,
    required this.weekly,
    required this.certificates,
  });

  final int level;
  final int totalXp;
  final int xpInLevel;
  final int xpLevelCap;
  final int xpToNext;
  final List<Achievement> unlocked;
  final List<Achievement> locked;
  final int unlockedCount;
  final int totalCount;

  /// Slugs of the badges earned since the last visit.
  final List<String> newBadges;
  final LoginStreak streak;
  final WeeklyChallenges weekly;
  final List<Certificate> certificates;

  double get progressPercent => xpInLevel / xpLevelCap;

  factory AchievementsSummary.fromJson(Map<String, dynamic> j) =>
      AchievementsSummary(
        level: (j['level'] as num?)?.toInt() ?? 1,
        totalXp: (j['total_xp'] as num?)?.toInt() ?? 0,
        xpInLevel: (j['xp_in_level'] as num?)?.toInt() ?? 0,
        xpLevelCap: (j['xp_level_cap'] as num?)?.toInt() ?? 500,
        xpToNext: (j['xp_to_next'] as num?)?.toInt() ?? 500,
        unlocked: (j['unlocked'] as List? ?? [])
            .cast<Map<String, dynamic>>()
            .map(Achievement.fromJson)
            .toList(),
        locked: (j['locked'] as List? ?? [])
            .cast<Map<String, dynamic>>()
            .map(Achievement.fromJson)
            .toList(),
        unlockedCount: (j['unlocked_count'] as num?)?.toInt() ?? 0,
        totalCount: (j['total_count'] as num?)?.toInt() ?? 0,
        newBadges: (j['new_badges'] as List? ?? []).cast<String>(),
        streak: LoginStreak.fromJson((j['streak'] as Map<String, dynamic>?) ?? {}),
        weekly: WeeklyChallenges.fromJson((j['weekly'] as Map<String, dynamic>?) ?? {}),
        certificates: _list(j['certificates'], Certificate.fromJson),
      );
}

int _int(Object? value) => (value as num?)?.toInt() ?? 0;

List<T> _list<T>(Object? value, T Function(Map<String, dynamic>) parse) =>
    (value as List? ?? []).cast<Map<String, dynamic>>().map(parse).toList();

class Progress {
  const Progress(this.current, this.target);
  final int current;
  final int target;

  factory Progress.fromJson(Map<String, dynamic> j) => Progress(_int(j['current']), _int(j['target']));

  double get fraction => target == 0 ? 0 : (current / target).clamp(0, 1).toDouble();
}

class StreakMilestone {
  const StreakMilestone({required this.days, required this.xp, required this.earned});
  final int days;
  final int xp;
  final bool earned;

  factory StreakMilestone.fromJson(Map<String, dynamic> j) => StreakMilestone(
      days: _int(j['days']), xp: _int(j['xp']), earned: j['earned'] as bool? ?? false);
}

class LoginStreak {
  const LoginStreak({required this.current, required this.longest, required this.milestones});
  final int current;
  final int longest;
  final List<StreakMilestone> milestones;

  factory LoginStreak.fromJson(Map<String, dynamic> j) => LoginStreak(
      current: _int(j['current']),
      longest: _int(j['longest']),
      milestones: _list(j['milestones'], StreakMilestone.fromJson));

  /// The next badge to reach, or null once all are earned.
  StreakMilestone? get next => milestones.where((m) => !m.earned).firstOrNull;
}

class Challenge {
  const Challenge({
    required this.title,
    required this.description,
    required this.icon,
    required this.route,
    required this.progress,
    required this.completed,
  });
  final String title;
  final String description;
  final String icon;

  /// The page where the challenge is done.
  final String route;
  final Progress progress;
  final bool completed;

  factory Challenge.fromJson(Map<String, dynamic> j) => Challenge(
      title: j['title'] as String? ?? '',
      description: j['description'] as String? ?? '',
      icon: j['icon'] as String? ?? '',
      route: j['route'] as String? ?? '/',
      progress: Progress(_int(j['progress']), _int(j['target'])),
      completed: j['completed'] as bool? ?? false);
}

class WeeklyChallenges {
  const WeeklyChallenges({
    required this.challenges,
    required this.completed,
    required this.bonusXp,
    required this.weeksWon,
    required this.daysLeft,
  });
  final List<Challenge> challenges;
  final bool completed;
  final int bonusXp;
  final int weeksWon;
  final int daysLeft;

  factory WeeklyChallenges.fromJson(Map<String, dynamic> j) => WeeklyChallenges(
      challenges: _list(j['challenges'], Challenge.fromJson),
      completed: j['completed'] as bool? ?? false,
      bonusXp: _int(j['bonus_xp']),
      weeksWon: _int(j['weeks_won']),
      daysLeft: _int(j['days_left']));
}

class Certificate {
  const Certificate({
    required this.type,
    required this.title,
    required this.achievement,
    required this.earned,
    required this.progress,
    this.name = '',
    this.issuedOn,
    this.credentialId = '',
    this.verifyUrl = '',
  });
  final String type;
  final String title;

  /// Completes the sentence "for ...".
  final String achievement;
  final bool earned;
  final Progress progress;
  final String name;
  final DateTime? issuedOn;
  final String credentialId;

  /// Public page where anyone can check this certificate.
  final String verifyUrl;

  factory Certificate.fromJson(Map<String, dynamic> j) => Certificate(
      type: j['type'] as String? ?? '',
      title: j['title'] as String? ?? '',
      achievement: j['achievement'] as String? ?? '',
      earned: j['earned'] as bool? ?? false,
      progress: Progress.fromJson((j['progress'] as Map<String, dynamic>?) ?? {}),
      name: j['name'] as String? ?? '',
      issuedOn: DateTime.tryParse(j['issued_on'] as String? ?? ''),
      credentialId: j['credential_id'] as String? ?? '',
      verifyUrl: j['verify_url'] as String? ?? '');

  String get filename => 'careeriq-$type-certificate.pdf';

  /// "25 December 2026"
  String get issuedText {
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June', 'July', //
      'August', 'September', 'October', 'November', 'December'
    ];
    final d = issuedOn;
    return d == null ? '' : '${d.day} ${months[d.month - 1]} ${d.year}';
  }

  /// LinkedIn's own "add to profile" form, filled in. The student confirms it there.
  Uri get linkedInUrl => Uri.https('www.linkedin.com', '/profile/add', {
        'startTask': 'CERTIFICATION_NAME',
        'name': 'CareerIQ $title',
        'organizationName': 'CareerIQ',
        if (issuedOn != null) 'issueYear': '${issuedOn!.year}',
        if (issuedOn != null) 'issueMonth': '${issuedOn!.month}',
        'certId': credentialId,
        if (verifyUrl.isNotEmpty) 'certUrl': verifyUrl,
      });
}

class LeaderboardEntry {
  LeaderboardEntry({
    required this.initials,
    required this.displayName,
    required this.level,
    required this.totalXp,
    required this.unlockedCount,
    required this.isMe,
  });
  final String initials;
  final String displayName;
  final int level;
  final int totalXp;
  final int unlockedCount;
  final bool isMe;

  factory LeaderboardEntry.fromJson(Map<String, dynamic> j) => LeaderboardEntry(
        initials: j['initials'] as String? ?? '?',
        displayName: j['display_name'] as String? ?? 'Anonymous',
        level: (j['level'] as num?)?.toInt() ?? 1,
        totalXp: (j['total_xp'] as num?)?.toInt() ?? 0,
        unlockedCount: (j['unlocked_count'] as num?)?.toInt() ?? 0,
        isMe: j['is_me'] as bool? ?? false,
      );
}

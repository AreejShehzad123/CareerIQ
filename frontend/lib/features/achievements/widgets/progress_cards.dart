import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/glass_card.dart';
import '../achievements_models.dart';

const _gold = Color(0xFFF59E0B);

class _CardTitle extends StatelessWidget {
  const _CardTitle(this.icon, this.color, this.text, {this.trailing});
  final IconData icon;
  final Color color;
  final String text;
  final String? trailing;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 6,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: color, size: 22),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    text,
                    style: const TextStyle(
                        color: AppColors.text, fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: -0.3),
                  ),
                ),
              ],
            ),
            if (trailing != null)
              Text(trailing!,
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 12, fontWeight: FontWeight.w600)),
          ],
        ),
      );
}

class ProgressLine extends StatelessWidget {
  const ProgressLine(this.fraction, {super.key, this.color = AppColors.primaryBright});
  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: LinearProgressIndicator(
          value: fraction,
          minHeight: 6,
          color: color,
          backgroundColor: AppColors.surfaceElevated,
        ),
      );
}

String _days(int n) => n == 1 ? '1 day' : '$n days';

/// Days in a row, and the badges at 3, 7, 14, 30 and 100 days.
class StreakCard extends StatelessWidget {
  const StreakCard({super.key, required this.streak});
  final LoginStreak streak;

  @override
  Widget build(BuildContext context) {
    final next = streak.next;
    return GlassCard(
      padding: const EdgeInsets.all(22),
      hoverable: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CardTitle(Icons.local_fire_department, _gold, 'Daily Login Streak',
              trailing: 'Longest: ${_days(streak.longest)}'),
          const SizedBox(height: 14),
          Text(
            _days(streak.current),
            style: const TextStyle(
                color: AppColors.text, fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: -1),
          ),
          Text(
            next == null
                ? 'You have earned every streak badge!'
                : '${_days(next.days - streak.current)} to the ${next.days}-day badge (+${next.xp} XP)',
            style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final m in streak.milestones) _Milestone(m)],
          ),
        ],
      ),
    );
  }
}

class _Milestone extends StatelessWidget {
  const _Milestone(this.milestone);
  final StreakMilestone milestone;

  @override
  Widget build(BuildContext context) {
    final earned = milestone.earned;
    return Container(
      width: 72,
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      decoration: BoxDecoration(
        color: earned ? _gold.withValues(alpha: 0.15) : AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: earned ? _gold : AppColors.border),
      ),
      child: Column(
        children: [
          Icon(earned ? Icons.local_fire_department : Icons.lock_outline,
              size: 18, color: earned ? _gold : AppColors.textMuted),
          const SizedBox(height: 4),
          Text('${milestone.days} days',
              style: TextStyle(
                  color: earned ? AppColors.text : AppColors.textMuted, fontSize: 12, fontWeight: FontWeight.w800)),
          Text('+${milestone.xp} XP', style: const TextStyle(color: AppColors.textMuted, fontSize: 10.5)),
        ],
      ),
    );
  }
}

/// The three tasks of this week and their bonus.
class WeeklyCard extends StatelessWidget {
  const WeeklyCard({super.key, required this.weekly});
  final WeeklyChallenges weekly;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(22),
      hoverable: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CardTitle(Icons.flag, AppColors.accentBright, 'Weekly Challenges',
              trailing: weekly.daysLeft == 1 ? 'Last day, resets Monday' : '${weekly.daysLeft} days left, resets Monday'),
          const SizedBox(height: 6),
          for (final c in weekly.challenges) _ChallengeRow(c),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: weekly.completed ? AppColors.success.withValues(alpha: 0.12) : AppColors.primaryTint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              weekly.completed
                  ? 'All done! +${weekly.bonusXp} XP earned. You are a Weekly Champion.'
                  : 'Finish all three for +${weekly.bonusXp} XP and the Weekly Champion badge.',
              style: const TextStyle(color: AppColors.text, fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
          ),
          if (weekly.weeksWon > 0) ...[
            const SizedBox(height: 8),
            Text('Weeks won: ${weekly.weeksWon}',
                style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
          ],
        ],
      ),
    );
  }
}

class _ChallengeRow extends StatelessWidget {
  const _ChallengeRow(this.challenge);
  final Challenge challenge;

  @override
  Widget build(BuildContext context) {
    final done = challenge.completed;
    final color = done ? AppColors.success : AppColors.primaryBright;
    return InkWell(
      onTap: () => context.go(challenge.route),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(done ? Icons.check_circle : badgeIcon(challenge.icon), color: color, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(challenge.title,
                      style: const TextStyle(color: AppColors.text, fontSize: 13.5, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(challenge.description,
                      style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5, height: 1.4)),
                  const SizedBox(height: 7),
                  ProgressLine(challenge.progress.fraction, color: color),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text('${challenge.progress.current}/${challenge.progress.target}',
                style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }
}

IconData badgeIcon(String name) => switch (name) {
      'rocket_launch' => Icons.rocket_launch,
      'verified_user' => Icons.verified_user,
      'psychology_alt' => Icons.psychology_alt,
      'extension' => Icons.extension,
      'favorite' => Icons.favorite,
      'military_tech' => Icons.military_tech,
      'auto_awesome' => Icons.auto_awesome,
      'alt_route' => Icons.alt_route,
      'stairs' => Icons.stairs,
      'emoji_events' => Icons.emoji_events,
      'record_voice_over' => Icons.record_voice_over,
      'stars' => Icons.stars,
      'trending_up' => Icons.trending_up,
      'description' => Icons.description,
      'chat_bubble' => Icons.chat_bubble,
      'school' => Icons.school,
      'account_balance' => Icons.account_balance,
      'local_fire_department' => Icons.local_fire_department,
      'whatshot' => Icons.whatshot,
      'auto_awesome_motion' => Icons.auto_awesome_motion,
      'workspace_premium' => Icons.workspace_premium,
      'bolt' => Icons.bolt,
      'calendar_month' => Icons.calendar_month,
      'diamond' => Icons.diamond,
      'timer' => Icons.timer,
      'menu_book' => Icons.menu_book,
      'verified' => Icons.verified,
      'bookmark' => Icons.bookmark,
      'handshake' => Icons.handshake,
      'forum' => Icons.forum,
      'share' => Icons.share,
      'star' => Icons.star,
      'collections_bookmark' => Icons.collections_bookmark,
      _ => Icons.emoji_events,
    };

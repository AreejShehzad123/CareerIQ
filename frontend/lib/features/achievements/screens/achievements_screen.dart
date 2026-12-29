import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/animated_counter.dart';
import '../../../shared/widgets/celebration_overlay.dart';
import '../../../shared/widgets/expanded_when.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/gradient_text.dart';
import '../../../shared/widgets/shimmer_box.dart';
import '../achievements_models.dart';
import '../achievements_providers.dart';
import '../widgets/certificates_section.dart';
import '../widgets/progress_cards.dart';

/// Achievements screen (Phase 16).
class AchievementsScreen extends ConsumerStatefulWidget {
  const AchievementsScreen({super.key});

  @override
  ConsumerState<AchievementsScreen> createState() =>
      _AchievementsScreenState();
}

class _AchievementsScreenState extends ConsumerState<AchievementsScreen> {
  late final CelebrationController _celebration;
  bool _firedCelebration = false;

  @override
  void initState() {
    super.initState();
    _celebration = CelebrationController();
  }

  @override
  void dispose() {
    _celebration.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final summary = ref.watch(myAchievementsProvider);
    final leaderboard = ref.watch(leaderboardProvider);

    // Celebrate once, when there is a badge the student has not seen yet
    summary.whenData((s) {
      if (!_firedCelebration && s.newBadges.isNotEmpty) {
        _firedCelebration = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _celebration.celebrate();
        });
      }
    });

    return Stack(
      children: [
        SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 48),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: summary.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: _AchievementsSkeleton(),
            ),
            error: (e, _) => Text(e.toString(),
                style: const TextStyle(color: AppColors.danger)),
            data: (s) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _XpHero(summary: s),
                const SizedBox(height: 24),
                LayoutBuilder(builder: (c, cs) {
                  final wide = cs.maxWidth >= 900;
                  return Flex(
                    direction: wide ? Axis.horizontal : Axis.vertical,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ExpandedWhen(wide: wide, child: StreakCard(streak: s.streak)),
                      SizedBox(width: wide ? 24 : 0, height: wide ? 0 : 18),
                      ExpandedWhen(wide: wide, child: WeeklyCard(weekly: s.weekly)),
                    ],
                  );
                }),
                const SizedBox(height: 28),
                const _SectionTitle('Certificates'),
                const SizedBox(height: 14),
                CertificatesSection(certificates: s.certificates),
                const SizedBox(height: 28),
                LayoutBuilder(builder: (c, cs) {
                  final wide = cs.maxWidth >= 900;
                  return Flex(
                    direction: wide ? Axis.horizontal : Axis.vertical,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ExpandedWhen(
                        wide: wide,
                        flex: 3,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _SectionTitle(
                                'Unlocked (${s.unlocked.length}/${s.totalCount})'),
                            const SizedBox(height: 14),
                            _AchievementGrid(
                              items: s.unlocked,
                              unlocked: true,
                            ),
                            const SizedBox(height: 28),
                            const _SectionTitle('Locked'),
                            const SizedBox(height: 14),
                            _AchievementGrid(
                              items: s.locked,
                              unlocked: false,
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: wide ? 24 : 0, height: wide ? 0 : 24),
                      ExpandedWhen(
                        wide: wide,
                        flex: 2,
                        child: _Leaderboard(asyncList: leaderboard),
                      ),
                    ],
                  );
                }),
              ],
            ),
          ),
        ),
      ),
    ),
        // Confetti overlay on top of everything
        CelebrationOverlay(controller: _celebration),
      ],
    );
  }
}

class _AchievementsSkeleton extends StatelessWidget {
  const _AchievementsSkeleton();
  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ShimmerBox(
            width: double.infinity, height: 180, radius: 22),
        SizedBox(height: 20),
        ShimmerBox(width: 240, height: 24, radius: 6),
        SizedBox(height: 16),
        ShimmerGrid(columns: 3, count: 6, cardHeight: 180),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(
        text,
        style: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: AppColors.text,
          letterSpacing: -0.4,
        ),
      );
}

class _XpHero extends StatelessWidget {
  const _XpHero({required this.summary});
  final AchievementsSummary summary;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        gradient: AppGradients.aurora,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.35),
            blurRadius: 40,
            spreadRadius: -8,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _DotPainter())),
          LayoutBuilder(
            builder: (context, cs) => Row(
              children: [
                // Level badge
                Container(
                  width: 90,
                  height: 90,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                  ),
                  child: Center(
                    child: AnimatedCounter(
                      value: summary.level,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 38,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1,
                      ),
                    ),
                  ),
                )
                    .animate(onPlay: (c) => c.repeat(reverse: true))
                    .scale(
                      begin: const Offset(1, 1),
                      end: const Offset(1.05, 1.05),
                      duration: 2500.ms,
                    ),
                const SizedBox(width: 24),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'LEVEL',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.4,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            AnimatedCounter(
                              value: summary.totalXp,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 42,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -1,
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Padding(
                              padding: EdgeInsets.only(bottom: 8),
                              child: Text(
                                'XP',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: summary.progressPercent),
                          duration: const Duration(milliseconds: 1400),
                          curve: Curves.easeOutCubic,
                          builder: (c, v, _) => Stack(
                            children: [
                              Container(
                                height: 12,
                                color: Colors.white.withValues(alpha: 0.2),
                              ),
                              FractionallySizedBox(
                                widthFactor: v,
                                child: Container(
                                  height: 12,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${summary.xpToNext} XP to Level ${summary.level + 1}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                if (cs.maxWidth >= 420) const SizedBox(width: 20),
                if (cs.maxWidth >= 420) Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(Icons.emoji_events,
                          color: Colors.white, size: 32),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${summary.unlocked.length}/${summary.totalCount}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Text(
                      'badges',
                      style:
                          TextStyle(color: Colors.white70, fontSize: 11),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 600.ms).slideY(begin: 0.1);
  }
}

class _DotPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.08);
    for (double x = 0; x < size.width; x += 20) {
      for (double y = 0; y < size.height; y += 20) {
        canvas.drawCircle(Offset(x, y), 1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _AchievementGrid extends StatelessWidget {
  const _AchievementGrid({required this.items, required this.unlocked});
  final List<Achievement> items;
  final bool unlocked;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const GlassCard(
        padding: EdgeInsets.all(28),
        hoverable: false,
        child: Center(
          child: Text(
            'None yet — keep progressing!',
            style: TextStyle(color: AppColors.textMuted),
          ),
        ),
      );
    }
    return LayoutBuilder(builder: (c, cs) {
      final cols = cs.maxWidth >= 700 ? 3 : 2;
      const gap = 14.0;
      final tileW = (cs.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (int i = 0; i < items.length; i++)
            SizedBox(
              width: tileW,
              child: _BadgeCard(a: items[i], unlocked: unlocked)
                  .animate()
                  .fadeIn(delay: (30 * i).ms, duration: 400.ms)
                  .scale(begin: const Offset(0.9, 0.9)),
            ),
        ],
      );
    });
  }
}

class _BadgeCard extends StatelessWidget {
  const _BadgeCard({required this.a, required this.unlocked});
  final Achievement a;
  final bool unlocked;

  @override
  Widget build(BuildContext context) {
    final rarityColor = _rarityColor(a.rarity);
    final iconData = badgeIcon(a.icon);

    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          const SizedBox(width: double.infinity), // as wide as its column
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              gradient: unlocked
                  ? LinearGradient(colors: [
                      rarityColor,
                      rarityColor.withValues(alpha: 0.6),
                    ])
                  : null,
              color: unlocked ? null : AppColors.surfaceElevated,
              shape: BoxShape.circle,
              border: Border.all(
                color: unlocked ? rarityColor : AppColors.border,
                width: 2,
              ),
              boxShadow: unlocked
                  ? [
                      BoxShadow(
                        color: rarityColor.withValues(alpha: 0.4),
                        blurRadius: 16,
                        spreadRadius: -2,
                      ),
                    ]
                  : null,
            ),
            child: Icon(
              unlocked ? iconData : Icons.lock_outline,
              color: unlocked
                  ? Colors.white
                  : AppColors.textMuted.withValues(alpha: 0.5),
              size: 26,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            a.name,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: unlocked ? AppColors.text : AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            a.description,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              color: unlocked
                  ? AppColors.textMuted
                  : AppColors.textSubtle,
              height: 1.4,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          if (a.progress != null) ...[
            const SizedBox(height: 6),
            Text(
              '${a.progress!.current}/${a.progress!.target}',
              style: const TextStyle(color: AppColors.textMuted, fontSize: 11, fontWeight: FontWeight.w700),
            ),
          ],
          const SizedBox(height: 8),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: unlocked
                  ? rarityColor.withValues(alpha: 0.2)
                  : AppColors.surfaceElevated,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: unlocked ? rarityColor : AppColors.border,
              ),
            ),
            child: Text(
              a.xpLabel ?? '+${a.xp} XP',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: unlocked ? rarityColor : AppColors.textMuted,
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _rarityColor(String rarity) => switch (rarity) {
        'legendary' => const Color(0xFFF59E0B),
        'epic' => AppColors.primaryBright,
        'rare' => AppColors.accentBright,
        _ => AppColors.success,
      };
}

class _Leaderboard extends StatelessWidget {
  const _Leaderboard({required this.asyncList});
  final AsyncValue<List<LeaderboardEntry>> asyncList;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(22),
      hoverable: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              GradientText(
                'Leaderboard',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              SizedBox(width: 8),
              Icon(Icons.leaderboard, color: AppColors.primaryBright, size: 20),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Top 20 users by XP (anonymized)',
            style: TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
          const SizedBox(height: 16),
          asyncList.when(
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(color: AppColors.primaryBright),
              ),
            ),
            error: (e, _) => Text(e.toString(),
                style: const TextStyle(color: AppColors.danger)),
            data: (items) => Column(
              children: [
                for (int i = 0; i < items.length; i++)
                  _lbRow(i + 1, items[i])
                      .animate()
                      .fadeIn(delay: (40 * i).ms, duration: 400.ms),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _lbRow(int rank, LeaderboardEntry e) {
    final medalColor = switch (rank) {
      1 => const Color(0xFFF59E0B),
      2 => const Color(0xFFCBD5E1),
      3 => const Color(0xFFBF7A4F),
      _ => AppColors.textMuted,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: e.isMe ? AppColors.primaryTint : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: e.isMe
              ? Border.all(color: AppColors.primaryBright, width: 1.4)
              : null,
        ),
        child: Row(
          children: [
            SizedBox(
              width: 28,
              child: Text(
                '#$rank',
                style: TextStyle(
                  color: medalColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                gradient: e.isMe ? AppGradients.aurora : null,
                color: e.isMe ? null : AppColors.surfaceElevated,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.border),
              ),
              child: Center(
                child: Text(
                  e.initials,
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                e.isMe ? 'You' : e.displayName,
                style: TextStyle(
                  color: AppColors.text,
                  fontSize: 13,
                  fontWeight:
                      e.isMe ? FontWeight.w800 : FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${e.totalXp} XP',
                  style: const TextStyle(
                    color: AppColors.primaryBright,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'Lv ${e.level}',
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/animated_counter.dart';
import '../../../shared/widgets/expanded_when.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/shimmer_box.dart';
import '../analytics_models.dart';
import '../analytics_providers.dart';

/// Personal Analytics (Phase 18).
class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(analyticsProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 48),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: async.when(
            loading: () => const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ShimmerBox(
                    width: double.infinity, height: 180, radius: 22),
                SizedBox(height: 20),
                ShimmerGrid(columns: 4, count: 4, cardHeight: 140),
                SizedBox(height: 20),
                ShimmerBox(
                    width: double.infinity, height: 280, radius: 20),
              ],
            ),
            error: (e, _) => Text(e.toString(),
                style: const TextStyle(color: AppColors.danger)),
            data: (data) => _Body(data: data),
          ),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.data});
  final AnalyticsData data;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Hero()
            .animate()
            .fadeIn(duration: 600.ms)
            .slideY(begin: 0.1, curve: Curves.easeOut),
        const SizedBox(height: 24),
        _HeadlineGrid(headline: data.headline)
            .animate()
            .fadeIn(delay: 200.ms, duration: 500.ms),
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
                child: _WeeklyChart(data: data.weekly)
                    .animate()
                    .fadeIn(delay: 350.ms, duration: 500.ms),
              ),
              SizedBox(width: wide ? 18 : 0, height: wide ? 0 : 18),
              ExpandedWhen(
                wide: wide,
                flex: 2,
                child: _RadarChart(data: data.radar)
                    .animate()
                    .fadeIn(delay: 450.ms, duration: 500.ms),
              ),
            ],
          );
        }),
        const SizedBox(height: 18),
        _InterviewTrend(data: data.interviewHistory)
            .animate()
            .fadeIn(delay: 550.ms, duration: 500.ms),
        const SizedBox(height: 28),
        const _SectionTitle('Insights for you'),
        const SizedBox(height: 14),
        for (int i = 0; i < data.insights.length; i++)
          _InsightCard(insight: data.insights[i])
              .animate()
              .fadeIn(delay: (650 + i * 80).ms, duration: 500.ms)
              .slideX(begin: 0.1),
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
            letterSpacing: -0.3),
      );
}

class _Hero extends StatelessWidget {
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
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.insights, color: Colors.white, size: 26),
              SizedBox(width: 12),
              Flexible(
                child: Text(
                  'Your Growth Analytics',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 8),
          Text(
            'Trends, patterns and progress — built from your real activity.',
            style: TextStyle(color: Colors.white70, fontSize: 15),
          ),
        ],
      ),
    );
  }
}

class _HeadlineGrid extends StatelessWidget {
  const _HeadlineGrid({required this.headline});
  final HeadlineStats headline;
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (c, cs) {
      final cols = cs.maxWidth >= 900 ? 4 : (cs.maxWidth >= 500 ? 2 : 1);
      const gap = 16.0;
      final tileW = (cs.maxWidth - gap * (cols - 1)) / cols;

      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          SizedBox(
            width: tileW,
            child: _StatTile(
              icon: Icons.quiz_outlined,
              label: 'Assessments',
              value: headline.assessmentsDone,
              suffix: '/3',
              color: AppColors.primaryBright,
            ),
          ),
          SizedBox(
            width: tileW,
            child: _StatTile(
              icon: Icons.auto_awesome_outlined,
              label: 'Top match',
              value: headline.topMatchPercent.round(),
              suffix: '%',
              color: AppColors.accentBright,
            ),
          ),
          SizedBox(
            width: tileW,
            child: _StatTile(
              icon: Icons.record_voice_over_outlined,
              label: 'Interview avg',
              value: headline.interviewAvg.round(),
              suffix: '%',
              color: AppColors.pinkBright,
              trend: headline.interviewTrend,
            ),
          ),
          SizedBox(
            width: tileW,
            child: _StatTile(
              icon: Icons.alt_route_rounded,
              label: 'Roadmap',
              value: headline.roadmapPercent.round(),
              suffix: '%',
              color: AppColors.success,
            ),
          ),
        ],
      );
    });
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    this.suffix = '',
    this.trend = 0,
  });
  final IconData icon;
  final String label;
  final int value;
  final Color color;
  final String suffix;
  final double trend;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
              const Spacer(),
              if (trend != 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: trend > 0
                        ? AppColors.successTint
                        : AppColors.warningTint,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        trend > 0
                            ? Icons.trending_up
                            : Icons.trending_down,
                        size: 10,
                        color: trend > 0
                            ? AppColors.success
                            : AppColors.warning,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '${trend.abs().toStringAsFixed(0)}%',
                        style: TextStyle(
                          color: trend > 0
                              ? AppColors.success
                              : AppColors.warning,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          AnimatedCounter(
            value: value,
            suffix: suffix,
            style: const TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              color: AppColors.text,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style:
                const TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _WeeklyChart extends StatelessWidget {
  const _WeeklyChart({required this.data});
  final List<WeeklyActivity> data;
  @override
  Widget build(BuildContext context) {
    final maxVal = data.isEmpty
        ? 1
        : data.map((d) => d.activity).reduce(math.max).clamp(1, 1000);
    return GlassCard(
      padding: const EdgeInsets.all(22),
      hoverable: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Weekly Activity',
            style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.text,
                letterSpacing: -0.2),
          ),
          const Text(
            'Assessments, interviews, study sessions and roadmap steps',
            style: TextStyle(color: AppColors.textMuted, fontSize: 12.5),
          ),
          const SizedBox(height: 22),
          SizedBox(
            height: 160,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final d in data)
                  Expanded(
                    child: Padding(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 4),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            '${d.activity}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textMuted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: d.activity / maxVal),
                            duration:
                                const Duration(milliseconds: 1200),
                            curve: Curves.easeOutCubic,
                            builder: (c, v, _) => Container(
                              height: 106 * v,
                              decoration: BoxDecoration(
                                gradient: AppGradients.aurora,
                                borderRadius: BorderRadius.circular(6),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.primary
                                        .withValues(alpha: 0.3),
                                    blurRadius: 8,
                                    spreadRadius: -2,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            d.week,
                            style: const TextStyle(
                              fontSize: 10,
                              color: AppColors.textSubtle,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RadarChart extends StatelessWidget {
  const _RadarChart({required this.data});
  final List<RadarPoint> data;
  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(22),
      hoverable: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Skills Radar',
            style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.text,
                letterSpacing: -0.2),
          ),
          const Text(
            'Current skill levels across top categories',
            style: TextStyle(color: AppColors.textMuted, fontSize: 12.5),
          ),
          const SizedBox(height: 16),
          if (data.isEmpty)
            const SizedBox(
              height: 200,
              child: Center(
                child: Text(
                  'Complete the Skills Assessment\nto see your radar.',
                  textAlign: TextAlign.center,
                  style:
                      TextStyle(color: AppColors.textMuted, fontSize: 13),
                ),
              ),
            )
          else
            SizedBox(
              height: 220,
              child: CustomPaint(
                size: const Size.fromHeight(220),
                painter: _RadarPainter(data: data),
              ),
            ),
        ],
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  _RadarPainter({required this.data});
  final List<RadarPoint> data;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final r = size.height / 2 - 30;
    final n = data.length;
    if (n < 3) return;

    // Draw grid rings (4)
    for (int ring = 1; ring <= 4; ring++) {
      final paint = Paint()
        ..color = const Color(0x1AFFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
      final path = Path();
      for (int i = 0; i < n; i++) {
        final angle = (2 * math.pi * i / n) - math.pi / 2;
        final rr = r * (ring / 4);
        final x = cx + math.cos(angle) * rr;
        final y = cy + math.sin(angle) * rr;
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      path.close();
      canvas.drawPath(path, paint);
    }

    // Draw axes
    for (int i = 0; i < n; i++) {
      final angle = (2 * math.pi * i / n) - math.pi / 2;
      final x = cx + math.cos(angle) * r;
      final y = cy + math.sin(angle) * r;
      canvas.drawLine(
        Offset(cx, cy),
        Offset(x, y),
        Paint()
          ..color = const Color(0x14FFFFFF)
          ..strokeWidth = 1,
      );
    }

    // Draw data polygon
    final dataPath = Path();
    for (int i = 0; i < n; i++) {
      final angle = (2 * math.pi * i / n) - math.pi / 2;
      final frac = (data[i].value / data[i].max).clamp(0.0, 1.0);
      final x = cx + math.cos(angle) * r * frac;
      final y = cy + math.sin(angle) * r * frac;
      if (i == 0) {
        dataPath.moveTo(x, y);
      } else {
        dataPath.lineTo(x, y);
      }
    }
    dataPath.close();
    canvas.drawPath(
      dataPath,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0x668B5CF6), Color(0x4422D3EE)],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      dataPath,
      Paint()
        ..color = const Color(0xFFA78BFA)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    // Draw labels
    for (int i = 0; i < n; i++) {
      final angle = (2 * math.pi * i / n) - math.pi / 2;
      final lx = cx + math.cos(angle) * (r + 16);
      final ly = cy + math.sin(angle) * (r + 16);
      final tp = TextPainter(
        text: TextSpan(
          text: data[i].label.length > 11
              ? '${data[i].label.substring(0, 10)}…'
              : data[i].label,
          style: const TextStyle(
            color: Color(0xFFCBD5E1),
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
      );
      tp.layout();
      tp.paint(canvas, Offset(lx - tp.width / 2, ly - tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _RadarPainter oldDelegate) =>
      oldDelegate.data != data;
}

class _InterviewTrend extends StatelessWidget {
  const _InterviewTrend({required this.data});
  final List<InterviewHistoryPoint> data;
  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(22),
      hoverable: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Interview Score Trend',
            style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.text,
                letterSpacing: -0.2),
          ),
          const Text(
            'Chronological score across all completed sessions',
            style: TextStyle(color: AppColors.textMuted, fontSize: 12.5),
          ),
          const SizedBox(height: 18),
          if (data.length < 2)
            const SizedBox(
              height: 100,
              child: Center(
                child: Text(
                  'Complete at least 2 mock interviews to see a trend.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                ),
              ),
            )
          else
            SizedBox(
              height: 140,
              child: CustomPaint(
                size: const Size.fromHeight(140),
                painter: _SparklinePainter(
                    scores: data.map((d) => d.score).toList()),
              ),
            ),
        ],
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  _SparklinePainter({required this.scores});
  final List<double> scores;

  @override
  void paint(Canvas canvas, Size size) {
    if (scores.length < 2) return;
    final w = size.width;
    final h = size.height;
    const minVal = 0.0;
    const maxVal = 100.0;

    final step = w / (scores.length - 1);
    final fill = Path();
    final line = Path();
    for (int i = 0; i < scores.length; i++) {
      final x = i * step;
      final frac = (scores[i] - minVal) / (maxVal - minVal);
      final y = h - frac * h;
      if (i == 0) {
        fill.moveTo(x, h);
        fill.lineTo(x, y);
        line.moveTo(x, y);
      } else {
        fill.lineTo(x, y);
        line.lineTo(x, y);
      }
    }
    fill.lineTo(w, h);
    fill.close();

    canvas.drawPath(
      fill,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x668B5CF6), Color(0x0022D3EE)],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    canvas.drawPath(
      line,
      Paint()
        ..shader = const LinearGradient(colors: [
          Color(0xFFA78BFA),
          Color(0xFF22D3EE),
        ]).createShader(Rect.fromLTWH(0, 0, w, h))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );

    // Draw points
    for (int i = 0; i < scores.length; i++) {
      final x = i * step;
      final frac = (scores[i] - minVal) / (maxVal - minVal);
      final y = h - frac * h;
      canvas.drawCircle(
        Offset(x, y),
        4,
        Paint()..color = const Color(0xFFA78BFA),
      );
      canvas.drawCircle(
        Offset(x, y),
        2.5,
        Paint()..color = Colors.white,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) =>
      oldDelegate.scores != scores;
}

class _InsightCard extends StatelessWidget {
  const _InsightCard({required this.insight});
  final Insight insight;

  @override
  Widget build(BuildContext context) {
    final color = switch (insight.color) {
      'success' => AppColors.success,
      'warning' => AppColors.warning,
      'accent' => AppColors.accentBright,
      _ => AppColors.primaryBright,
    };
    final iconData = switch (insight.icon) {
      'trending_up' => Icons.trending_up,
      'trending_down' => Icons.trending_down,
      'lightbulb' => Icons.lightbulb_outline,
      'verified' => Icons.verified_outlined,
      'alt_route' => Icons.alt_route_rounded,
      'school' => Icons.school_outlined,
      _ => Icons.insights,
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassCard(
        padding: const EdgeInsets.all(18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(iconData, color: color, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    insight.title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.text,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    insight.text,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textBody,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/expanded_when.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/gradient_text.dart';
import '../../../shared/widgets/shimmer_box.dart';
import '../../../shared/widgets/tilt_card.dart';
import '../insights_models.dart';
import '../insights_providers.dart';

/// Market Insights (Phase 13) — career salary ranges, demand, growth.
class MarketInsightsScreen extends ConsumerWidget {
  const MarketInsightsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listAsync = ref.watch(insightsListProvider);
    final topGrowing = ref.watch(topGrowingProvider);
    final topPaying = ref.watch(topPayingProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 48),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Hero(),
              const SizedBox(height: 28),
              LayoutBuilder(builder: (c, cs) {
                final wide = cs.maxWidth >= 900;
                return Flex(
                  direction: wide ? Axis.horizontal : Axis.vertical,
                  children: [
                    ExpandedWhen(
                      wide: wide,
                      flex: 1,
                      child: _TopList(
                        title: '🔥 Fastest Growing',
                        subtitle: 'YoY demand increase',
                        asyncList: topGrowing,
                        gradient: AppGradients.aurora,
                        showGrowth: true,
                      ),
                    ),
                    SizedBox(
                        width: wide ? 18 : 0, height: wide ? 0 : 18),
                    ExpandedWhen(
                      wide: wide,
                      flex: 1,
                      child: _TopList(
                        title: '💰 Highest Paying',
                        subtitle: 'Senior salary (PKR/month)',
                        asyncList: topPaying,
                        gradient: const LinearGradient(colors: [
                          AppColors.accent,
                          AppColors.accentDeep
                        ]),
                      ),
                    ),
                  ],
                );
              }),
              const SizedBox(height: 28),
              const Text(
                'All Career Insights',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.text,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 16),
              listAsync.when(
                loading: () => const ShimmerGrid(
                    columns: 2, count: 4, cardHeight: 300),
                error: (e, _) => Text(e.toString(),
                    style: const TextStyle(color: AppColors.danger)),
                data: (items) => _AllGrid(items: items),
              ),
            ],
          ),
        ),
      ),
    );
  }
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
              Icon(Icons.trending_up, color: Colors.white, size: 26),
              SizedBox(width: 12),
              Flexible(
                child: Text(
                  'Career Market Insights',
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
            'Estimated salary ranges, demand, growth and employers for 10 careers in Pakistan. These are fixed project figures, not live data, so check current job ads too.',
            style: TextStyle(color: Colors.white70, fontSize: 15),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 600.ms).slideY(begin: 0.1);
  }
}

class _TopList extends StatelessWidget {
  const _TopList({
    required this.title,
    required this.subtitle,
    required this.asyncList,
    required this.gradient,
    this.showGrowth = false,
  });
  final String title;
  final String subtitle;
  final AsyncValue<List<MarketInsight>> asyncList;
  final Gradient gradient;
  final bool showGrowth;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.text,
                letterSpacing: -0.3),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(
                color: AppColors.textMuted, fontSize: 12.5),
          ),
          const SizedBox(height: 16),
          asyncList.when(
            loading: () => const SizedBox(
              height: 200,
              child: Center(
                  child: CircularProgressIndicator(
                      color: AppColors.primaryBright)),
            ),
            error: (e, _) => Text(e.toString(),
                style: const TextStyle(color: AppColors.danger)),
            data: (items) => Column(
              children: [
                for (int i = 0; i < items.length; i++)
                  _rankRow(i + 1, items[i], gradient),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _rankRow(int rank, MarketInsight m, Gradient gradient) {
    final value = showGrowth
        ? '+${m.growthPercent}%'
        : 'PKR ${_fmt(m.seniorSalaryPkr)}';
    final maxValue = showGrowth ? 50 : 700000;
    final actualVal = showGrowth ? m.growthPercent : m.seniorSalaryPkr;
    final barFrac = (actualVal / maxValue).clamp(0.0, 1.0);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              gradient: gradient,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                '$rank',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        m.careerTitle,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.text,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      value,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryBright,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: barFrac),
                    duration: const Duration(milliseconds: 1200),
                    curve: Curves.easeOutCubic,
                    builder: (c, v, _) => LinearProgressIndicator(
                      value: v,
                      minHeight: 5,
                      backgroundColor: AppColors.surfaceElevated,
                      valueColor:
                          const AlwaysStoppedAnimation(AppColors.primaryBright),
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

  String _fmt(int v) {
    if (v >= 100000) return '${(v / 1000).round()}k';
    if (v >= 1000) return '${(v / 1000).toStringAsFixed(1)}k';
    return v.toString();
  }
}

class _AllGrid extends StatelessWidget {
  const _AllGrid({required this.items});
  final List<MarketInsight> items;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (c, cs) {
      final cols = cs.maxWidth >= 900 ? 2 : 1;
      const gap = 18.0;
      final tileW = (cs.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (int i = 0; i < items.length; i++)
            SizedBox(
                width: tileW,
                child: TiltCard(
                  maxTilt: 5,
                  child: _InsightCard(m: items[i]),
                )
                    .animate()
                    .fadeIn(delay: (50 * i).ms)
                    .slideY(begin: 0.1)),
        ],
      );
    });
  }
}

class _InsightCard extends StatelessWidget {
  const _InsightCard({required this.m});
  final MarketInsight m;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  m.careerTitle,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.text,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: _demandColor(m.demandLevel).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  m.demandLabel,
                  style: TextStyle(
                    color: _demandColor(m.demandLevel),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GradientText(
                      '+${m.growthPercent}%',
                      style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'YoY growth',
                      style:
                          TextStyle(color: AppColors.textMuted, fontSize: 12),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.work_outline,
                        size: 14, color: AppColors.textMuted),
                    const SizedBox(width: 4),
                    Text(
                      '${_fmt(m.jobOpenings12m)} openings',
                      style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _salaryRow('Entry-level',
              'PKR ${_fmt(m.entrySalaryPkr)}/mo', AppColors.success),
          const SizedBox(height: 6),
          _salaryRow('Mid-level',
              'PKR ${_fmt(m.midSalaryPkr)}/mo', AppColors.accent),
          const SizedBox(height: 6),
          _salaryRow('Senior',
              'PKR ${_fmt(m.seniorSalaryPkr)}/mo', AppColors.primaryBright),
          if (m.remoteFriendly) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.public,
                    size: 14, color: AppColors.accentBright),
                const SizedBox(width: 6),
                Text(
                  'Abroad: \$${_fmt(m.entrySalaryAbroadUsd)}-${_fmt(m.seniorSalaryAbroadUsd)}/yr',
                  style: const TextStyle(
                    color: AppColors.accentBright,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          const Text('In-demand skills',
              style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final s in m.inDemandSkills.take(6))
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    gradient: AppGradients.cardGlow,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.primaryTint),
                  ),
                  child: Text(
                    s,
                    style: const TextStyle(
                        color: AppColors.text,
                        fontSize: 11,
                        fontWeight: FontWeight.w600),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            m.outlookSummary,
            style: const TextStyle(
                color: AppColors.textBody, fontSize: 12.5, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _salaryRow(String label, String value, Color color) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 10),
        Text(
          label,
          style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
        ),
        const Spacer(),
        Text(
          value,
          style: const TextStyle(
            color: AppColors.text,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Color _demandColor(String level) => switch (level) {
        'very_high' => AppColors.success,
        'high' => AppColors.accentBright,
        'medium' => AppColors.warning,
        _ => AppColors.textMuted,
      };

  String _fmt(int v) {
    if (v >= 100000) return '${(v / 1000).round()}k';
    if (v >= 1000) return '${(v / 1000).toStringAsFixed(1)}k';
    return v.toString();
  }
}

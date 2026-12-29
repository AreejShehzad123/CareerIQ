import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/app_card.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../roadmap_models.dart';
import '../roadmap_providers.dart';

class GapDetailScreen extends ConsumerWidget {
  const GapDetailScreen({super.key, required this.slug});
  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(gapAnalysisProvider(slug));
    return async.when(
      data: (gap) => _Body(gap: gap),
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorState(
        message: e is ApiException ? e.message : e.toString(),
        onRetry: () => ref.invalidate(gapAnalysisProvider(slug)),
      ),
    );
  }
}

class _Body extends ConsumerStatefulWidget {
  const _Body({required this.gap});
  final GapAnalysis gap;

  @override
  ConsumerState<_Body> createState() => _BodyState();
}

class _BodyState extends ConsumerState<_Body> {
  bool _generating = false;

  Future<void> _generate() async {
    if (_generating) return;
    setState(() => _generating = true);
    try {
      await ref.read(roadmapsRepositoryProvider).generate(widget.gap.careerSlug);
      ref.invalidate(roadmapProvider(widget.gap.careerSlug));
      ref.invalidate(myRoadmapsProvider);
      if (mounted) {
        context.go('/roadmap/${widget.gap.careerSlug}');
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final gap = widget.gap;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OutlinedButton.icon(
                onPressed: () => context.go('/gaps'),
                icon: const Icon(Icons.arrow_back, size: 16),
                label: const Text('Pick a different career'),
              ),
              const SizedBox(height: 12),
              _Hero(gap: gap),
              const SizedBox(height: 18),
              if (!gap.hasSkillsAssessment) _NoSkillsCard(),
              if (gap.hasSkillsAssessment) ...[
                _SummaryCard(gap: gap),
                const SizedBox(height: 14),
                _GapList(items: gap.items),
                const SizedBox(height: 18),
                Center(
                  child: FilledButton.icon(
                    onPressed: _generating ? null : _generate,
                    icon: _generating
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2),
                          )
                        : const Icon(Icons.alt_route_rounded),
                    label: Text(_generating ? 'Generating...' : 'Generate my learning roadmap'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.gap});
  final GapAnalysis gap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Skill gap analysis',
              style: TextStyle(color: Colors.white70, fontSize: 12, letterSpacing: 0.6)),
          const SizedBox(height: 4),
          Text(gap.careerTitle,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3)),
          Text(gap.careerField,
              style: const TextStyle(color: Colors.white70, fontSize: 13)),
        ],
      ),
    );
  }
}

class _NoSkillsCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Take the skills assessment first',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 4),
          const Text(
              'A gap analysis compares your rated skills to what the career needs. Rate your skills to see where you stand.',
              style: TextStyle(color: AppColors.textMuted)),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => GoRouter.of(context).go('/skills'),
            child: const Text('Open the skills assessment'),
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.gap});
  final GapAnalysis gap;

  @override
  Widget build(BuildContext context) {
    final coverage = gap.overallCoverage;
    final met = gap.items.where((i) => i.gap == 0).length;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Overall coverage',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 8),
          Row(
            children: [
              Text('${coverage.toStringAsFixed(0)}%',
                  style: const TextStyle(
                      fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
              const SizedBox(width: 10),
              Expanded(
                child: Text('You already meet $met of ${gap.items.length} required skills.',
                    style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: (coverage / 100).clamp(0, 1).toDouble(),
              minHeight: 10,
              backgroundColor: AppColors.surfaceElevated,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _GapList extends StatelessWidget {
  const _GapList({required this.items});
  final List<GapItem> items;
  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Text('By skill',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          ),
          for (int i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.divider),
            _GapRow(item: items[i]),
          ],
        ],
      ),
    );
  }
}

class _GapRow extends StatelessWidget {
  const _GapRow({required this.item});
  final GapItem item;
  @override
  Widget build(BuildContext context) {
    final (bg, fg) = _priorityColors(item.priority);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                Text('You ${item.userLevel}/5 · needed ${item.requiredLevel}/5',
                    style: const TextStyle(color: AppColors.textSubtle, fontSize: 12.5)),
              ],
            ),
          ),
          Pill(item.priority, background: bg, foreground: fg),
          const SizedBox(width: 10),
          SizedBox(
            width: 70,
            child: Text(
              item.gap == 0 ? 'Covered' : '+${item.gap}',
              textAlign: TextAlign.right,
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: item.gap == 0 ? AppColors.success : AppColors.primaryBright),
            ),
          ),
        ],
      ),
    );
  }

  static (Color, Color) _priorityColors(String priority) {
    switch (priority) {
      case 'high':
        return (AppColors.dangerTint, AppColors.danger);
      case 'medium':
        return (AppColors.warningTint, AppColors.warning);
      default:
        return (AppColors.successTint, AppColors.success);
    }
  }
}

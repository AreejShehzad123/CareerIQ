import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/app_card.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../career_choices.dart';
import '../recommendation_models.dart';
import '../recommendation_providers.dart';

/// Replaces the Phase 1 catalog browser once the user has completed any assessment.
/// If no assessments are done yet, a friendly empty state points at them.
class RecommendationsScreen extends ConsumerWidget {
  const RecommendationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(recommendationsProvider);
    return async.when(
      data: (data) => _Body(data: data),
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorState(
        message: e is ApiException ? e.message : e.toString(),
        onRetry: () => ref.invalidate(recommendationsProvider),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.data});
  final RecommendationsResponse data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (data.needsAssessments) {
      return _EmptyState(message: data.message);
    }

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(recommendationsProvider),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _HeaderCard(data: data),
                const SizedBox(height: 12),
                const Text(
                  'We may use your saved careers, without your name or email, to improve '
                  "CareerIQ's recommendations in future. Saving is optional, and you can "
                  'unsave at any time.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, height: 1.4),
                ),
                const SizedBox(height: 18),
                for (int i = 0; i < data.items.length; i++)
                  _MatchCard(rank: i + 1, match: data.items[i]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.data});
  final RecommendationsResponse data;

  @override
  Widget build(BuildContext context) {
    final componentsLabel = data.componentsUsed.isEmpty
        ? 'No components yet.'
        : data.componentsUsed.map(_prettyComponent).join(' · ');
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
          Text('Your career matches',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: Colors.white, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(
            '${data.total} careers ranked, scored with: $componentsLabel',
            style: const TextStyle(color: Colors.white70, fontSize: 13.5),
          ),
          const SizedBox(height: 10),
          const Text(
            'Every score has an explanation below. Complete more assessments to make your matches more complete.',
            style: TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.4),
          ),
        ],
      ),
    );
  }

  static String _prettyComponent(String key) {
    switch (key) {
      case 'skills':
        return 'Skills';
      case 'personality':
        return 'Personality';
      case 'interests':
        return 'Interests';
      case 'interview':
        return 'Interview';
      default:
        return key;
    }
  }
}

class _MatchCard extends StatelessWidget {
  const _MatchCard({required this.rank, required this.match});
  final int rank;
  final CareerMatch match;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.primaryTint,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text('#$rank',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, color: AppColors.primaryBright)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(match.title,
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      Text(match.field,
                          style: const TextStyle(color: AppColors.textSubtle, fontSize: 12.5)),
                    ],
                  ),
                ),
                _ScoreBadge(score: match.overall, label: match.label),
              ],
            ),
            const SizedBox(height: 12),
            if (match.description.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(match.description,
                    style: const TextStyle(
                        color: AppColors.textBody, fontSize: 13.5, height: 1.4)),
              ),
            _ComponentBars(match: match),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 10,
                runSpacing: 8,
                children: [
                  SaveCareerButton(slug: match.slug),
                  OutlinedButton.icon(
                    onPressed: () => context.go('/careers/${match.slug}'),
                    icon: const Icon(Icons.info_outline, size: 16),
                    label: const Text('Why this match?'),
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

class _ScoreBadge extends StatelessWidget {
  const _ScoreBadge({required this.score, required this.label});
  final double score;
  final String label;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = _band(score);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
          child: Text('${score.toStringAsFixed(0)}% match',
              style: TextStyle(fontWeight: FontWeight.w800, color: fg)),
        ),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSubtle)),
      ],
    );
  }

  static (Color, Color) _band(double score) {
    if (score >= 80) return (AppColors.successTint, AppColors.success);
    if (score >= 65) return (AppColors.primaryTint, AppColors.primaryBright);
    if (score >= 50) return (AppColors.warningTint, AppColors.warning);
    return (AppColors.surfaceElevated, AppColors.textSubtle);
  }
}

class _ComponentBars extends StatelessWidget {
  const _ComponentBars({required this.match});
  final CareerMatch match;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    void add(String label, double? value, double? weight) {
      if (value == null) return;
      rows.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              SizedBox(
                width: 100,
                child: Text(label,
                    style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
              ),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: (value / 100).clamp(0, 1).toDouble(),
                    minHeight: 8,
                    backgroundColor: AppColors.surfaceElevated,
                    color: AppColors.primary,
                  ),
                ),
              ),
              SizedBox(
                width: 76,
                child: Text(
                  '${value.toStringAsFixed(0)}%${weight != null ? ' · w${weight.toStringAsFixed(0)}' : ''}',
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      );
    }

    add('Skills', match.components.skills, match.normalisedWeights['skills']);
    add('Personality', match.components.personality, match.normalisedWeights['personality']);
    add('Interests', match.components.interests, match.normalisedWeights['interests']);
    add('Interview', match.components.interview, match.normalisedWeights['interview']);
    return Column(children: rows);
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({this.message});
  final String? message;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: AppCard(
            padding: const EdgeInsets.all(28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.auto_awesome, size: 36, color: AppColors.primary),
                const SizedBox(height: 12),
                const Text('No matches yet',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(
                  message ?? 'Complete at least one assessment to see your career matches.',
                  style: const TextStyle(color: AppColors.textMuted),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    FilledButton.icon(
                      onPressed: () => GoRouter.of(context).go('/personality'),
                      icon: const Icon(Icons.person_outline, size: 18),
                      label: const Text('Personality'),
                    ),
                    FilledButton.icon(
                      onPressed: () => GoRouter.of(context).go('/skills'),
                      icon: const Icon(Icons.star_outline_rounded, size: 18),
                      label: const Text('Skills'),
                    ),
                    FilledButton.icon(
                      onPressed: () => GoRouter.of(context).go('/interests'),
                      icon: const Icon(Icons.favorite_border, size: 18),
                      label: const Text('Interests'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

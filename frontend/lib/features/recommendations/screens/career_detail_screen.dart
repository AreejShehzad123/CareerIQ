import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/app_card.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../career_choices.dart';
import '../recommendation_models.dart';
import '../recommendation_providers.dart';

/// Explains why a particular career got the score it got.
/// The user reaches this from "Why this match?" on a recommendations card.
class CareerDetailScreen extends ConsumerWidget {
  const CareerDetailScreen({super.key, required this.slug});
  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(recommendationDetailProvider(slug));
    return async.when(
      data: (match) => _Body(match: match),
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorState(
        message: e is ApiException ? e.message : e.toString(),
        onRetry: () => ref.invalidate(recommendationDetailProvider(slug)),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.match});
  final CareerMatch match;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => context.go('/careers'),
                    icon: const Icon(Icons.arrow_back, size: 16),
                    label: const Text('Back to matches'),
                  ),
                  SaveCareerButton(slug: match.slug),
                ],
              ),
              const SizedBox(height: 12),
              _Hero(match: match),
              const SizedBox(height: 18),
              _ExplanationCard(match: match),
              const SizedBox(height: 14),
              _SkillsBreakdown(match: match),
              const SizedBox(height: 14),
              _PersonalityBreakdown(match: match),
              const SizedBox(height: 14),
              _InterestsBreakdown(match: match),
              const SizedBox(height: 14),
              _InterviewBreakdown(match: match),
              const SizedBox(height: 14),
              if (match.sectors.isNotEmpty) _SectorsCard(match: match),
            ],
          ),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.match});
  final CareerMatch match;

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
          Text(match.title,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3)),
          const SizedBox(height: 4),
          Text(match.field,
              style: const TextStyle(color: Colors.white70, fontSize: 13)),
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text('${match.overall.toStringAsFixed(0)}% match',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, color: AppColors.primaryDark)),
              ),
              const SizedBox(width: 10),
              Text(match.label,
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w700)),
            ],
          ),
          if (match.description.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(match.description,
                style: const TextStyle(color: Colors.white, height: 1.4)),
          ],
        ],
      ),
    );
  }
}

class _ExplanationCard extends StatelessWidget {
  const _ExplanationCard({required this.match});
  final CareerMatch match;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    void add(String label, double? value, double? weight) {
      if (value == null) return;
      rows.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            SizedBox(
              width: 110,
              child: Text(label,
                  style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
            ),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: (value / 100).clamp(0, 1).toDouble(),
                  minHeight: 10,
                  backgroundColor: AppColors.surfaceElevated,
                  color: AppColors.primary,
                ),
              ),
            ),
            SizedBox(
              width: 100,
              child: Text(
                '${value.toStringAsFixed(0)}%${weight != null ? ' · w${weight.toStringAsFixed(0)}' : ''}',
                textAlign: TextAlign.right,
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ));
    }

    add('Skills', match.components.skills, match.normalisedWeights['skills']);
    add('Personality', match.components.personality, match.normalisedWeights['personality']);
    add('Interests', match.components.interests, match.normalisedWeights['interests']);
    add('Interview', match.components.interview, match.normalisedWeights['interview']);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Score breakdown',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 4),
          const Text(
            'Each component contributes a weighted share. "w" shows the renormalised weight after missing components are dropped.',
            style: TextStyle(fontSize: 12.5, color: AppColors.textMuted, height: 1.4),
          ),
          const SizedBox(height: 12),
          ...rows,
        ],
      ),
    );
  }
}

class _SkillsBreakdown extends StatelessWidget {
  const _SkillsBreakdown({required this.match});
  final CareerMatch match;

  @override
  Widget build(BuildContext context) {
    final sk = match.details['skills']?.data;
    if (sk == null) return const SizedBox.shrink();
    final matchedCount = (sk['matched_count'] as num?)?.toInt() ?? 0;
    final requiredCount = (sk['required_count'] as num?)?.toInt() ?? 0;
    final topMatches = (sk['top_matches'] as List? ?? []).map((e) => e.toString()).toList();
    final gaps = (sk['top_gaps'] as List? ?? [])
        .whereType<Map>()
        .map((e) => e.cast<String, dynamic>())
        .toList();

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Skills explanation',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 4),
          Text('You meet or exceed $matchedCount of $requiredCount required skills.',
              style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
          if (topMatches.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text('Covered',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final s in topMatches)
                  Pill(
                    s.replaceAll('_', ' '),
                    background: AppColors.successTint,
                    foreground: AppColors.success,
                  ),
              ],
            ),
          ],
          if (gaps.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text('Gaps to close',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: 4),
            for (final g in gaps)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    const Icon(Icons.arrow_upward_rounded,
                        size: 14, color: AppColors.warning),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${g['skill_id'].toString().replaceAll('_', ' ')}: '
                        'you ${g['user_level']}/5, required ${g['required_level']}/5',
                        style: const TextStyle(fontSize: 13, color: AppColors.textBody),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _PersonalityBreakdown extends StatelessWidget {
  const _PersonalityBreakdown({required this.match});
  final CareerMatch match;

  @override
  Widget build(BuildContext context) {
    final p = match.details['personality']?.data;
    if (p == null) return const SizedBox.shrink();
    final userType = (p['user_type'] ?? '').toString();
    final bestMatch = (p['best_matching_type'] ?? '').toString();
    final shared = (p['shared_letters'] as num?)?.toInt() ?? 0;
    final fits = (p['career_fit'] as List? ?? []).map((e) => e.toString()).toList();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Personality fit',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 6),
          Text(
            'Your type is $userType. The best-matching recommended type for this career is $bestMatch '
            '(shares $shared of 4 letters).',
            style: const TextStyle(fontSize: 13, color: AppColors.textBody),
          ),
          if (fits.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text('Recommended types',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final t in fits) Pill(t)],
            ),
          ],
        ],
      ),
    );
  }
}

class _InterviewBreakdown extends StatelessWidget {
  const _InterviewBreakdown({required this.match});
  final CareerMatch match;

  @override
  Widget build(BuildContext context) {
    final i = match.details['interview']?.data;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Mock interview',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 6),
          Text(
            i == null
                ? 'Not counted yet. Finish a mock interview and it adds 10 points to this score.'
                : 'Your last interviews average ${i['user_score']}%. '
                    'This career asks for about ${i['needed_score']}%.',
            style: const TextStyle(fontSize: 13, color: AppColors.textBody),
          ),
        ],
      ),
    );
  }
}

class _InterestsBreakdown extends StatelessWidget {
  const _InterestsBreakdown({required this.match});
  final CareerMatch match;

  @override
  Widget build(BuildContext context) {
    final i = match.details['interests']?.data;
    if (i == null) return const SizedBox.shrink();
    final code = (i['career_code'] ?? '').toString();
    final scores = (i['user_scores'] as Map? ?? {}).cast<String, dynamic>();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Interests alignment',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 6),
          Text(
            'This career leans toward "$code" (RIASEC). Your matching scores:',
            style: const TextStyle(fontSize: 13, color: AppColors.textBody),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entry in scores.entries)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.primaryTint,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text('${entry.key}: ${entry.value}%',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryBright,
                          fontSize: 12.5)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectorsCard extends StatelessWidget {
  const _SectorsCard({required this.match});
  final CareerMatch match;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Where people do this work',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [for (final s in match.sectors) Pill(s)],
          ),
        ],
      ),
    );
  }
}

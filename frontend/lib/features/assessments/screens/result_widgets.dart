import 'package:flutter/material.dart';

import '../../../core/layout/app_card.dart';
import '../../../core/theme/app_theme.dart';

/// Human-readable blurbs for each MBTI letter; shown next to the 4-letter type.
const _mbtiBlurbs = {
  'E': 'Extraversion — energised by people and the outside world.',
  'I': 'Introversion — energised by reflection and a quieter inner world.',
  'S': 'Sensing — focus on concrete details and present reality.',
  'N': 'Intuition — focus on patterns, meaning and possibilities.',
  'T': 'Thinking — decide by logic and consistent principles.',
  'F': 'Feeling — decide by values and the impact on people.',
  'J': 'Judging — prefer planning, structure and closure.',
  'P': 'Perceiving — prefer flexibility, options and new information.',
};

class PersonalityResult extends StatelessWidget {
  const PersonalityResult({super.key, required this.result, required this.onRetake});
  final Map<String, dynamic> result;
  final VoidCallback onRetake;

  @override
  Widget build(BuildContext context) {
    final type = (result['type'] ?? '').toString();
    final dimensions = (result['dimensions'] as List? ?? []);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Your personality type',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.primary, AppColors.primaryDark],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Text(type,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 42,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2)),
              const SizedBox(width: 20),
              const Expanded(
                child: Text(
                  'MBTI-inspired result. Use it as one lens on your preferences — not a label that fixes you in place.',
                  style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('By dimension',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 10),
              for (int i = 0; i < dimensions.length; i++) ...[
                if (i > 0) const Divider(height: 24, color: AppColors.divider),
                _DimensionRow(data: (dimensions[i] as Map).cast<String, dynamic>()),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('What this means', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 10),
              for (final letter in type.split(''))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: AppColors.primaryTint,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        alignment: Alignment.center,
                        child: Text(letter,
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, color: AppColors.primaryBright)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(_mbtiBlurbs[letter] ?? '',
                            style: const TextStyle(fontSize: 13, color: AppColors.textBody, height: 1.4)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          OutlinedButton.icon(
            onPressed: onRetake,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Retake assessment'),
          ),
        ]),
      ],
    );
  }
}

class _DimensionRow extends StatelessWidget {
  const _DimensionRow({required this.data});
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final dim = (data['dimension'] ?? '').toString(); // e.g. "EI"
    final winner = (data['winner'] ?? '').toString(); // e.g. "E"
    final strength = (data['strength'] as num?)?.toInt() ?? 50;
    final poleA = dim.isNotEmpty ? dim[0] : '?';
    final poleB = dim.length > 1 ? dim[1] : '?';
    final winnerIsA = winner == poleA;
    return Row(
      children: [
        SizedBox(
          width: 32,
          child: Text(poleA,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: winnerIsA ? AppColors.primaryBright : AppColors.textSubtle)),
        ),
        Expanded(
          child: Stack(
            alignment: Alignment.center,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: winnerIsA ? 1.0 - (strength / 100) : (strength / 100),
                  minHeight: 10,
                  backgroundColor: AppColors.primaryTint,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          width: 32,
          child: Text(poleB,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: !winnerIsA ? AppColors.primaryBright : AppColors.textSubtle)),
        ),
        const SizedBox(width: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
              color: AppColors.primaryTint, borderRadius: BorderRadius.circular(99)),
          child: Text('$strength%',
              style: const TextStyle(
                  fontWeight: FontWeight.w800, color: AppColors.primaryBright, fontSize: 12)),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Skills result
// -----------------------------------------------------------------------------

class SkillsResult extends StatelessWidget {
  const SkillsResult({super.key, required this.result, required this.onRetake});
  final Map<String, dynamic> result;
  final VoidCallback onRetake;

  @override
  Widget build(BuildContext context) {
    final averages = (result['averages'] as Map? ?? {}).cast<String, dynamic>();
    final strengths = (result['strengths'] as List? ?? []);
    final gaps = (result['gaps'] as List? ?? []);
    final techAvg = (averages['technical'] as num?)?.toDouble() ?? 0.0;
    final softAvg = (averages['soft'] as num?)?.toDouble() ?? 0.0;
    final ratedCount = (result['rated_count'] as num?)?.toInt() ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Your skills profile',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text('Based on $ratedCount skills you rated.',
            style: const TextStyle(color: AppColors.textMuted)),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: _AvgTile(label: 'Technical', value: techAvg)),
            const SizedBox(width: 12),
            Expanded(child: _AvgTile(label: 'Soft', value: softAvg)),
          ],
        ),
        const SizedBox(height: 16),
        _SkillList(title: 'Your strengths', items: strengths, positive: true),
        const SizedBox(height: 12),
        _SkillList(title: 'Where to grow', items: gaps, positive: false),
        const SizedBox(height: 16),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          OutlinedButton.icon(
            onPressed: onRetake,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Retake assessment'),
          ),
        ]),
      ],
    );
  }
}

class _AvgTile extends StatelessWidget {
  const _AvgTile({required this.label, required this.value});
  final String label;
  final double value;
  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(),
              style: const TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSubtle)),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(value.toStringAsFixed(1),
                  style: const TextStyle(
                      fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
              const SizedBox(width: 4),
              const Padding(
                padding: EdgeInsets.only(bottom: 6),
                child: Text(' / 5',
                    style: TextStyle(color: AppColors.textSubtle, fontSize: 13)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: (value / 5).clamp(0, 1).toDouble(),
              minHeight: 8,
              backgroundColor: AppColors.primaryTint,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _SkillList extends StatelessWidget {
  const _SkillList({required this.title, required this.items, required this.positive});
  final String title;
  final List<dynamic> items;
  final bool positive;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            const SizedBox(height: 8),
            Text(
              positive
                  ? 'Rate a few more skills at 4 or 5 stars to see your strengths here.'
                  : 'Nothing to flag — rated skills are mostly in good shape.',
              style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
            ),
          ],
        ),
      );
    }
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          ),
          for (int i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.divider),
            _SkillTile(item: (items[i] as Map).cast<String, dynamic>(), positive: positive),
          ],
        ],
      ),
    );
  }
}

class _SkillTile extends StatelessWidget {
  const _SkillTile({required this.item, required this.positive});
  final Map<String, dynamic> item;
  final bool positive;

  @override
  Widget build(BuildContext context) {
    final level = (item['level'] as num?)?.toInt() ?? 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text((item['name'] ?? '').toString(),
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                Text((item['category'] ?? '').toString(),
                    style: const TextStyle(color: AppColors.textSubtle, fontSize: 12)),
              ],
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int i = 1; i <= 5; i++)
                Icon(
                  i <= level ? Icons.star_rounded : Icons.star_border_rounded,
                  color: i <= level
                      ? (positive ? AppColors.success : AppColors.warning)
                      : AppColors.textSubtle,
                  size: 18,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Interests result
// -----------------------------------------------------------------------------

const _hollandBlurbs = {
  'R': 'Hands-on, practical work with tools or the outdoors.',
  'I': 'Investigative, analytical work with ideas and research.',
  'A': 'Creative, expressive work with words, images or sound.',
  'S': 'People-oriented work that teaches, helps or serves others.',
  'E': 'Leading, persuading and selling — enterprise and influence.',
  'C': 'Organised, detail-driven work with data and procedures.',
};

class InterestsResult extends StatelessWidget {
  const InterestsResult({super.key, required this.result, required this.onRetake});
  final Map<String, dynamic> result;
  final VoidCallback onRetake;

  @override
  Widget build(BuildContext context) {
    final code = (result['holland_code'] ?? '').toString();
    final scores = (result['scores'] as List? ?? []);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Your interests',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.primary, AppColors.primaryDark],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Text(code,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 42,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 3)),
              const SizedBox(width: 20),
              const Expanded(
                child: Text(
                  'Your Holland code — the three interest themes that came out strongest.',
                  style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('By interest theme',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 12),
              for (final s in scores)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: _InterestRow(data: (s as Map).cast<String, dynamic>()),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('What each letter means',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 10),
              for (final letter in code.split(''))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: AppColors.primaryTint,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        alignment: Alignment.center,
                        child: Text(letter,
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, color: AppColors.primaryBright)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(_hollandBlurbs[letter] ?? '',
                            style: const TextStyle(fontSize: 13, color: AppColors.textBody, height: 1.4)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          OutlinedButton.icon(
            onPressed: onRetake,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Retake assessment'),
          ),
        ]),
      ],
    );
  }
}

class _InterestRow extends StatelessWidget {
  const _InterestRow({required this.data});
  final Map<String, dynamic> data;
  @override
  Widget build(BuildContext context) {
    final code = (data['code'] ?? '').toString();
    final name = (data['name'] ?? '').toString();
    final percent = (data['percent'] as num?)?.toInt() ?? 0;
    return Row(
      children: [
        SizedBox(
          width: 150,
          child: Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: AppColors.primaryTint,
                  borderRadius: BorderRadius.circular(6),
                ),
                alignment: Alignment.center,
                child: Text(code,
                    style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.primaryBright)),
              ),
              const SizedBox(width: 10),
              Expanded(
                  child: Text(name,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600))),
            ],
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: (percent / 100).clamp(0, 1).toDouble(),
              minHeight: 10,
              backgroundColor: AppColors.primaryTint,
              color: AppColors.primary,
            ),
          ),
        ),
        SizedBox(
          width: 50,
          child: Text('$percent%',
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.primaryBright)),
        ),
      ],
    );
  }
}

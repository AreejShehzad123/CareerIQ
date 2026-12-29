import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/app_card.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../recommendations/recommendation_providers.dart';

/// Landing page for /gaps — asks the user to pick a career first, then
/// routes to /gaps/<slug> for the detailed breakdown.
class GapsPickerScreen extends ConsumerWidget {
  const GapsPickerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(recommendationsProvider);
    return async.when(
      data: (data) {
        if (data.needsAssessments) {
          return const _EmptyPicker(
            title: 'Pick a target career to see your gaps',
            subtitle: 'Finish at least one assessment so we have careers to compare against.',
          );
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Skill gap analysis',
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  const Text(
                    'Pick a career to see which skills you already have and where to grow.',
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                  const SizedBox(height: 16),
                  for (int i = 0; i < data.items.length && i < 10; i++)
                    _CareerTile(
                      index: i + 1,
                      title: data.items[i].title,
                      field: data.items[i].field,
                      matchPercent: data.items[i].overall,
                      onTap: () => context.go('/gaps/${data.items[i].slug}'),
                    ),
                ],
              ),
            ),
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorState(
        message: e is ApiException ? e.message : e.toString(),
        onRetry: () => ref.invalidate(recommendationsProvider),
      ),
    );
  }
}

class _CareerTile extends StatelessWidget {
  const _CareerTile({
    required this.index,
    required this.title,
    required this.field,
    required this.matchPercent,
    required this.onTap,
  });
  final int index;
  final String title;
  final String field;
  final double matchPercent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.primaryTint,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text('#$index',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, color: AppColors.primaryBright)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                      Text(field,
                          style:
                              const TextStyle(color: AppColors.textSubtle, fontSize: 12.5)),
                    ],
                  ),
                ),
                Pill('${matchPercent.toStringAsFixed(0)}%'),
                const SizedBox(width: 8),
                const Icon(Icons.chevron_right, color: AppColors.textSubtle),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyPicker extends StatelessWidget {
  const _EmptyPicker({required this.title, required this.subtitle});
  final String title;
  final String subtitle;
  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.bar_chart_rounded, size: 36, color: AppColors.primary),
                const SizedBox(height: 10),
                Text(title,
                    style:
                        const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(subtitle, style: const TextStyle(color: AppColors.textMuted)),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () => GoRouter.of(context).go('/skills'),
                  child: const Text('Take the skills assessment'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

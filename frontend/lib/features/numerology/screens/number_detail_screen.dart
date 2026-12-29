import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/gradient_text.dart';
import '../../../shared/widgets/shimmer_box.dart';
import '../numerology_models.dart';

/// Detailed view of a specific number.
class NumberDetailScreen extends ConsumerWidget {
  const NumberDetailScreen({super.key, required this.n});
  final int n;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(_numberDetailProvider(n));
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 48),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back,
                        color: AppColors.textBody),
                    onPressed: () => context.go('/numerology'),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Number $n',
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AppColors.text,
                      letterSpacing: -0.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              async.when(
                loading: () => const ShimmerBox(
                    width: double.infinity, height: 400, radius: 20),
                error: (e, _) => Text(e.toString(),
                    style: const TextStyle(color: AppColors.danger)),
                data: (item) => _Content(item: item)
                    .animate()
                    .fadeIn(duration: 500.ms)
                    .slideY(begin: 0.1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final _numberDetailProvider =
    FutureProvider.family<NumberCatalogItem, int>((ref, n) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.getJson('/numerology/numbers/$n');
  return NumberCatalogItem.fromJson(res);
});

class _Content extends StatelessWidget {
  const _Content({required this.item});
  final NumberCatalogItem item;
  @override
  Widget build(BuildContext context) {
    final m = item.meaning;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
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
          child: Row(
            children: [
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                ),
                child: Center(
                  child: Text(
                    '${item.number}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 48,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -2,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 22),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (item.isMaster)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'MASTER NUMBER',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.3,
                          ),
                        ),
                      ),
                    if (item.isMaster) const SizedBox(height: 8),
                    Text(
                      m.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final k in m.keywords)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              k,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        for (final (title, text) in [
          ('Meaning', m.meaning),
          ('Life guidance', m.guidance),
          ('Work style', m.workStyle),
        ]) ...[
          const SizedBox(height: 18),
          GlassCard(
            padding: const EdgeInsets.all(22),
            child: SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.text)),
                  const SizedBox(height: 10),
                  Text(
                    text,
                    style: const TextStyle(
                        color: AppColors.textBody,
                        fontSize: 14,
                        height: 1.6),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 18),
        _ListCard(
            title: 'Strengths',
            items: m.strengths,
            color: AppColors.success,
            icon: Icons.check_circle),
        const SizedBox(height: 18),
        _ListCard(
            title: 'Challenges',
            items: m.challenges,
            color: AppColors.warning,
            icon: Icons.info_outline),
        const SizedBox(height: 18),
        GlassCard(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const GradientText(
                'Careers that align',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in m.careerPaths)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        gradient: AppGradients.cardGlow,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.primaryTint),
                      ),
                      child: Text(
                        c,
                        style: const TextStyle(
                          color: AppColors.text,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ListCard extends StatelessWidget {
  const _ListCard({
    required this.title,
    required this.items,
    required this.color,
    required this.icon,
  });
  final String title;
  final List<String> items;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.text)),
          const SizedBox(height: 12),
          for (final it in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Icon(icon, color: color, size: 16),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      it,
                      style: const TextStyle(
                          color: AppColors.textBody,
                          fontSize: 14,
                          height: 1.5),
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

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/share_text.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/shimmer_box.dart';
import '../numerology_models.dart';
import '../numerology_providers.dart';
import '../widgets/mystic.dart';
import '../widgets/profile_sections.dart';

/// Numerology home (Phase 9 — replaces Astrology): the five numbers, the careers
/// that tradition links with them, lucky features and the personal year.
class NumerologyHomeScreen extends ConsumerWidget {
  const NumerologyHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(numerologyProfileProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 48),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Hero(profile: async.valueOrNull),
              const SizedBox(height: 24),
              async.when(
                loading: () => const ShimmerBox(width: double.infinity, height: 400, radius: 22),
                error: (e, _) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.toString(), style: const TextStyle(color: AppColors.danger)),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => ref.invalidate(numerologyProfileProvider),
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('Try again'),
                    ),
                  ],
                ),
                data: (p) => p == null ? const _EmptyState() : _ProfileView(profile: p),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.profile});
  final NumerologyProfile? profile;

  @override
  Widget build(BuildContext context) {
    final p = profile;
    return NightSky(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.auto_awesome, color: mysticGold, size: 26),
              SizedBox(width: 12),
              Flexible(
                child: Text(
                  'Numerology',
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
          const SizedBox(height: 8),
          const Text(
            'A traditional way to reflect on yourself through your name and birth date.',
            style: TextStyle(color: Colors.white70, fontSize: 15, height: 1.5),
          ),
          if (p != null) ...[
            const SizedBox(height: 20),
            Text(p.fullName,
                style: const TextStyle(
                    color: mysticGold, fontSize: 24, fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text('Born ${p.birthDate}',
                style: const TextStyle(color: Colors.white70, fontSize: 13)),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _HeroButton(
                  icon: Icons.share,
                  label: 'Share',
                  onPressed: () => shareText(context, p.shareText),
                ),
                _HeroButton(
                  icon: Icons.edit_outlined,
                  label: 'Recalculate',
                  onPressed: () => context.go('/numerology/edit'),
                ),
                _HeroButton(
                  icon: Icons.insights,
                  label: 'Career insights',
                  onPressed: () => context.go('/numerology/career-insights'),
                ),
              ],
            ),
          ],
        ],
      ),
    ).animate().fadeIn(duration: 600.ms).slideY(begin: 0.1);
  }
}

class _HeroButton extends StatelessWidget {
  const _HeroButton({required this.icon, required this.label, required this.onPressed});
  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: mysticGold,
          side: BorderSide(color: mysticGold.withValues(alpha: 0.6)),
        ),
        icon: Icon(icon, size: 18),
        label: Text(label),
      );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return MysticCard(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
      child: Column(
        children: [
          const NumberMedal(icon: Icons.auto_awesome, size: 84),
          const SizedBox(height: 22),
          const Text(
            'Discover Your Numbers',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.text, fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: const Text(
              'Enter your name and birth date to see your five numbers, lucky features, '
              'personal year and the careers linked with them.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textMuted, fontSize: 14, height: 1.6),
            ),
          ),
          const SizedBox(height: 24),
          GradientButton(
            label: 'Calculate my numbers',
            icon: Icons.calculate_outlined,
            onPressed: () => context.go('/numerology/edit'),
          ),
        ],
      ),
    );
  }
}

class _ProfileView extends StatelessWidget {
  const _ProfileView({required this.profile});
  final NumerologyProfile profile;

  @override
  Widget build(BuildContext context) {
    final sections = <(String, Widget)>[
      ('Your Five Numbers', NumbersGrid(numbers: profile.numbers)),
      ('🎯 Careers Aligned With Your Numerology:', CareersSection(careers: profile.careers)),
      ('🍀 Lucky Features', LuckySection(lucky: profile.lucky)),
      ('🔮 Your Personal Year', PersonalYearSection(years: profile.years)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, (title, body)) in sections.indexed) ...[
          Text(
            title,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 14),
          body.animate().fadeIn(delay: (120 * i).ms, duration: 500.ms),
          const SizedBox(height: 28),
        ],
        NoteBox(profile.note),
      ],
    );
  }
}

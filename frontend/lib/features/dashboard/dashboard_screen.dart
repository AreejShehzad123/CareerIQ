import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/animated_counter.dart';
import '../../shared/widgets/glass_card.dart';
import '../../shared/widgets/gradient_button.dart';
import '../../shared/widgets/gradient_text.dart';
import '../../shared/widgets/shimmer_box.dart';
import '../auth/auth_controller.dart';
import '../profile/profile_models.dart';
import '../profile/profile_providers.dart';

/// Personal dashboard (phase 3). Dark aurora theme with animated hero,
/// stat tiles that count up, and a staggered card reveal on scroll.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(myDashboardProvider);
    final userName =
        ref.watch(authControllerProvider).session?.user.fullName ?? '';

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(myDashboardProvider),
      color: AppColors.primaryBright,
      backgroundColor: AppColors.surface,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 48),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: async.when(
              loading: () => const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ShimmerBox(
                      width: double.infinity, height: 220, radius: 22),
                  SizedBox(height: 20),
                  ShimmerGrid(
                      columns: 3, count: 3, cardHeight: 160),
                  SizedBox(height: 20),
                  ShimmerBox(
                      width: double.infinity, height: 180, radius: 20),
                  SizedBox(height: 20),
                  ShimmerBox(
                      width: double.infinity, height: 260, radius: 20),
                ],
              ),
              error: (e, _) => _DashboardError(
                message: e is ApiException ? e.message : e.toString(),
                onRetry: () => ref.invalidate(myDashboardProvider),
              ),
              data: (data) =>
                  _DashboardBody(data: data, fallbackName: userName),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashboardError extends StatelessWidget {
  const _DashboardError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(28),
      hoverable: false,
      child: Column(
        children: [
          const Icon(Icons.cloud_off_rounded,
              color: AppColors.danger, size: 40),
          const SizedBox(height: 14),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.text, fontSize: 14.5),
          ),
          const SizedBox(height: 18),
          GhostButton(
            label: 'Retry',
            icon: Icons.refresh,
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }
}

class _DashboardBody extends StatelessWidget {
  const _DashboardBody({required this.data, required this.fallbackName});
  final DashboardData data;
  final String fallbackName;

  @override
  Widget build(BuildContext context) {
    final displayName =
        (data.fullName.isNotEmpty ? data.fullName : fallbackName).trim();
    final firstName = displayName.isEmpty ? '' : displayName.split(' ').first;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _HeroCard(firstName: firstName, nextAction: data.nextAction)
            .animate()
            .fadeIn(duration: 600.ms)
            .slideY(begin: 0.1, curve: Curves.easeOut),
        const SizedBox(height: 24),
        _StatsRow(data: data)
            .animate()
            .fadeIn(delay: 200.ms, duration: 600.ms),
        const SizedBox(height: 24),
        _ProfileCompletenessCard(percent: data.profileCompleteness)
            .animate()
            .fadeIn(delay: 350.ms, duration: 600.ms)
            .slideY(begin: 0.08, curve: Curves.easeOut),
        const SizedBox(height: 24),
        _AssessmentsCard(assessments: data.assessments)
            .animate()
            .fadeIn(delay: 500.ms, duration: 600.ms)
            .slideY(begin: 0.08, curve: Curves.easeOut),
      ],
    );
  }
}

// ===================== HERO CARD =====================
class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.firstName, required this.nextAction});
  final String firstName;
  final NextAction nextAction;

  @override
  Widget build(BuildContext context) {
    final greeting =
        firstName.isEmpty ? 'Welcome back' : 'Welcome back, $firstName';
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
          // Sparkle/dot pattern overlay
          Positioned.fill(
            child: CustomPaint(painter: _DotPatternPainter()),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.auto_awesome,
                            color: Colors.white, size: 12),
                        SizedBox(width: 6),
                        Text(
                          'Your Journey',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                greeting,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                "Here's what to do next on your career journey.",
                style: TextStyle(color: Colors.white70, fontSize: 15),
              ),
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white24),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.flag_outlined,
                          color: AppColors.primaryDeep, size: 22),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            nextAction.title,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            nextAction.description,
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    _InlineStartButton(
                      onTap: () => _goToAction(context, nextAction.action),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _goToAction(BuildContext context, String action) {
    const map = {
      'profile': '/profile',
      'recommendations': '/careers',
      'assessments/personality': '/personality',
      'assessments/skills': '/skills',
      'assessments/interests': '/interests',
    };
    context.go(map[action] ?? '/careers');
  }
}

class _InlineStartButton extends StatefulWidget {
  const _InlineStartButton({required this.onTap});
  final VoidCallback onTap;
  @override
  State<_InlineStartButton> createState() => _InlineStartButtonState();
}

class _InlineStartButtonState extends State<_InlineStartButton> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding:
              const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            color: _hover ? Colors.white : Colors.white.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Start',
                style: TextStyle(
                  color: AppColors.primaryDeep,
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                ),
              ),
              SizedBox(width: 6),
              Icon(
                Icons.arrow_forward_rounded,
                color: AppColors.primaryDeep,
                size: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DotPatternPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.08);
    const spacing = 24.0;
    for (double x = 0; x < size.width; x += spacing) {
      for (double y = 0; y < size.height; y += spacing) {
        canvas.drawCircle(Offset(x, y), 1.2, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ===================== STATS ROW =====================
class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.data});
  final DashboardData data;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final columns = constraints.maxWidth >= 720 ? 3 : 1;
      const gap = 18.0;
      final width = (constraints.maxWidth - gap * (columns - 1)) / columns;

      final cards = [
        _StatCard(
          icon: Icons.quiz_outlined,
          label: 'Assessments done',
          valueText: '${data.assessmentsCompleted}/${data.assessmentsTotal}',
          valueNum: data.assessmentsCompleted,
          suffix: '/${data.assessmentsTotal}',
          note: data.assessmentsCompleted == data.assessmentsTotal
              ? 'All complete'
              : 'In progress',
          gradient: AppGradients.aurora,
        ),
        _StatCard(
          icon: Icons.auto_awesome_outlined,
          label: 'Career matches',
          valueText:
              data.hasRecommendations ? '${data.recommendationCount}' : '—',
          valueNum: data.recommendationCount,
          note: data.hasRecommendations
              ? 'Ranked for you'
              : 'Complete assessments to generate',
          gradient: const LinearGradient(
            colors: [AppColors.accent, AppColors.accentDeep],
          ),
          showCounter: data.hasRecommendations,
        ),
        _StatCard(
          icon: Icons.record_voice_over_outlined,
          label: 'Mock interviews',
          valueText: '${data.interviewCount}',
          valueNum: data.interviewCount,
          note: data.interviewCount == 0 ? 'Not started' : 'Keep practising',
          gradient:
              const LinearGradient(colors: [AppColors.pink, AppColors.pinkBright]),
        ),
      ];
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (int i = 0; i < cards.length; i++)
            SizedBox(
              width: width,
              child: cards[i]
                  .animate()
                  .fadeIn(delay: (120 * i).ms, duration: 500.ms)
                  .slideY(begin: 0.15, curve: Curves.easeOut),
            ),
        ],
      );
    });
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.label,
    required this.valueText,
    required this.valueNum,
    required this.note,
    required this.gradient,
    this.suffix = '',
    this.showCounter = true,
  });
  final IconData icon;
  final String label;
  final String valueText;
  final int valueNum;
  final String note;
  final Gradient gradient;
  final String suffix;
  final bool showCounter;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  gradient: gradient,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.3),
                      blurRadius: 16,
                      spreadRadius: -2,
                    ),
                  ],
                ),
                child: Icon(icon, color: Colors.white, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (showCounter)
            AnimatedCounter(
              value: valueNum,
              suffix: suffix,
              style: const TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
                color: AppColors.text,
              ),
            )
          else
            Text(
              valueText,
              style: const TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
                color: AppColors.text,
              ),
            ),
          const SizedBox(height: 4),
          Text(
            note,
            style:
                const TextStyle(fontSize: 12.5, color: AppColors.textSubtle),
          ),
        ],
      ),
    );
  }
}

// ===================== PROFILE COMPLETENESS =====================
class _ProfileCompletenessCard extends StatelessWidget {
  const _ProfileCompletenessCard({required this.percent});
  final int percent;

  @override
  Widget build(BuildContext context) {
    final remaining = (100 - percent).clamp(0, 100);
    return GlassCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Profile completeness',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              GradientText(
                '$percent%',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 22,
                  letterSpacing: -0.4,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: percent / 100),
              duration: const Duration(milliseconds: 1400),
              curve: Curves.easeOutCubic,
              builder: (c, v, _) => Stack(
                children: [
                  Container(
                    height: 10,
                    color: AppColors.surfaceElevated,
                  ),
                  FractionallySizedBox(
                    widthFactor: v,
                    child: Container(
                      height: 10,
                      decoration: BoxDecoration(
                        gradient: AppGradients.aurora,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.5),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            remaining == 0
                ? 'Your profile is complete — recommendations will stay sharp.'
                : 'A fuller profile means better recommendations.',
            style: const TextStyle(
              fontSize: 13.5,
              color: AppColors.textMuted,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerLeft,
            child: GhostButton(
              label: 'Update profile',
              icon: Icons.edit_outlined,
              onPressed: () => GoRouter.of(context).go('/profile'),
              height: 44,
            ),
          ),
        ],
      ),
    );
  }
}

// ===================== ASSESSMENTS LIST =====================
class _AssessmentsCard extends StatelessWidget {
  const _AssessmentsCard({required this.assessments});
  final List<AssessmentStatus> assessments;

  static const _labels = {
    'personality': 'Personality assessment',
    'skills': 'Skills assessment',
    'interests': 'Interests assessment',
  };
  static const _subtitles = {
    'personality': 'MBTI-inspired · ~15 minutes',
    'skills': 'Rate your technical and soft skills',
    'interests': 'RIASEC-style interests inventory',
  };
  static const _icons = {
    'personality': Icons.psychology_alt_outlined,
    'skills': Icons.extension_outlined,
    'interests': Icons.favorite_outline,
  };

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Your assessments',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.text,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'These power your personalised career recommendations.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 13.5),
          ),
          const SizedBox(height: 18),
          for (int i = 0; i < assessments.length; i++) ...[
            if (i > 0)
              const Divider(height: 1, color: AppColors.divider),
            _AssessmentRow(
              icon: _icons[assessments[i].type] ?? Icons.quiz,
              label: _labels[assessments[i].type] ?? assessments[i].type,
              subtitle: _subtitles[assessments[i].type] ?? '',
              status: assessments[i].status,
            ),
          ],
        ],
      ),
    );
  }
}

class _AssessmentRow extends StatelessWidget {
  const _AssessmentRow({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.status,
  });
  final IconData icon;
  final String label;
  final String subtitle;
  final String status;

  @override
  Widget build(BuildContext context) {
    final (chipText, chipBg, chipFg) = switch (status) {
      'completed' => ('Completed', AppColors.successTint, AppColors.success),
      'in_progress' => (
        'In progress',
        AppColors.warningTint,
        AppColors.warning
      ),
      _ => ('Not started', AppColors.surfaceElevated, AppColors.textSubtle),
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.primaryTint,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: AppColors.primaryBright, size: 18),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: chipBg,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              chipText,
              style: TextStyle(
                color: chipFg,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

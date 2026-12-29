import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/widgets/animated_counter.dart';
import '../../shared/widgets/aurora_background.dart';
import '../../shared/widgets/glass_card.dart';
import '../../shared/widgets/gradient_button.dart';
import '../../shared/widgets/gradient_text.dart';

/// Public-facing marketing landing page. Shown at "/" when the visitor is not
/// signed in. Hero → feature grid → how-it-works → stats strip → CTA.
class LandingScreen extends StatefulWidget {
  const LandingScreen({super.key});

  @override
  State<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends State<LandingScreen> {
  final _features = GlobalKey();
  final _howItWorks = GlobalKey();
  final _about = GlobalKey();

  void _scrollTo(GlobalKey section) {
    final target = section.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(target,
        duration: const Duration(milliseconds: 600), curve: Curves.easeInOut);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AuroraBackground(
        child: SafeArea(
          bottom: false,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: _Navbar(
                  links: {
                    'Features': () => _scrollTo(_features),
                    'How it works': () => _scrollTo(_howItWorks),
                    'About': () => _scrollTo(_about),
                  },
                ),
              ),
              SliverToBoxAdapter(
                child: _Hero(onHowItWorks: () => _scrollTo(_howItWorks)),
              ),
              const SliverToBoxAdapter(child: _StatsStrip()),
              SliverToBoxAdapter(child: _FeatureGrid(key: _features)),
              SliverToBoxAdapter(child: _HowItWorks(key: _howItWorks)),
              const SliverToBoxAdapter(child: _FinalCta()),
              SliverToBoxAdapter(child: _Footer(key: _about)),
            ],
          ),
        ),
      ),
    );
  }
}

// ===================== NAVBAR =====================
class _Navbar extends StatelessWidget {
  const _Navbar({required this.links});
  final Map<String, VoidCallback> links;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 720;
    return Padding(
      padding: EdgeInsets.fromLTRB(isWide ? 64 : 20, 24, isWide ? 64 : 20, 8),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              gradient: AppGradients.aurora,
              borderRadius: BorderRadius.circular(10),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.5),
                  blurRadius: 20,
                  spreadRadius: -2,
                ),
              ],
            ),
            child: const Icon(Icons.insights, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 12),
          const Text(
            'CareerIQ',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
              color: AppColors.text,
            ),
          ),
          const Spacer(),
          if (width >= 960) ...[
            for (final link in links.entries) _NavLink(link.key, link.value),
            const SizedBox(width: 20),
          ],
          GhostButton(
            label: 'Sign in',
            onPressed: () => context.go('/login'),
            height: 42,
          ),
          // Phones have the same button right below, in the hero.
          if (width >= 520) ...[
            const SizedBox(width: 10),
            GradientButton(
              label: 'Get started',
              onPressed: () => context.go('/signup'),
              height: 42,
            ),
          ],
        ],
      ),
    ).animate().fadeIn(duration: 500.ms).slideY(begin: -0.3, curve: Curves.easeOut);
  }
}

class _NavLink extends StatefulWidget {
  const _NavLink(this.label, this.onTap);
  final String label;
  final VoidCallback onTap;
  @override
  State<_NavLink> createState() => _NavLinkState();
}

class _NavLinkState extends State<_NavLink> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Text(
            widget.label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _hover ? AppColors.text : AppColors.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}

// ===================== HERO =====================
class _Hero extends StatelessWidget {
  const _Hero({required this.onHowItWorks});
  final VoidCallback onHowItWorks;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final isWide = w >= 900;
    return Padding(
      padding: EdgeInsets.fromLTRB(isWide ? 64 : 20, isWide ? 60 : 32, isWide ? 64 : 20, 40),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: isWide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(flex: 6, child: _HeroCopy(onHowItWorks: onHowItWorks)),
                    const SizedBox(width: 48),
                    Expanded(flex: 5, child: _HeroVisual()),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _HeroCopy(onHowItWorks: onHowItWorks),
                    const SizedBox(height: 36),
                    _HeroVisual(),
                  ],
                ),
        ),
      ),
    );
  }
}

class _HeroCopy extends StatelessWidget {
  const _HeroCopy({required this.onHowItWorks});
  final VoidCallback onHowItWorks;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final titleSize = width >= 1100 ? 58.0 : (width >= 900 ? 46.0 : (width >= 400 ? 40.0 : 34.0));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _EyebrowBadge(),
        const SizedBox(height: 22),
        Text.rich(
          TextSpan(
            style: TextStyle(
              fontSize: titleSize,
              height: 1.05,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.5,
              color: AppColors.text,
            ),
            children: [
              const TextSpan(text: 'Find the career\nthat '),
              WidgetSpan(
                child: GradientText(
                  'actually fits.',
                  style: TextStyle(
                    fontSize: titleSize,
                    height: 1.05,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1.5,
                  ),
                ),
              ),
            ],
          ),
        ).animate().fadeIn(delay: 150.ms, duration: 700.ms).slideY(begin: 0.3, curve: Curves.easeOut),
        const SizedBox(height: 22),
        const Text(
          'CareerIQ blends personality, skills and interests into one '
          'explainable score across 59 careers — then builds a roadmap to close '
          'every gap. Built for Pakistani students, no lucky guesses.',
          style: TextStyle(
            fontSize: 17,
            height: 1.55,
            color: AppColors.textBody,
          ),
        ).animate().fadeIn(delay: 350.ms, duration: 700.ms),
        const SizedBox(height: 32),
        Wrap(
          spacing: 14,
          runSpacing: 12,
          children: [
            GradientButton(
              label: 'Start free assessment',
              icon: Icons.arrow_forward_rounded,
              onPressed: () => context.go('/signup'),
            ),
            GhostButton(
              label: 'See how it works',
              onPressed: onHowItWorks,
            ),
          ],
        ).animate().fadeIn(delay: 550.ms, duration: 600.ms),
        const SizedBox(height: 32),
        const Wrap(
          spacing: 24,
          runSpacing: 12,
          children: [
            _TrustItem(Icons.lock_outline, 'Encrypted'),
            _TrustItem(Icons.verified_outlined, 'Research-backed'),
            _TrustItem(Icons.bolt_outlined, 'Instant results'),
          ],
        ).animate().fadeIn(delay: 750.ms, duration: 600.ms),
      ],
    );
  }
}

class _EyebrowBadge extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.primaryTint,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: AppColors.accent,
              shape: BoxShape.circle,
            ),
          )
              .animate(onPlay: (c) => c.repeat())
              .fadeIn(duration: 900.ms)
              .then()
              .fadeOut(duration: 900.ms),
          const SizedBox(width: 10),
          const Flexible(
            child: Text(
              'New · Numerology reflection module live',
              style: TextStyle(
                color: AppColors.primaryBright,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
              ),
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 500.ms).scale(begin: const Offset(0.9, 0.9));
  }
}

class _TrustItem extends StatelessWidget {
  const _TrustItem(this.icon, this.label);
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: AppColors.surfaceGlass,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.border),
          ),
          child: Icon(icon, color: AppColors.accentBright, size: 16),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(label,
              style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
        ),
      ],
    );
  }
}

class _HeroVisual extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    // Fake "app preview" floating card stack — gives the hero real visual weight.
    return SizedBox(
      height: 520,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          // Background glow
          Positioned(
            top: 60,
            right: -40,
            child: Container(
              width: 400,
              height: 400,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.primary.withValues(alpha: 0.5),
                    AppColors.primary.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          // Main preview card (recommendations)
          Positioned(
            top: 70,
            left: 0,
            right: 0,
            child: Center(child: _PreviewCard())
                .animate()
                .fadeIn(delay: 400.ms, duration: 800.ms)
                .slideY(begin: 0.15, curve: Curves.easeOut),
          ),
          // Floating skill-match chip (top-left)
          Positioned(
            top: 20,
            left: 10,
            child: const _FloatingChip(
              icon: Icons.auto_awesome,
              label: '92% match',
              gradient: AppGradients.aurora,
            )
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .moveY(begin: 0, end: -8, duration: 2500.ms, curve: Curves.easeInOut),
          ),
          // Floating skill-gap chip (bottom-right)
          Positioned(
            bottom: 80,
            right: 0,
            child: const _FloatingChip(
              icon: Icons.insights,
              label: 'Skill gap: SQL',
              gradient: LinearGradient(
                colors: [AppColors.accent, AppColors.accentDeep],
              ),
            )
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .moveY(begin: 0, end: 8, duration: 2800.ms, curve: Curves.easeInOut),
          ),
        ],
      ),
    );
  }
}

class _PreviewCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(22),
      hoverable: false,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.successTint,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Top Match',
                    style: TextStyle(
                      color: AppColors.success,
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                    ),
                  ),
                ),
                const Spacer(),
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    gradient: AppGradients.headline,
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Text(
                      '92',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const Text(
              'Data Scientist',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppColors.text,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Why this match?',
              style: TextStyle(color: AppColors.textMuted, fontSize: 13),
            ),
            const SizedBox(height: 16),
            const _ScoreBar('Skills', 0.90, AppColors.primary),
            const SizedBox(height: 10),
            const _ScoreBar('Personality', 0.86, AppColors.accent),
            const SizedBox(height: 10),
            const _ScoreBar('Interests', 0.94, AppColors.pink),
            const SizedBox(height: 10),
            const _ScoreBar('Interview', 0.80, AppColors.success),
          ],
        ),
      ),
    );
  }
}

class _ScoreBar extends StatelessWidget {
  const _ScoreBar(this.label, this.value, this.color);
  final String label;
  final double value;
  final Color color;
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(label,
                style: const TextStyle(
                    color: AppColors.textBody,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600)),
            const Spacer(),
            Text('${(value * 100).round()}%',
                style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700)),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: value),
            duration: const Duration(milliseconds: 1200),
            curve: Curves.easeOutCubic,
            builder: (c, v, _) => LinearProgressIndicator(
              value: v,
              minHeight: 6,
              backgroundColor: AppColors.surfaceElevated,
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        ),
      ],
    );
  }
}

class _FloatingChip extends StatelessWidget {
  const _FloatingChip({
    required this.icon,
    required this.label,
    required this.gradient,
  });
  final IconData icon;
  final String label;
  final Gradient gradient;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.25),
            blurRadius: 24,
            spreadRadius: -4,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              gradient: gradient,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: Colors.white, size: 14),
          ),
          const SizedBox(width: 10),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

// ===================== STATS STRIP =====================
class _StatsStrip extends StatelessWidget {
  const _StatsStrip();
  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 720;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: isWide ? 64 : 20, vertical: 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: GlassCard(
            padding: EdgeInsets.symmetric(vertical: 28, horizontal: isWide ? 32 : 12),
            hoverable: false,
            child: LayoutBuilder(
              builder: (context, c) => Wrap(
                children: [
                  for (final item in const [
                    _StatItem(value: 59, label: 'Careers in catalog'),
                    _StatItem(value: 55, label: 'Tracked skills'),
                    _StatItem(value: 88, label: 'Question bank'),
                    _StatItem(value: 30, label: 'Universities'),
                  ])
                    SizedBox(width: c.maxWidth / (isWide ? 4 : 2), child: item),
                ],
              ),
            ),
          ).animate().fadeIn(duration: 600.ms).slideY(begin: 0.2),
        ),
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  const _StatItem({required this.value, required this.label});
  final int value;
  final String label;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      child: Column(
        children: [
          AnimatedCounter(
            value: value,
            style: const TextStyle(
              fontSize: 40,
              fontWeight: FontWeight.w800,
              letterSpacing: -1,
              color: AppColors.text,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

// ===================== FEATURE GRID =====================
class _FeatureGrid extends StatelessWidget {
  const _FeatureGrid({super.key});

  static final _features = [
    (
      Icons.psychology_alt_outlined,
      'Three assessments',
      'MBTI-style personality, self-rated skills and RIASEC interests. Each one takes under 15 minutes.',
      AppGradients.aurora,
    ),
    (
      Icons.auto_awesome_outlined,
      'Explainable recommendations',
      'A weighted score across 4 components — not a black box. See exactly why each career ranked where it did.',
      const LinearGradient(colors: [AppColors.accent, AppColors.accentDeep]),
    ),
    (
      Icons.route_outlined,
      'Skill gaps + roadmaps',
      'Per-career gap analysis with trackable learning steps. Tick things off as you learn.',
      const LinearGradient(colors: [AppColors.pink, AppColors.pinkBright]),
    ),
    (
      Icons.record_voice_over_outlined,
      'Voice mock interviews',
      'Real-time transcription in Chrome. Scored on both delivery (pace, fillers) and content (keywords).',
      const LinearGradient(colors: [AppColors.success, Color(0xFF34D399)]),
    ),
    (
      Icons.picture_as_pdf_outlined,
      'PDF career reports',
      'An 8-section personalised report — your profile, scores, matches, gaps and roadmap, in one file.',
      const LinearGradient(colors: [AppColors.warning, Color(0xFFF59E0B)]),
    ),
    (
      Icons.pin_outlined,
      'Numerology (opt-in)',
      'A standalone reflection tool based on Pythagorean numerology — isolated from the recommender by design.',
      const LinearGradient(colors: [Color(0xFF8B5CF6), Color(0xFFEC4899)]),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final cols = w >= 1100 ? 3 : (w >= 720 ? 2 : 1);
    final isWide = w >= 720;

    return Padding(
      padding: EdgeInsets.fromLTRB(isWide ? 64 : 20, 60, isWide ? 64 : 20, 40),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _SectionTag('FEATURES'),
              const SizedBox(height: 14),
              Text(
                'Everything to find your career path',
                style: TextStyle(
                  fontSize: isWide ? 38 : 30,
                  fontWeight: FontWeight.w800,
                  color: AppColors.text,
                  letterSpacing: -1,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 10),
              const SizedBox(
                width: 560,
                child: Text(
                  'Ten complete phases, each one solving a real piece of the '
                  'career-guidance puzzle for Pakistani students.',
                  style: TextStyle(
                    fontSize: 16,
                    color: AppColors.textMuted,
                    height: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 40),
              LayoutBuilder(builder: (context, constraints) {
                const gap = 20.0;
                final tileW =
                    (constraints.maxWidth - gap * (cols - 1)) / cols;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (int i = 0; i < _features.length; i++)
                      SizedBox(
                        width: tileW,
                        child: _FeatureTile(
                          icon: _features[i].$1,
                          title: _features[i].$2,
                          body: _features[i].$3,
                          gradient: _features[i].$4,
                        )
                            .animate()
                            .fadeIn(delay: (100 * i).ms, duration: 600.ms)
                            .slideY(begin: 0.15, curve: Curves.easeOut),
                      ),
                  ],
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTag extends StatelessWidget {
  const _SectionTag(this.text);
  final String text;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.primaryTint,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.4)),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.primaryBright,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.6,
        ),
      ),
    );
  }
}

class _FeatureTile extends StatelessWidget {
  const _FeatureTile({
    required this.icon,
    required this.title,
    required this.body,
    required this.gradient,
  });
  final IconData icon;
  final String title;
  final String body;
  final Gradient gradient;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              gradient: gradient,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.3),
                  blurRadius: 20,
                  spreadRadius: -4,
                ),
              ],
            ),
            child: Icon(icon, color: Colors.white, size: 24),
          ),
          const SizedBox(height: 20),
          Text(
            title,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: AppColors.text,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            body,
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.textMuted,
              height: 1.55,
            ),
          ),
        ],
      ),
    );
  }
}

// ===================== HOW IT WORKS =====================
class _HowItWorks extends StatelessWidget {
  const _HowItWorks({super.key});
  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 900;
    final steps = [
      ('01', 'Sign up & build your profile',
          'Add your education, interests and current skills — takes 2 minutes.'),
      ('02', 'Complete 3 assessments',
          'Personality (MBTI), Skills self-rating, and Interests (RIASEC). Autosaves as you go.'),
      ('03', 'Get ranked careers + roadmap',
          'See explainable career matches, skill gaps, and a trackable learning path.'),
      ('04', 'Practice + download report',
          'Mock interviews with voice input, then download your personal PDF report.'),
    ];
    return Padding(
      padding: EdgeInsets.fromLTRB(isWide ? 64 : 20, 60, isWide ? 64 : 20, 40),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _SectionTag('HOW IT WORKS'),
              const SizedBox(height: 14),
              Text(
                'Four steps to clarity',
                style: TextStyle(
                  fontSize: isWide ? 38 : 30,
                  fontWeight: FontWeight.w800,
                  color: AppColors.text,
                  letterSpacing: -1,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 40),
              LayoutBuilder(builder: (context, c) {
                final cols = c.maxWidth >= 900 ? 4 : (c.maxWidth >= 600 ? 2 : 1);
                const gap = 18.0;
                final tileW = (c.maxWidth - gap * (cols - 1)) / cols;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (int i = 0; i < steps.length; i++)
                      SizedBox(
                        width: tileW,
                        child: _StepTile(
                          number: steps[i].$1,
                          title: steps[i].$2,
                          body: steps[i].$3,
                          isLast: i == steps.length - 1,
                        )
                            .animate()
                            .fadeIn(delay: (120 * i).ms, duration: 600.ms),
                      ),
                  ],
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepTile extends StatelessWidget {
  const _StepTile({
    required this.number,
    required this.title,
    required this.body,
    this.isLast = false,
  });
  final String number;
  final String title;
  final String body;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GradientText(
          number,
          style: const TextStyle(
            fontSize: 48,
            fontWeight: FontWeight.w900,
            letterSpacing: -2,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          title,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.text,
            height: 1.3,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          body,
          style: const TextStyle(
            fontSize: 13.5,
            color: AppColors.textMuted,
            height: 1.55,
          ),
        ),
      ],
    );
  }
}

// ===================== FINAL CTA =====================
class _FinalCta extends StatelessWidget {
  const _FinalCta();
  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 720;
    return Padding(
      padding: EdgeInsets.fromLTRB(isWide ? 64 : 20, 60, isWide ? 64 : 20, 60),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Container(
            padding: EdgeInsets.symmetric(vertical: isWide ? 60 : 40, horizontal: isWide ? 32 : 20),
            decoration: BoxDecoration(
              gradient: AppGradients.aurora,
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.4),
                  blurRadius: 60,
                  spreadRadius: -12,
                  offset: const Offset(0, 20),
                ),
              ],
            ),
            child: Column(
              children: [
                Text(
                  'Ready to find your path?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: isWide ? 38 : 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Join hundreds of students using CareerIQ to make an informed choice.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 16,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 32),
                FilledButton.icon(
                  onPressed: () => context.go('/signup'),
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                  label: const Text('Create free account'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.primaryDeep,
                    minimumSize: const Size(0, 54),
                    padding: const EdgeInsets.symmetric(horizontal: 26),
                    textStyle:
                        const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          )
              .animate()
              .fadeIn(duration: 700.ms)
              .scale(begin: const Offset(0.95, 0.95)),
        ),
      ),
    );
  }
}

// ===================== FOOTER =====================
class _Footer extends StatelessWidget {
  const _Footer({super.key});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(40, 20, 40, 40),
      child: Center(
        child: Column(
          children: [
            Container(
              width: 80,
              height: 1,
              color: AppColors.border,
            ),
            const SizedBox(height: 20),
            const Text(
              '© 2026 CareerIQ · Final Year Project · BSCS',
              style: TextStyle(color: AppColors.textSubtle, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

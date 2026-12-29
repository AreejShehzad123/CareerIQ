import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/save_pdf.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/gradient_button.dart';

/// What the server will put on the resume.
final resumeDataProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final res = await ref.watch(apiClientProvider).getJson('/resume/preview-data');
  return (res['data'] as Map? ?? {}).cast<String, dynamic>();
});

/// Resume Builder (Phase 15).
class ResumeBuilderScreen extends ConsumerStatefulWidget {
  const ResumeBuilderScreen({super.key});
  @override
  ConsumerState<ResumeBuilderScreen> createState() =>
      _ResumeBuilderScreenState();
}

class _ResumeBuilderScreenState extends ConsumerState<ResumeBuilderScreen> {
  String _selected = 'classic';
  bool _generating = false;
  String? _error;

  Future<void> _download() async {
    setState(() {
      _generating = true;
      _error = null;
    });
    try {
      final bytes = await ref
          .read(apiClientProvider)
          .fetchBytes('/resume/generate', method: 'POST', body: {'template': _selected});
      await ref.read(savePdfProvider)(bytes, 'careeriq-resume-$_selected.pdf');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Your resume is ready.'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 48),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Header(),
              const SizedBox(height: 20),
              const SizedBox(width: double.infinity, child: _Checklist()),
              const SizedBox(height: 28),
              const Text(
                'Choose a template',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.text,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 16),
              LayoutBuilder(builder: (c, cs) {
                final cols = cs.maxWidth >= 720 ? 2 : 1;
                const gap = 18.0;
                final tileW = (cs.maxWidth - gap * (cols - 1)) / cols;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    SizedBox(
                      width: tileW,
                      child: _TemplateCard(
                        name: 'Classic',
                        description:
                            'Traditional single-column layout with clean typography. Best for formal applications.',
                        selected: _selected == 'classic',
                        onTap: () => setState(() => _selected = 'classic'),
                        preview: _ClassicPreview(),
                      ).animate().fadeIn(duration: 500.ms).slideY(begin: 0.1),
                    ),
                    SizedBox(
                      width: tileW,
                      child: _TemplateCard(
                        name: 'Modern',
                        description:
                            'Coloured sidebar with contact details and skills. Great for tech and creative roles.',
                        selected: _selected == 'modern',
                        onTap: () => setState(() => _selected = 'modern'),
                        preview: _ModernPreview(),
                      ).animate().fadeIn(delay: 100.ms, duration: 500.ms).slideY(begin: 0.1),
                    ),
                  ],
                );
              }),
              const SizedBox(height: 24),
              if (_error != null)
                GlassCard(
                  padding: const EdgeInsets.all(16),
                  hoverable: false,
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline,
                          color: AppColors.danger),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _error!,
                          style: const TextStyle(color: AppColors.danger),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              GlassCard(
                padding: const EdgeInsets.all(22),
                hoverable: false,
                child: Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ready to download?',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.text,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Your profile data, skills and top career matches will auto-fill the template.',
                            style: TextStyle(
                                color: AppColors.textMuted, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 20),
                    GradientButton(
                      label: 'Generate PDF',
                      icon: Icons.download_rounded,
                      loading: _generating,
                      onPressed: _generating ? null : _download,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Which parts of the resume have data, with a link to fill in the others.
class _Checklist extends ConsumerWidget {
  const _Checklist();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(resumeDataProvider).valueOrNull;
    if (data == null) return const SizedBox.shrink();
    bool has(String key) => switch (data[key]) {
          final String text => text.isNotEmpty,
          final List<dynamic> list => list.isNotEmpty,
          _ => false,
        };
    final parts = [
      ('Phone', has('phone'), '/profile'),
      ('City', has('city'), '/profile'),
      ('Summary (your bio)', has('bio'), '/profile'),
      ('Field of study', has('field_of_study'), '/profile'),
      ('Skills', has('skills'), '/skills'),
      ('Interests', has('interests'), '/interests'),
      ('Personality', has('personality_type'), '/personality'),
      ('Career matches', has('top_careers'), '/careers'),
    ];
    return GlassCard(
      padding: const EdgeInsets.all(20),
      hoverable: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('On your resume',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.text)),
          const SizedBox(height: 4),
          Text(
            parts.every((p) => p.$2)
                ? 'Every part has data. Skills appear from 3 stars up.'
                : 'Tap a missing part to fill it in. Skills appear from 3 stars up.',
            style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (label, done, path) in parts)
                ActionChip(
                  avatar: Icon(done ? Icons.check_circle : Icons.add_circle_outline,
                      size: 18, color: done ? AppColors.success : AppColors.warning),
                  label: Text(label),
                  onPressed: () => context.go(path),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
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
              Icon(Icons.description_outlined, color: Colors.white, size: 26),
              SizedBox(width: 12),
              Flexible(
                child: Text(
                  'Resume Builder',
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
            'Auto-generated from your profile + assessment data. No typing required.',
            style: TextStyle(color: Colors.white70, fontSize: 15),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 600.ms).slideY(begin: 0.1);
  }
}

class _TemplateCard extends StatelessWidget {
  const _TemplateCard({
    required this.name,
    required this.description,
    required this.selected,
    required this.onTap,
    required this.preview,
  });
  final String name;
  final String description;
  final bool selected;
  final VoidCallback onTap;
  final Widget preview;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(20),
      onTap: onTap,
      borderGradient: selected
          ? AppGradients.aurora
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 0.72,
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF151A3D),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: preview,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.text,
                  ),
                ),
              ),
              if (selected)
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: const BoxDecoration(
                    gradient: AppGradients.aurora,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check,
                      color: Colors.white, size: 14),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            description,
            style: const TextStyle(
                color: AppColors.textMuted, fontSize: 13, height: 1.5),
          ),
        ],
      ),
    );
  }
}

/// Mini preview of classic template (fake, just visual)
class _ClassicPreview extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
              width: 110, height: 14, color: const Color(0xFF0F172A)),
          const SizedBox(height: 4),
          Container(
              width: 160, height: 6, color: const Color(0xFF94A3B8)),
          const SizedBox(height: 14),
          Container(width: 70, height: 8, color: const Color(0xFF4338CA)),
          const SizedBox(height: 6),
          _line(180),
          const SizedBox(height: 3),
          _line(170),
          const SizedBox(height: 3),
          _line(120),
          const SizedBox(height: 14),
          Container(width: 60, height: 8, color: const Color(0xFF4338CA)),
          const SizedBox(height: 6),
          _line(150),
          const SizedBox(height: 14),
          Container(width: 50, height: 8, color: const Color(0xFF4338CA)),
          const SizedBox(height: 6),
          _row(),
          const SizedBox(height: 3),
          _row(),
          const SizedBox(height: 3),
          _row(),
        ],
      ),
    );
  }

  Widget _line(double w) =>
      Container(width: w, height: 5, color: const Color(0xFFCBD5E1));
  Widget _row() => Row(children: [
        Container(width: 60, height: 5, color: const Color(0xFF334155)),
        const SizedBox(width: 8),
        Container(width: 80, height: 5, color: const Color(0xFFCBD5E1)),
      ]);
}

class _ModernPreview extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // Gradient sidebar
        Container(
          width: 70,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF4338CA), Color(0xFF7C3AED)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(width: 40, height: 7, color: Colors.white),
              const SizedBox(height: 16),
              for (int i = 0; i < 6; i++) ...[
                Container(
                    width: 50 - (i * 2).toDouble(),
                    height: 4,
                    color: Colors.white70),
                const SizedBox(height: 6),
              ],
            ],
          ),
        ),
        // White body
        Expanded(
          child: Container(
            color: Colors.white,
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                    width: 90, height: 13, color: const Color(0xFF0F172A)),
                const SizedBox(height: 4),
                Container(
                    width: 100, height: 5, color: const Color(0xFF94A3B8)),
                const SizedBox(height: 14),
                Container(
                    width: 60, height: 7, color: const Color(0xFF4338CA)),
                const SizedBox(height: 6),
                Container(
                    width: 130, height: 4, color: const Color(0xFFCBD5E1)),
                const SizedBox(height: 3),
                Container(
                    width: 110, height: 4, color: const Color(0xFFCBD5E1)),
                const SizedBox(height: 12),
                Container(
                    width: 70, height: 7, color: const Color(0xFF4338CA)),
                const SizedBox(height: 6),
                for (int i = 0; i < 4; i++) ...[
                  Container(
                      width: 120 - (i * 8).toDouble(),
                      height: 4,
                      color: const Color(0xFF334155)),
                  const SizedBox(height: 4),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/open_website.dart';
import '../../../shared/widgets/animated_counter.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/shimmer_box.dart';
import '../../../shared/widgets/tilt_card.dart';
import '../../../shared/widgets/why_this_match.dart';
import '../../recommendations/for_field.dart';
import '../certifications_models.dart';
import '../certifications_providers.dart';

/// Certifications Tracker (Phase 24).
class CertificationsScreen extends ConsumerStatefulWidget {
  const CertificationsScreen({super.key});
  @override
  ConsumerState<CertificationsScreen> createState() =>
      _CertificationsScreenState();
}

class _CertificationsScreenState extends ConsumerState<CertificationsScreen> {
  final _searchCtrl = TextEditingController();
  int _tab = 0; // 0=catalog, 1=my tracker

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 48),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Hero(),
              const SizedBox(height: 16),
              const _TransparencyBanner(),
              const SizedBox(height: 24),
              _TabBar(
                active: _tab,
                onTap: (i) => setState(() => _tab = i),
              ),
              const SizedBox(height: 24),
              if (_tab == 0) ...[
                ForFieldSection(
                  section: 'certifications',
                  hint: 'Live programs come from Coursera and Microsoft Learn. '
                      'See their websites for price and duration.',
                  grid: (items) => _CertGrid(
                    items: [for (final j in items) Certification.fromJson(j)],
                    matches: [for (final j in items) CertificationMatch.fromJson(j)],
                    whys: [for (final j in items) j['why_recommended'] as String],
                  ),
                ),
                const SizedBox(height: 36),
                const _Recommended(),
                const SizedBox(height: 36),
                const _SectionTitle('All certifications'),
                const SizedBox(height: 14),
                _CatalogView(searchCtrl: _searchCtrl),
              ] else
                _MyTrackerView(),
            ],
          ),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF10B981), Color(0xFF22D3EE)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.success.withValues(alpha: 0.35),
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
              Icon(Icons.verified_outlined, color: Colors.white, size: 26),
              SizedBox(width: 12),
              Flexible(
                child: Text(
                  'Certifications Tracker',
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
            '30 industry-recognized certifications. Plan, track and complete.',
            style: TextStyle(color: Colors.white70, fontSize: 15),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 600.ms).slideY(begin: 0.1);
  }
}

class _TransparencyBanner extends StatelessWidget {
  const _TransparencyBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.success.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.success.withValues(alpha: 0.4)),
      ),
      child: const Row(
        children: [
          Icon(Icons.verified_user_outlined,
              color: AppColors.success, size: 20),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              "All certifications are real. Click 'Visit Provider' to verify "
              'and enroll officially.',
              style: TextStyle(
                  color: AppColors.text,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: const TextStyle(
            color: AppColors.text,
            fontSize: 21,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4),
      );
}

/// The student's five best matches.
class _Recommended extends ConsumerWidget {
  const _Recommended();

  static String _subtitle(RecommendedCertifications? r) {
    if (r == null || r.items.isEmpty) {
      return 'Matched to your career, skill level, recognition and price.';
    }
    final careers = r.basedOn.join(', ');
    if (!r.hasCareerMatch) {
      return 'We have no certifications for $careers yet. These are '
          'well-recognized general options.';
    }
    return r.skillLevelUsed
        ? 'Based on $careers and your skill level.'
        : 'Based on $careers. Take the skills assessment to match your level too.';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(recommendedCertsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle('⭐ Recommended For You'),
        const SizedBox(height: 6),
        Text(
          _subtitle(async.valueOrNull),
          style: const TextStyle(
              color: AppColors.textMuted, fontSize: 13, height: 1.4),
        ),
        const SizedBox(height: 14),
        async.when(
          loading: () =>
              const ShimmerGrid(columns: 3, count: 3, cardHeight: 320),
          error: (e, _) => Text(e.toString(),
              style: const TextStyle(color: AppColors.danger)),
          data: (r) => r.items.isEmpty
              ? const GlassCard(
                  padding: EdgeInsets.all(32),
                  hoverable: false,
                  child: Center(
                    child: Text(
                      'Complete an assessment or add your field of study to '
                      'your profile to get matches.',
                      textAlign: TextAlign.center,
                      style:
                          TextStyle(color: AppColors.textMuted, height: 1.5),
                    ),
                  ),
                )
              : _CertGrid(
                  items: [for (final m in r.items) m.certification],
                  matches: r.items,
                ),
        ),
      ],
    );
  }
}

class _TabBar extends StatelessWidget {
  const _TabBar({required this.active, required this.onTap});
  final int active;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(6),
      hoverable: false,
      child: Row(
        children: [
          Expanded(child: _tab(0, 'Browse Catalog', Icons.explore_outlined)),
          Expanded(child: _tab(1, 'My Tracker', Icons.bookmark_rounded)),
        ],
      ),
    );
  }

  Widget _tab(int i, String label, IconData icon) {
    final selected = active == i;
    return GestureDetector(
      onTap: () => onTap(i),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          gradient: selected ? AppGradients.aurora : null,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: selected ? Colors.white : AppColors.textMuted,
              size: 16,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : AppColors.textMuted,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CatalogView extends ConsumerWidget {
  const _CatalogView({required this.searchCtrl});
  final TextEditingController searchCtrl;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(certCatalogProvider);
    final filter = ref.watch(certFilterProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GlassCard(
          padding: const EdgeInsets.all(18),
          hoverable: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: searchCtrl,
                decoration: const InputDecoration(
                  hintText: 'Search Google, AWS, PMP, CFA...',
                  prefixIcon: Icon(Icons.search),
                ),
                onSubmitted: (v) => ref
                    .read(certFilterProvider.notifier)
                    .state = filter.copyWith(query: v),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _chip('All', filter.level.isEmpty && !filter.freeOnly,
                      () => ref.read(certFilterProvider.notifier).state =
                          const CertFilter()),
                  _chip(
                    'Free only',
                    filter.freeOnly,
                    () => ref.read(certFilterProvider.notifier).state =
                        filter.copyWith(freeOnly: !filter.freeOnly),
                  ),
                  _chip(
                      'Beginner',
                      filter.level == 'beginner',
                      () => ref.read(certFilterProvider.notifier).state =
                          filter.copyWith(
                              level: filter.level == 'beginner'
                                  ? ''
                                  : 'beginner')),
                  _chip(
                      'Intermediate',
                      filter.level == 'intermediate',
                      () => ref.read(certFilterProvider.notifier).state =
                          filter.copyWith(
                              level: filter.level == 'intermediate'
                                  ? ''
                                  : 'intermediate')),
                  _chip(
                      'Advanced',
                      filter.level == 'advanced',
                      () => ref.read(certFilterProvider.notifier).state =
                          filter.copyWith(
                              level: filter.level == 'advanced'
                                  ? ''
                                  : 'advanced')),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        catalog.when(
          loading: () =>
              const ShimmerGrid(columns: 3, count: 6, cardHeight: 320),
          error: (e, _) => Text(e.toString(),
              style: const TextStyle(color: AppColors.danger)),
          data: (items) => _CertGrid(items: items),
        ),
      ],
    );
  }

  Widget _chip(String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          gradient: active ? AppGradients.aurora : null,
          color: active ? null : AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
              color: active ? Colors.transparent : AppColors.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : AppColors.textBody,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _MyTrackerView extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final myAsync = ref.watch(myCertsProvider);

    return myAsync.when(
      loading: () => const ShimmerGrid(columns: 3, count: 4, cardHeight: 220),
      error: (e, _) => Text(e.toString(),
          style: const TextStyle(color: AppColors.danger)),
      data: (data) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GlassCard(
              padding: const EdgeInsets.all(22),
              child: Wrap(
                spacing: 24,
                runSpacing: 12,
                children: [
                  _StatPill(
                      icon: Icons.inventory_2_outlined,
                      label: 'Tracked',
                      value: data.total,
                      color: AppColors.primaryBright),
                  _StatPill(
                      icon: Icons.bookmark_outline,
                      label: 'Planned',
                      value: data.planned,
                      color: AppColors.accentBright),
                  _StatPill(
                      icon: Icons.hourglass_empty_rounded,
                      label: 'In progress',
                      value: data.inProgress,
                      color: AppColors.warning),
                  _StatPill(
                      icon: Icons.verified,
                      label: 'Completed',
                      value: data.completed,
                      color: AppColors.success),
                  _StatPill(
                      icon: Icons.schedule,
                      label: 'Study hours',
                      value: data.totalHours,
                      color: AppColors.pinkBright),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (data.items.isEmpty)
              const GlassCard(
                padding: EdgeInsets.all(48),
                hoverable: false,
                child: Column(
                  children: [
                    Icon(Icons.bookmark_border,
                        size: 40, color: AppColors.textMuted),
                    SizedBox(height: 14),
                    Text(
                      'Your tracker is empty',
                      style: TextStyle(
                        color: AppColors.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Browse the catalog and add certifications to track.',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              )
            else
              _CertGrid(items: data.items),
          ],
        );
      },
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });
  final IconData icon;
  final String label;
  final int value;
  final Color color;
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 18),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedCounter(
              value: value,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.text,
                letterSpacing: -0.4,
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ],
    );
  }
}

class _CertGrid extends StatelessWidget {
  const _CertGrid({required this.items, this.matches, this.whys});
  final List<Certification> items;
  final List<CertificationMatch>? matches; // same order as items
  final List<String>? whys; // same order as items
  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const GlassCard(
        padding: EdgeInsets.all(40),
        hoverable: false,
        child: Center(
          child: Text('No certifications match these filters.',
              style: TextStyle(color: AppColors.textMuted)),
        ),
      );
    }
    return LayoutBuilder(builder: (c, cs) {
      final cols = cs.maxWidth >= 1100 ? 3 : (cs.maxWidth >= 720 ? 2 : 1);
      const gap = 18.0;
      final tileW = (cs.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (int i = 0; i < items.length; i++)
            SizedBox(
              key: ValueKey(items[i].slug),
              width: tileW,
              child: TiltCard(
                maxTilt: 5,
                child: _CertCard(c: items[i], match: matches?[i], why: whys?[i]),
              )
                  .animate()
                  .fadeIn(delay: (30 * i).ms, duration: 400.ms)
                  .slideY(begin: 0.1),
            ),
        ],
      );
    });
  }
}

class _CertCard extends ConsumerWidget {
  const _CertCard({required this.c, this.match, this.why});
  final Certification c;
  final CertificationMatch? match;
  final String? why; // reason in one sentence

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The catalog does not know what the student tracks; adding it again would reset it.
    final tracked = ref.watch(myCertsProvider).valueOrNull?.items ?? const [];
    final c = tracked.where((t) => t.slug == this.c.slug).firstOrNull ?? this.c;
    final color = _parseHexColor(c.logoColor);
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (match != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                gradient: AppGradients.aurora,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '${match!.percent}% match',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (c.isLive) LiveSource(c.liveSource),
          if (why != null) WhyRecommended(why!),
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: color.withValues(alpha: 0.4),
                      blurRadius: 12,
                      spreadRadius: -2,
                    ),
                  ],
                ),
                child: const Icon(Icons.verified,
                    color: Colors.white, size: 22),
              ),
              const Spacer(),
              if (c.level.isNotEmpty) _LevelBadge(level: c.level),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            c.name,
            style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: AppColors.text,
                letterSpacing: -0.2,
                height: 1.3),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            c.provider,
            style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 11.5,
                fontWeight: FontWeight.w600),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 14),
          if (c.isLive)
            Text(
              '${c.kind}. Price and duration: see website.',
              style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5),
            )
          else ...[
            Row(
              children: [
                _tag(Icons.schedule, '${c.hours}h'),
                const SizedBox(width: 6),
                _tag(Icons.date_range, '${c.durationMonths} mo'),
                const SizedBox(width: 6),
                if (c.isFree)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.successTint,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'FREE',
                      style: TextStyle(
                        color: AppColors.success,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  )
                else
                  Text(
                    '\$${c.costUsd}',
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.star_rounded,
                    size: 14, color: AppColors.warning),
                const SizedBox(width: 4),
                Text(
                  '${c.industryRecognition}/10 industry recognition',
                  style: const TextStyle(
                      color: AppColors.textMuted, fontSize: 11.5),
                ),
              ],
            ),
          ],
          if (match != null) ...[
            const SizedBox(height: 8),
            WhyThisMatch(reasons: match!.reasons),
          ],
          if (c.retired) ...[
            const SizedBox(height: 12),
            const Text(
              'No longer open to new candidates',
              style: TextStyle(
                  color: AppColors.warning,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700),
            ),
          ],
          if (c.status != null) ...[
            const SizedBox(height: 12),
            _StatusBar(status: c.status!, progress: c.progressPercent ?? 0),
          ],
          const SizedBox(height: 14),
          // The tracker holds certifications of our own catalog only.
          if (!c.isLive)
            SizedBox(
              width: double.infinity,
              child: c.status == null
                  ? GhostButton(
                      label: 'Add to tracker',
                      icon: Icons.bookmark_add_outlined,
                      height: 40,
                      onPressed: () async {
                        await ref
                            .read(certActionsProvider)
                            .add(c.slug, status: 'planned');
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Added "${c.name}" to tracker'),
                              backgroundColor: AppColors.success,
                            ),
                          );
                        }
                      },
                    )
                  : GradientButton(
                      label: c.status == 'completed'
                          ? '✓ Completed'
                          : 'Update progress',
                      icon: Icons.edit_outlined,
                      height: 40,
                      onPressed: () => showDialog<void>(
                        context: context,
                        builder: (_) => _ProgressDialog(cert: c),
                      ),
                    ),
            ),
          if (c.providerUrl.isNotEmpty) ...[
            const SizedBox(height: 10),
            GhostButton(
              label: '🔗 Visit Provider',
              fullWidth: true,
              height: 40,
              onPressed: () => openWebsite(context, c.providerUrl),
            ),
          ],
        ],
      ),
    );
  }

  Widget _tag(IconData icon, String text) {
    return Container(
      padding:
          const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: AppColors.textMuted),
          const SizedBox(width: 3),
          Text(
            text,
            style: const TextStyle(
                color: AppColors.textBody,
                fontSize: 10.5,
                fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  Color _parseHexColor(String hex) {
    try {
      final h = hex.replaceFirst('#', '');
      return Color(int.parse('FF$h', radix: 16));
    } catch (_) {
      return AppColors.primaryBright;
    }
  }
}

class _LevelBadge extends StatelessWidget {
  const _LevelBadge({required this.level});
  final String level;
  @override
  Widget build(BuildContext context) {
    final (color, text) = switch (level) {
      'beginner' => (AppColors.success, 'BEGINNER'),
      'intermediate' => (AppColors.warning, 'INTERMEDIATE'),
      'advanced' => (AppColors.pinkBright, 'ADVANCED'),
      _ => (AppColors.textMuted, level.toUpperCase()),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.status, required this.progress});
  final String status;
  final int progress;

  @override
  Widget build(BuildContext context) {
    final (color, label) = switch (status) {
      'planned' => (AppColors.accentBright, 'Planned'),
      'in_progress' => (AppColors.warning, 'In progress'),
      'completed' => (AppColors.success, 'Completed'),
      _ => (AppColors.textMuted, status),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const Spacer(),
            Text(
              '$progress%',
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: progress / 100,
            minHeight: 5,
            backgroundColor: AppColors.surfaceElevated,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ],
    );
  }
}

/// Status, progress and removal of a tracked certification.
class _ProgressDialog extends ConsumerStatefulWidget {
  const _ProgressDialog({required this.cert});
  final Certification cert;

  @override
  ConsumerState<_ProgressDialog> createState() => _ProgressDialogState();
}

class _ProgressDialogState extends ConsumerState<_ProgressDialog> {
  late String _status = widget.cert.status ?? 'planned';
  late double _progress = (widget.cert.progressPercent ?? 0).clamp(0, 95).toDouble();
  bool _busy = false;
  String? _error;

  Future<void> _run(Future<void> Function(CertActions actions) action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action(ref.read(certActionsProvider));
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e is ApiException ? e.message : 'Could not save. Please try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final slug = widget.cert.slug;
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(widget.cert.name, style: const TextStyle(fontSize: 17)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (value, label) in const [
                  ('planned', 'Planned'),
                  ('in_progress', 'In progress'),
                  ('completed', 'Completed'),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: _status == value,
                    onSelected: _busy ? null : (_) => setState(() => _status = value),
                  ),
              ],
            ),
            if (_status == 'in_progress') ...[
              const SizedBox(height: 18),
              Text('Progress: ${_progress.round()}%'),
              Slider(
                value: _progress,
                max: 95,
                divisions: 19,
                label: '${_progress.round()}%',
                onChanged: _busy ? null : (v) => setState(() => _progress = v),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: AppColors.danger)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => _run((a) => a.remove(slug)),
          child: const Text('Remove', style: TextStyle(color: AppColors.danger)),
        ),
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy
              ? null
              : () => _run((a) => a.add(slug,
                  status: _status,
                  progress: _status == 'in_progress' ? _progress.round() : 0)),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

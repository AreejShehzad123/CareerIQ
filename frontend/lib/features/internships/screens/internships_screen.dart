import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/animated_counter.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/shimmer_box.dart';
import '../../../shared/widgets/tilt_card.dart';
import '../internships_models.dart';
import '../internships_providers.dart';

/// Internship Board (Phase 17).
class InternshipsScreen extends ConsumerStatefulWidget {
  const InternshipsScreen({super.key});
  @override
  ConsumerState<InternshipsScreen> createState() => _InternshipsScreenState();
}

class _InternshipsScreenState extends ConsumerState<InternshipsScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final listAsync = ref.watch(internshipsListProvider);
    final statsAsync = ref.watch(internshipStatsProvider);
    final filter = ref.watch(internshipFilterProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 48),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Header(statsAsync: statsAsync),
              const SizedBox(height: 28),
              _Filters(
                searchCtrl: _searchCtrl,
                filter: filter,
                onChanged: (f) =>
                    ref.read(internshipFilterProvider.notifier).state = f,
              ),
              const SizedBox(height: 14),
              const _DataNote(),
              const SizedBox(height: 20),
              listAsync.when(
                loading: () => const ShimmerGrid(
                    columns: 3, count: 6, cardHeight: 360),
                error: (e, _) => Text(e.toString(),
                    style: const TextStyle(color: AppColors.danger)),
                data: (items) => _Grid(items: items),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tells visitors which internships are real and which are sample data.
class _DataNote extends StatelessWidget {
  const _DataNote();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: const Row(
        children: [
          Icon(Icons.info_outline, size: 16, color: AppColors.textMuted),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Live section shows real internships from the Himalayas API, '
              'refreshed every 6 hours. '
              'Featured section shows curated sample data.',
              style: TextStyle(
                  color: AppColors.textMuted, fontSize: 12.5, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.statsAsync});
  final AsyncValue<InternshipStats> statsAsync;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.success, Color(0xFF34D399)],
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.work_outline, color: Colors.white, size: 26),
              SizedBox(width: 12),
              Flexible(
                child: Text(
                  'Internship Board',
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
            'Live remote internships open to Pakistan + featured Pakistani companies.',
            style: TextStyle(color: Colors.white70, fontSize: 15),
          ),
          const SizedBox(height: 24),
          statsAsync.when(
            loading: () => const SizedBox(height: 40),
            error: (_, __) => const SizedBox(height: 40),
            data: (s) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${s.liveCount} Live | ${s.featuredCount} Featured',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 28,
                  runSpacing: 12,
                  children: [
                    _StatBit(label: 'Paid', value: s.paid),
                    _StatBit(label: 'Remote', value: s.remote),
                    _StatBit(label: 'Hybrid', value: s.hybrid),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 600.ms).slideY(begin: 0.1);
  }
}

class _StatBit extends StatelessWidget {
  const _StatBit({required this.label, required this.value});
  final String label;
  final int value;
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedCounter(
          value: value,
          style: const TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            letterSpacing: -0.6,
          ),
        ),
        const SizedBox(width: 8),
        Text(label,
            style: const TextStyle(color: Colors.white70, fontSize: 13)),
      ],
    );
  }
}

class _Filters extends StatelessWidget {
  const _Filters({
    required this.searchCtrl,
    required this.filter,
    required this.onChanged,
  });
  final TextEditingController searchCtrl;
  final InternshipFilter filter;
  final ValueChanged<InternshipFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(20),
      hoverable: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: searchCtrl,
            decoration: const InputDecoration(
              hintText: 'Search by title, company or location...',
              prefixIcon: Icon(Icons.search),
            ),
            onSubmitted: (v) => onChanged(filter.copyWith(query: v)),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _ChipGroup(
                label: 'Mode',
                selected: filter.mode,
                options: const {
                  '': 'All',
                  'onsite': 'Onsite',
                  'hybrid': 'Hybrid',
                  'remote': 'Remote',
                },
                onChanged: (v) => onChanged(filter.copyWith(mode: v)),
              ),
              _ToggleChip(
                label: 'Paid only',
                active: filter.paidOnly,
                onTap: () => onChanged(
                    filter.copyWith(paidOnly: !filter.paidOnly)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChipGroup extends StatelessWidget {
  const _ChipGroup({
    required this.label,
    required this.selected,
    required this.options,
    required this.onChanged,
  });
  final String label;
  final String selected;
  final Map<String, String> options;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text('$label:',
            style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 12.5,
                fontWeight: FontWeight.w600)),
        for (final e in options.entries)
          GestureDetector(
            onTap: () => onChanged(e.key),
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                gradient: selected == e.key ? AppGradients.aurora : null,
                color: selected == e.key ? null : AppColors.surfaceElevated,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                    color: selected == e.key
                        ? Colors.transparent
                        : AppColors.border),
              ),
              child: Text(
                e.value,
                style: TextStyle(
                  color:
                      selected == e.key ? Colors.white : AppColors.textBody,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ToggleChip extends StatelessWidget {
  const _ToggleChip(
      {required this.label, required this.active, required this.onTap});
  final String label;
  final bool active;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          gradient: active
              ? const LinearGradient(colors: [
                  AppColors.success,
                  Color(0xFF34D399)
                ])
              : null,
          color: active ? null : AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
              color: active ? Colors.transparent : AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              active ? Icons.check_circle : Icons.circle_outlined,
              color: active ? Colors.white : AppColors.textMuted,
              size: 14,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: active ? Colors.white : AppColors.textBody,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Grid extends StatelessWidget {
  const _Grid({required this.items});
  final List<Internship> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const GlassCard(
        padding: EdgeInsets.all(40),
        hoverable: false,
        child: Center(
          child: Text(
            'No internships match these filters.',
            style: TextStyle(color: AppColors.textMuted),
          ),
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
              width: tileW,
              child: TiltCard(
                maxTilt: 6,
                child: _InternshipCard(x: items[i]),
              )
                  .animate()
                  .fadeIn(delay: (40 * i).ms, duration: 400.ms)
                  .slideY(begin: 0.1),
            ),
        ],
      );
    });
  }
}

class _InternshipCard extends StatelessWidget {
  const _InternshipCard({required this.x});
  final Internship x;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _originBadge(),
              if (!x.isLive) _modeBadge('Sample', AppColors.textMuted),
              if (x.isRemote)
                _modeBadge('Remote', AppColors.accent)
              else if (x.isHybrid)
                _modeBadge('Hybrid', AppColors.warning)
              else
                _modeBadge('Onsite', AppColors.primaryBright),
              if (x.isPaid)
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [
                      AppColors.success,
                      Color(0xFF34D399)
                    ]),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.payments,
                          color: Colors.white, size: 11),
                      const SizedBox(width: 4),
                      Text(
                        x.isLive
                            ? x.salaryText
                            : 'PKR ${_fmtStipend(x.stipendPkr)}/mo',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                )
              else
                _modeBadge(x.isLive ? 'Pay not listed' : 'Unpaid',
                    AppColors.textMuted),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            x.title,
            style: const TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: AppColors.text,
                letterSpacing: -0.3,
                height: 1.3),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            x.company,
            style: const TextStyle(
                color: AppColors.primaryBright,
                fontSize: 13,
                fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.location_on_outlined,
                  size: 14, color: AppColors.textMuted),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  x.location,
                  style: const TextStyle(
                      color: AppColors.textMuted, fontSize: 12),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              if (x.durationMonths != null) ...[
                const Icon(Icons.calendar_today_outlined,
                    size: 12, color: AppColors.textMuted),
                const SizedBox(width: 6),
                Text(
                  '${x.durationMonths} months',
                  style: const TextStyle(
                      color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(width: 14),
              ],
              const Icon(Icons.hourglass_bottom_outlined,
                  size: 12, color: AppColors.textMuted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  x.deadline.isEmpty
                      ? 'No deadline listed'
                      : '${x.isLive ? 'Listed until' : 'Apply by'} ${x.deadline}',
                  style: const TextStyle(
                      color: AppColors.textMuted, fontSize: 12),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if (x.isLive && x.fetchedAt != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.update, size: 12, color: AppColors.textMuted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${updatedAgo(x.fetchedAt!)} · via ${x.source}',
                    style: const TextStyle(
                        color: AppColors.textMuted, fontSize: 12),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          if (x.requirements.isEmpty && x.responsibilities.isNotEmpty)
            Text(
              x.responsibilities,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: AppColors.textBody, fontSize: 12, height: 1.4),
            ),
          if (x.requirements.isNotEmpty) ...[
            const Text('Requirements',
                style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4)),
            const SizedBox(height: 6),
            for (final r in x.requirements.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('•  ',
                        style:
                            TextStyle(color: AppColors.primaryBright)),
                    Expanded(
                      child: Text(
                        r,
                        style: const TextStyle(
                            color: AppColors.textBody,
                            fontSize: 12,
                            height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: GradientButton(
              label: 'Apply now',
              icon: Icons.open_in_new,
              height: 42,
              onPressed: _applyUri == null ? null : () => _apply(context),
            ),
          ),
        ],
      ),
    );
  }

  /// Live links come from an external source, so only web addresses are opened.
  Uri? get _applyUri {
    final uri = Uri.tryParse(x.applicationUrl);
    final isWeb = uri != null && (uri.isScheme('https') || uri.isScheme('http'));
    return isWeb && uri.host.isNotEmpty ? uri : null;
  }

  Future<void> _apply(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    var opened = false;
    try {
      opened = await launchUrl(_applyUri!, mode: LaunchMode.externalApplication);
    } on Exception {
      opened = false;
    }
    if (!opened) {
      messenger.showSnackBar(const SnackBar(
          content: Text('Could not open the application page.')));
    }
  }

  Widget _originBadge() {
    final color = x.isLive ? AppColors.success : const Color(0xFF3B82F6);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, color: color, size: 8),
          const SizedBox(width: 5),
          Text(
            x.isLive ? 'LIVE' : 'FEATURED',
            style: TextStyle(
              color: x.isLive ? color : const Color(0xFF93C5FD),
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _modeBadge(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: color,
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      );

  String _fmtStipend(int v) {
    if (v >= 1000) return '${(v / 1000).round()}k';
    return '$v';
  }
}

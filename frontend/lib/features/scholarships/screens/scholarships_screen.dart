import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/open_website.dart';
import '../../../shared/widgets/animated_counter.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/gradient_text.dart';
import '../../../shared/widgets/shimmer_box.dart';
import '../../../shared/widgets/tilt_card.dart';
import '../../achievements/achievements_providers.dart';
import '../scholarships_models.dart';
import '../scholarships_providers.dart';

/// Scholarships Explorer (Phase 11).
class ScholarshipsScreen extends ConsumerStatefulWidget {
  const ScholarshipsScreen({super.key});
  @override
  ConsumerState<ScholarshipsScreen> createState() => _ScholarshipsScreenState();
}

class _ScholarshipsScreenState extends ConsumerState<ScholarshipsScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    trackActivity(ref.read(apiClientProvider), 'scholarship_view');
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final listAsync = ref.watch(scholarshipsListProvider);
    final statsAsync = ref.watch(scholarshipStatsProvider);
    final filter = ref.watch(scholarshipFilterProvider);

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 48),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Header(statsAsync: statsAsync),
              const SizedBox(height: 28),
              _SearchAndFilters(
                searchCtrl: _searchCtrl,
                filter: filter,
                onChanged: (f) =>
                    ref.read(scholarshipFilterProvider.notifier).state = f,
              ),
              const SizedBox(height: 16),
              const Text(
                'Live scholarships come from Scholars4Dev and are refreshed every 12 hours. '
                'Amounts and deadlines of the others are estimates. '
                'Always check the official website before you apply.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, height: 1.5),
              ),
              const SizedBox(height: 20),
              listAsync.when(
                loading: () => const ShimmerGrid(
                    columns: 3, count: 6, cardHeight: 340),
                error: (e, _) => _ErrorCard(message: e.toString()),
                data: (items) => _ResultsGrid(items: items),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ===================== HEADER =====================
class _Header extends StatelessWidget {
  const _Header({required this.statsAsync});
  final AsyncValue<ScholarshipStats> statsAsync;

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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.school_outlined, color: Colors.white, size: 26),
              SizedBox(width: 12),
              Flexible(
                child: Text(
                  'Scholarships Explorer',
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
            'Live and curated scholarships, local and international, for Pakistani students.',
            style: TextStyle(color: Colors.white70, fontSize: 15),
          ),
          const SizedBox(height: 24),
          statsAsync.when(
            loading: () => const SizedBox(height: 40),
            error: (_, __) => const SizedBox(height: 40),
            data: (s) => Wrap(
              spacing: 24,
              runSpacing: 16,
              children: [
                _StatChip(label: 'Total', value: s.total, color: Colors.white),
                if (s.live > 0)
                  _StatChip(label: 'Live now', value: s.live, color: Colors.white),
                _StatChip(
                    label: 'Fully funded',
                    value: s.fullyFunded,
                    color: Colors.white),
                _StatChip(
                    label: 'Pakistan-based',
                    value: s.local,
                    color: Colors.white),
                _StatChip(
                    label: 'International',
                    value: s.international,
                    color: Colors.white),
              ],
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 600.ms).slideY(begin: 0.1);
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip(
      {required this.label, required this.value, required this.color});
  final String label;
  final int value;
  final Color color;
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedCounter(
          value: value,
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            color: color,
            letterSpacing: -0.6,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: TextStyle(color: color.withValues(alpha: 0.8), fontSize: 13),
        ),
      ],
    );
  }
}

// ===================== SEARCH + FILTERS =====================
class _SearchAndFilters extends StatelessWidget {
  const _SearchAndFilters({
    required this.searchCtrl,
    required this.filter,
    required this.onChanged,
  });
  final TextEditingController searchCtrl;
  final ScholarshipFilter filter;
  final ValueChanged<ScholarshipFilter> onChanged;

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
            decoration: InputDecoration(
              hintText: 'Search by name, provider or country...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: searchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () {
                        searchCtrl.clear();
                        onChanged(filter.copyWith(query: ''));
                      },
                    )
                  : null,
            ),
            onSubmitted: (v) => onChanged(filter.copyWith(query: v)),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _FilterGroup(
                label: 'Level',
                selected: filter.level,
                options: const {
                  '': 'All',
                  'undergraduate': 'Undergraduate',
                  'masters': 'Masters',
                  'phd': 'PhD',
                },
                onChanged: (v) => onChanged(filter.copyWith(level: v)),
              ),
              _FilterGroup(
                label: 'Country',
                selected: filter.country,
                options: const {
                  '': 'All',
                  'Pakistan': 'Pakistan',
                  'US': 'USA',
                  'UK': 'UK',
                  'Germany': 'Germany',
                  'Japan': 'Japan',
                  'Australia': 'Australia',
                  'China': 'China',
                },
                onChanged: (v) => onChanged(filter.copyWith(country: v)),
              ),
              _FilterGroup(
                label: 'Funding',
                selected: filter.fundingType,
                options: const {
                  '': 'All',
                  'full': 'Fully funded',
                  'partial': 'Partial',
                },
                onChanged: (v) => onChanged(filter.copyWith(fundingType: v)),
              ),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(delay: 150.ms, duration: 500.ms);
  }
}

class _FilterGroup extends StatelessWidget {
  const _FilterGroup({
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
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: 8,
      children: [
        Text(
          '$label:',
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 8),
        for (final e in options.entries)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: _ChipButton(
              label: e.value,
              selected: selected == e.key,
              onTap: () => onChanged(e.key),
            ),
          ),
      ],
    );
  }
}

class _ChipButton extends StatelessWidget {
  const _ChipButton(
      {required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          gradient: selected ? AppGradients.aurora : null,
          color: selected ? null : AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color:
                selected ? Colors.transparent : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : AppColors.textBody,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

// ===================== RESULTS GRID =====================
class _ResultsGrid extends StatelessWidget {
  const _ResultsGrid({required this.items});
  final List<Scholarship> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const GlassCard(
        padding: EdgeInsets.all(40),
        hoverable: false,
        child: Column(
          children: [
            Icon(Icons.search_off,
                color: AppColors.textMuted, size: 40),
            SizedBox(height: 12),
            Text(
              'No scholarships match these filters.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 14.5),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth >= 1100 ? 3 : (c.maxWidth >= 720 ? 2 : 1);
      const gap = 18.0;
      final tileW = (c.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (int i = 0; i < items.length; i++)
            SizedBox(
              width: tileW,
              child: TiltCard(
                maxTilt: 6,
                child: _ScholarshipCard(s: items[i]),
              )
                  .animate()
                  .fadeIn(delay: (60 * i).ms, duration: 400.ms)
                  .slideY(begin: 0.1, curve: Curves.easeOut),
            ),
        ],
      );
    });
  }
}

class _ScholarshipCard extends StatelessWidget {
  const _ScholarshipCard({required this.s});
  final Scholarship s;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: s.isFullyFunded
                      ? AppColors.successTint
                      : AppColors.warningTint,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  s.isFullyFunded ? 'Fully Funded' : 'Partial',
                  style: TextStyle(
                    color: s.isFullyFunded
                        ? AppColors.success
                        : AppColors.warning,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              if (s.isLive) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.primaryTint,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'LIVE',
                    style: TextStyle(
                      color: AppColors.accentBright,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 12),
              const Spacer(),
              Icon(
                s.isLocal ? Icons.flag : Icons.public,
                color: AppColors.textMuted,
                size: 16,
              ),
              const SizedBox(width: 6),
              Flexible(
                flex: 4,
                child: Text(
                  s.country,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            s.name,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppColors.text,
              letterSpacing: -0.3,
              height: 1.25,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            s.provider,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              // Live ones describe their value in words, on their own page.
              if (s.amountUsd > 0) ...[
                const Icon(Icons.payments_outlined,
                    color: AppColors.accentBright, size: 16),
                const SizedBox(width: 6),
                GradientText(
                  '\$${_format(s.amountUsd)}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 12),
              ],
              const Icon(Icons.calendar_today_outlined,
                  color: AppColors.textMuted, size: 14),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  s.deadlineText.isNotEmpty
                      ? s.deadlineText
                      : (s.deadline.isEmpty ? '—' : s.deadline),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (s.level.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.primaryTint,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                s.levelLabel,
                style: const TextStyle(
                  color: AppColors.primaryBright,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Text(
            s.eligibility,
            style: const TextStyle(
              color: AppColors.textBody,
              fontSize: 12.5,
              height: 1.5,
            ),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          if (s.isLive && s.source.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('via ${s.source}',
                style: const TextStyle(color: AppColors.textSubtle, fontSize: 11.5)),
          ],
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: GradientButton(
              label: 'View details',
              icon: Icons.open_in_new,
              height: 42,
              onPressed: () => openWebsite(context, s.applicationUrl),
            ),
          ),
        ],
      ),
    );
  }

  String _format(int v) {
    if (v == 0) return '—';
    if (v >= 1000) {
      final k = (v / 1000).toStringAsFixed(v >= 10000 ? 0 : 1);
      return '${k}k';
    }
    return v.toString();
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message});
  final String message;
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
            style: const TextStyle(color: AppColors.text),
          ),
        ],
      ),
    );
  }
}

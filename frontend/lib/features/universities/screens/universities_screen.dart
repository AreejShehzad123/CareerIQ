import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/animated_counter.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/shimmer_box.dart';
import '../../../shared/widgets/tilt_card.dart';
import '../../../shared/widgets/why_this_match.dart';
import '../../achievements/achievements_providers.dart';
import '../../recommendations/for_field.dart';
import '../universities_models.dart';
import '../universities_providers.dart';

/// University Finder (Phase 12).
class UniversitiesScreen extends ConsumerStatefulWidget {
  const UniversitiesScreen({super.key});
  @override
  ConsumerState<UniversitiesScreen> createState() =>
      _UniversitiesScreenState();
}

class _UniversitiesScreenState extends ConsumerState<UniversitiesScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    trackActivity(ref.read(apiClientProvider), 'university_view');
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final listAsync = ref.watch(universitiesListProvider);
    final statsAsync = ref.watch(universityStatsProvider);
    final filter = ref.watch(universityFilterProvider);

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
              ForFieldSection(
                section: 'universities',
                hint: 'Chosen from the universities below whose programs we know. Fees are '
                    'estimates, so check the official website.',
                grid: (items) => _Grid(cards: [
                  for (final j in items)
                    _UniCard(
                      key: ValueKey('field-${j['slug']}'),
                      u: University.fromJson(j),
                      match: UniversityMatch.fromJson(j),
                      why: '${j['why_recommended']}\nProgram: ${j['matching_program']}',
                    ),
                ]),
              ),
              const SizedBox(height: 36),
              const _Recommended(),
              const SizedBox(height: 36),
              const _SectionTitle('All universities'),
              const SizedBox(height: 14),
              _Filters(
                searchCtrl: _searchCtrl,
                filter: filter,
                onChanged: (f) =>
                    ref.read(universityFilterProvider.notifier).state = f,
              ),
              const SizedBox(height: 24),
              listAsync.when(
                loading: () => const ShimmerGrid(
                    columns: 3, count: 6, cardHeight: 360),
                error: (e, _) => Text(e.toString(),
                    style: const TextStyle(color: AppColors.danger)),
                data: (items) => items.isEmpty
                    ? const _Notice('No universities match these filters.')
                    : _Grid(cards: [for (final u in items) _UniCard(u: u)]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.statsAsync});
  final AsyncValue<UniversityStats> statsAsync;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.accent, AppColors.accentDeep],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.accent.withValues(alpha: 0.35),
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
              Icon(Icons.account_balance_outlined,
                  color: Colors.white, size: 26),
              SizedBox(width: 12),
              Flexible(
                child: Text(
                  'University Finder',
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
            'Compare Pakistani universities by programs, fees, admission tests and sector.',
            style: TextStyle(color: Colors.white70, fontSize: 15),
          ),
          const SizedBox(height: 24),
          statsAsync.when(
            loading: () => const SizedBox(height: 40),
            error: (_, __) => const SizedBox(height: 40),
            data: (s) => Wrap(
              spacing: 28,
              runSpacing: 12,
              children: [
                _StatBit(label: 'Universities', value: s.total),
                _StatBit(label: 'Public', value: s.public),
                _StatBit(label: 'Private', value: s.private),
                _StatBit(
                    label: 'Provinces', value: s.provincesCovered),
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
              letterSpacing: -0.6),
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
  final UniversityFilter filter;
  final ValueChanged<UniversityFilter> onChanged;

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
              hintText: 'Search by name or city...',
              prefixIcon: Icon(Icons.search),
            ),
            onSubmitted: (v) => onChanged(filter.copyWith(query: v)),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _FilterGroup(
                label: 'Province',
                selected: filter.province,
                options: const {
                  '': 'All',
                  'Punjab': 'Punjab',
                  'Sindh': 'Sindh',
                  'Khyber Pakhtunkhwa': 'KPK',
                  'Federal': 'Federal',
                },
                onChanged: (v) => onChanged(filter.copyWith(province: v)),
              ),
              _FilterGroup(
                label: 'Sector',
                selected: filter.sector,
                options: const {
                  '': 'All',
                  'public': 'Public',
                  'private': 'Private',
                },
                onChanged: (v) => onChanged(filter.copyWith(sector: v)),
              ),
            ],
          ),
        ],
      ),
    );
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

class _Notice extends StatelessWidget {
  const _Notice(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => GlassCard(
        padding: const EdgeInsets.all(32),
        hoverable: false,
        child: Center(
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textMuted, height: 1.5),
          ),
        ),
      );
}

/// The student's five best matches, with the preferences that shape them.
class _Recommended extends ConsumerWidget {
  const _Recommended();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(recommendedUniversitiesProvider);
    final prefs = ref.watch(universityPreferencesProvider);
    final basedOn = async.valueOrNull?.basedOn ?? const <String>[];
    // From the latest value, so two quick clicks both count.
    final update = ref.read(universityPreferencesProvider.notifier).update;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle('⭐ Recommended For You'),
        const SizedBox(height: 6),
        Text(
          basedOn.isEmpty
              ? 'Set your preferences to see your best matches.'
              : 'Based on ${basedOn.join(', ')} and your preferences.',
          style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
        ),
        const SizedBox(height: 14),
        GlassCard(
          padding: const EdgeInsets.all(20),
          hoverable: false,
          child: Wrap(
            spacing: 24,
            runSpacing: 14,
            children: [
              _FilterGroup(
                label: 'Preferred province',
                selected: prefs.province ?? async.valueOrNull?.province ?? '',
                options: const {
                  '': 'Any',
                  'Punjab': 'Punjab',
                  'Sindh': 'Sindh',
                  'Khyber Pakhtunkhwa': 'KPK',
                  'Balochistan': 'Balochistan',
                  'Federal': 'Federal',
                },
                onChanged: (v) => update((p) => p.copyWith(province: v)),
              ),
              _FilterGroup(
                label: 'Yearly budget (PKR)',
                selected: '${prefs.budgetMax}',
                options: const {
                  '0': 'Any',
                  '100000': 'Up to 100k',
                  '200000': 'Up to 200k',
                  '400000': 'Up to 400k',
                  '800000': 'Up to 800k',
                },
                onChanged: (v) =>
                    update((p) => p.copyWith(budgetMax: int.parse(v))),
              ),
              _FilterGroup(
                label: 'Preferred sector',
                selected: prefs.sector,
                options: const {
                  '': 'Any',
                  'public': 'Public',
                  'private': 'Private',
                },
                onChanged: (v) => update((p) => p.copyWith(sector: v)),
              ),
              _FilterGroup(
                label: 'Need a hostel?',
                selected: prefs.needsHostel ? 'yes' : 'no',
                options: const {'no': 'No', 'yes': 'Yes'},
                onChanged: (v) =>
                    update((p) => p.copyWith(needsHostel: v == 'yes')),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        async.when(
          skipLoadingOnReload: true,
          loading: () =>
              const ShimmerGrid(columns: 3, count: 3, cardHeight: 360),
          error: (e, _) => Text(e.toString(),
              style: const TextStyle(color: AppColors.danger)),
          data: (r) => r.items.isEmpty
              ? const _Notice(
                  'Complete an assessment, add your field of study to your '
                  'profile, or choose a preference above to get matches.')
              : _Grid(cards: [
                  for (final m in r.items)
                    _UniCard(
                      key: ValueKey(m.university.slug),
                      u: m.university,
                      match: m,
                    ),
                ]),
        ),
      ],
    );
  }
}

class _Grid extends StatelessWidget {
  const _Grid({required this.cards});
  final List<Widget> cards;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth >= 1100 ? 3 : (c.maxWidth >= 720 ? 2 : 1);
      const gap = 18.0;
      final tileW = (c.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (int i = 0; i < cards.length; i++)
            SizedBox(
              key: cards[i].key,
              width: tileW,
              child: TiltCard(
                maxTilt: 6,
                child: cards[i],
              )
                  .animate()
                  .fadeIn(delay: (50 * i).ms, duration: 400.ms)
                  .slideY(begin: 0.1),
            ),
        ],
      );
    });
  }
}

class _UniCard extends StatelessWidget {
  const _UniCard({super.key, required this.u, this.match, this.why});
  final University u;
  final UniversityMatch? match;
  final String? why; // reason in one sentence

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(22),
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
          if (why != null) WhyRecommended(why!),
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: u.isPublic
                      ? const LinearGradient(colors: [
                          AppColors.accent,
                          AppColors.accentDeep
                        ])
                      : AppGradients.aurora,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Text(
                    u.short.length >= 3
                        ? u.short.substring(0, 3).toUpperCase()
                        : u.short.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      u.short,
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.text),
                    ),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined,
                            size: 12, color: AppColors.textMuted),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            u.city,
                            style: const TextStyle(
                                color: AppColors.textMuted, fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: u.isPublic
                      ? AppColors.accent.withValues(alpha: 0.2)
                      : AppColors.primaryTint,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  u.isPublic ? 'Public' : 'Private',
                  style: TextStyle(
                    color: u.isPublic
                        ? AppColors.accentBright
                        : AppColors.primaryBright,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            u.name,
            style: const TextStyle(
                color: AppColors.textBody,
                fontSize: 13,
                fontWeight: FontWeight.w500,
                height: 1.3),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 14),
          if (u.rankingQs != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  const Icon(Icons.workspace_premium_outlined,
                      size: 14, color: AppColors.warning),
                  const SizedBox(width: 6),
                  Text(
                    'QS World Rank: ${u.rankingQs}',
                    style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          Row(
            children: [
              const Icon(Icons.payments_outlined,
                  size: 14, color: AppColors.textMuted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'PKR ${u.feeRange}/year',
                  style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.assignment_outlined,
                  size: 14, color: AppColors.textMuted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  u.admissionTest,
                  style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final p in u.programs.take(4))
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Text(
                    p.replaceAll('_', ' '),
                    style: const TextStyle(
                        color: AppColors.textBody, fontSize: 10.5),
                  ),
                ),
              if (u.programs.length > 4)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.primaryTint,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '+${u.programs.length - 4}',
                    style: const TextStyle(
                        color: AppColors.primaryBright,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (u.hasHostel)
                _facility(u.hostelType.startsWith('Only')
                    ? '🏠 Hostel (${u.hostelType})'
                    : '🏠 Hostel'),
              if (u.hasScholarships) _facility('🎓 Scholarships'),
              if (u.hasTransport) _facility('🚌 Transport'),
              if (u.genderPolicy.isNotEmpty) _facility('👥 ${u.genderPolicy}'),
            ],
          ),
          if (match != null) ...[
            const SizedBox(height: 10),
            WhyThisMatch(reasons: match!.reasons),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: GhostButton(
              label: 'Visit website',
              icon: Icons.open_in_new,
              height: 40,
              onPressed: () => launchUrl(Uri.parse(u.website),
                  mode: LaunchMode.externalApplication),
            ),
          ),
        ],
      ),
    );
  }

  Widget _facility(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.success.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: const TextStyle(
            color: AppColors.success,
            fontSize: 11,
            fontWeight: FontWeight.w700),
      ),
    );
  }
}

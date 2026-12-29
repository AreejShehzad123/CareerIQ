import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/open_website.dart';
import '../../../shared/widgets/animated_counter.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/shimmer_box.dart';
import '../../../shared/widgets/tilt_card.dart';
import '../../../shared/widgets/why_this_match.dart';
import '../../recommendations/for_field.dart';
import '../events_models.dart';
import '../events_providers.dart';

/// Career Events Calendar (Phase 20).
class EventsScreen extends ConsumerWidget {
  const EventsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listAsync = ref.watch(eventsListProvider);
    final statsAsync = ref.watch(eventStatsProvider);
    final filter = ref.watch(eventFilterProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 48),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Hero(statsAsync: statsAsync),
              const SizedBox(height: 16),
              const _TransparencyBanner(),
              const SizedBox(height: 28),
              ForFieldSection(
                section: 'events',
                hint: 'Live events come from dev.events and WikiCFP. Many are abroad.',
                grid: (items) => _Grid(cards: [
                  for (final j in items)
                    _EventCard(
                      e: Event.fromJson(j),
                      match: EventMatch.fromJson(j),
                      why: j['why_recommended'] as String?,
                    ),
                ]),
              ),
              const SizedBox(height: 36),
              const _Recommended(),
              const SizedBox(height: 36),
              const _SectionTitle('All upcoming events'),
              const SizedBox(height: 14),
              _Filters(
                filter: filter,
                onChanged: (f) =>
                    ref.read(eventFilterProvider.notifier).state = f,
              ),
              const SizedBox(height: 24),
              listAsync.when(
                loading: () => const ShimmerGrid(
                    columns: 3, count: 6, cardHeight: 320),
                error: (e, _) => Text(e.toString(),
                    style: const TextStyle(color: AppColors.danger)),
                data: (items) => items.isEmpty
                    ? const _Notice('No events match these filters.')
                    : _Grid(cards: [for (final i in items) _EventCard(e: i)]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.statsAsync});
  final AsyncValue<EventStats> statsAsync;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.pink, AppColors.pinkBright],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.pink.withValues(alpha: 0.35),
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
              Icon(Icons.event_outlined, color: Colors.white, size: 26),
              SizedBox(width: 12),
              Flexible(
                child: Text(
                  'Career Events Calendar',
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
            'Career fairs, hackathons, open houses and workshops across Pakistan.',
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
                _StatBit(label: 'Upcoming events', value: s.total),
                _StatBit(label: 'Free', value: s.free),
                _StatBit(label: 'Online', value: s.online),
                _StatBit(label: 'Confirmed dates', value: s.confirmed),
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
  const _Filters({required this.filter, required this.onChanged});
  final EventFilter filter;
  final ValueChanged<EventFilter> onChanged;
  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(18),
      hoverable: false,
      child: Wrap(
        spacing: 24,
        runSpacing: 14,
        children: [
          _ChipGroup(
            label: 'Type',
            selected: filter.type,
            options: const {
              '': 'All',
              'career_fair': 'Career Fair',
              'hackathon': 'Hackathon',
              'workshop': 'Workshop',
              'webinar': 'Webinar',
              'open_house': 'Open House',
              'conference': 'Conference',
              'competition': 'Competition',
              'networking': 'Networking',
              'seminar': 'Seminar',
            },
            onChanged: (v) => onChanged(filter.copyWith(type: v)),
          ),
          _ChipGroup(
            label: 'Location',
            selected: filter.location,
            options: const {
              '': 'All cities',
              'online': 'Online',
              'Islamabad': 'Islamabad',
              'Lahore': 'Lahore',
              'Karachi': 'Karachi',
            },
            onChanged: (v) => onChanged(filter.copyWith(location: v)),
          ),
          _ChipGroup(
            label: 'Cost',
            selected: filter.cost,
            options: const {'': 'All', 'free': 'Free only', 'paid': 'Paid'},
            onChanged: (v) => onChanged(filter.copyWith(cost: v)),
          ),
          _ChipGroup(
            label: 'Date',
            selected: filter.range,
            options: const {
              '': 'Upcoming',
              'month': 'This Month',
              '3months': 'Next 3 Months',
            },
            onChanged: (v) => onChanged(filter.copyWith(range: v)),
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
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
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
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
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
        color: AppColors.accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.4)),
      ),
      child: const Text(
        'ℹ️ Events are curated from real Pakistani organizations and '
        'universities. Dates are approximate — click \'Register Now\' to '
        'verify current schedule and sign up on the official website.',
        style: TextStyle(
            color: AppColors.text,
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            height: 1.45),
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

/// The student's five best upcoming matches.
class _Recommended extends ConsumerWidget {
  const _Recommended();

  static String _subtitle(RecommendedEvents? r) {
    if (r == null || r.items.isEmpty) {
      return 'Matched to your career, city, dates and cost.';
    }
    final signals = [
      if (r.basedOn.isNotEmpty) r.basedOn.join(', '),
      if (r.city.isNotEmpty) 'your city (${r.city})',
    ].join(' and ');
    return r.city.isEmpty
        ? 'Based on $signals. Add your city to your profile to find events near you.'
        : 'Based on $signals.';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(recommendedEventsProvider);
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
              ? const _Notice(
                  'Complete an assessment, or add your field of study or city '
                  'to your profile, to get matches.')
              : _Grid(cards: [
                  for (final (i, m) in r.items.indexed)
                    _EventCard(e: m.event, match: m, rank: i),
                ]),
        ),
      ],
    );
  }
}

class _Grid extends StatelessWidget {
  const _Grid({required this.cards});
  final List<_EventCard> cards;
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (c, cs) {
      final cols = cs.maxWidth >= 1100 ? 3 : (cs.maxWidth >= 720 ? 2 : 1);
      const gap = 18.0;
      final tileW = (cs.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (int i = 0; i < cards.length; i++)
            SizedBox(
              key: ValueKey(cards[i].e.slug),
              width: tileW,
              child: TiltCard(
                maxTilt: 5,
                child: cards[i],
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

class _EventCard extends StatelessWidget {
  const _EventCard({required this.e, this.match, this.rank, this.why});
  final Event e;
  final EventMatch? match;
  final int? rank; // position among the matches, 0 = best
  final String? why; // reason in one sentence

  static const _medals = ['🥇 ', '🥈 ', '🥉 '];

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
                '${rank != null && rank! < _medals.length ? _medals[rank!] : ''}'
                '${match!.percent}% match',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (e.liveSource.isNotEmpty) LiveSource(e.liveSource),
          if (why != null) WhyRecommended(why!),
          Row(
            children: [
              if (!e.isOngoing) ...[
                _DatePill(dateIso: e.startDate),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  e.isOngoing
                      ? 'All year round'
                      : '${e.dateConfirmed ? 'Confirmed date' : 'Approximate date'}'
                          '\n${e.startDate.split('-').first}',
                  style: TextStyle(
                    color: e.dateConfirmed
                        ? AppColors.success
                        : AppColors.textMuted,
                    fontSize: 11.5,
                    height: 1.4,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _TypePill(type: e.type),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            e.title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppColors.text,
              letterSpacing: -0.3,
              height: 1.3,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          if (e.organizer.isNotEmpty)
            Text(
              e.organizer,
              style: const TextStyle(
                color: AppColors.primaryBright,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                e.isOnline ? Icons.language : Icons.location_on_outlined,
                size: 14,
                color: AppColors.textMuted,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  e.isOnline ? 'Online' : e.place,
                  style: const TextStyle(
                      color: AppColors.textMuted, fontSize: 12),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            e.description,
            style: const TextStyle(
                color: AppColors.textBody, fontSize: 12.5, height: 1.5),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _chip(
                e.isFree ? 'FREE' : (e.cost == 'Paid' ? 'Paid' : 'Cost: see website'),
                e.isFree ? AppColors.success : AppColors.warning,
              ),
              for (final t in e.tags) _chip(t, AppColors.textMuted),
            ],
          ),
          if (match != null) ...[
            const SizedBox(height: 8),
            WhyThisMatch(reasons: match!.reasons),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: GradientButton(
              label: '🎟️ Register Now',
              height: 42,
              onPressed: () => openWebsite(context, e.registrationUrl),
            ),
          ),
          if (!e.isOngoing) ...[
            const SizedBox(height: 10),
            GhostButton(
              label: 'Add to Calendar',
              icon: Icons.calendar_month_outlined,
              fullWidth: true,
              height: 40,
              onPressed: () => openWebsite(context, e.calendarUrl.toString()),
            ),
          ],
        ],
      ),
    );
  }

  Widget _chip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _DatePill extends StatelessWidget {
  const _DatePill({required this.dateIso});
  final String dateIso;

  @override
  Widget build(BuildContext context) {
    final parts = dateIso.split('-');
    final day = parts.length >= 3 ? parts[2] : '--';
    final month = parts.length >= 2 ? _monthShort(int.tryParse(parts[1]) ?? 1) : '';
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        gradient: AppGradients.aurora,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Text(
            day,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w900,
              height: 1.0,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            month,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  String _monthShort(int m) {
    const names = [
      'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN',
      'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'
    ];
    if (m < 1 || m > 12) return '---';
    return names[m - 1];
  }
}

class _TypePill extends StatelessWidget {
  const _TypePill({required this.type});
  final String type;
  @override
  Widget build(BuildContext context) {
    final color = switch (type) {
      'hackathon' => AppColors.pink,
      'career_fair' => AppColors.primaryBright,
      'conference' => AppColors.accent,
      'workshop' => AppColors.warning,
      'webinar' => AppColors.success,
      'open_house' => AppColors.accentBright,
      _ => AppColors.textMuted,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        type.replaceAll('_', ' ').toUpperCase(),
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

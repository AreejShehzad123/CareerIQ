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
import '../../achievements/achievements_providers.dart';
import '../mentors_models.dart';
import '../mentors_providers.dart';

/// Mentorship Marketplace (Phase 23).
class MentorsScreen extends ConsumerStatefulWidget {
  const MentorsScreen({super.key});
  @override
  ConsumerState<MentorsScreen> createState() => _MentorsScreenState();
}

class _MentorsScreenState extends ConsumerState<MentorsScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final listAsync = ref.watch(mentorsListProvider);
    final statsAsync = ref.watch(mentorStatsProvider);
    final filter = ref.watch(mentorFilterProvider);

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
              const _Recommended(),
              const SizedBox(height: 36),
              const _SectionTitle('All mentors'),
              const SizedBox(height: 14),
              _Filters(
                searchCtrl: _searchCtrl,
                filter: filter,
                onChanged: (f) =>
                    ref.read(mentorFilterProvider.notifier).state = f,
              ),
              const SizedBox(height: 24),
              listAsync.when(
                loading: () => const ShimmerGrid(
                    columns: 3, count: 6, cardHeight: 360),
                error: (e, _) => Text(e.toString(),
                    style: const TextStyle(color: AppColors.danger)),
                data: (items) => items.isEmpty
                    ? const _Notice('No mentors match your search.')
                    : _Grid(cards: [for (final i in items) _MentorCard(m: i)]),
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
  final AsyncValue<MentorStats> statsAsync;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFEC4899), Color(0xFF8B5CF6)],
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
              Icon(Icons.handshake_outlined, color: Colors.white, size: 26),
              SizedBox(width: 12),
              Flexible(
                child: Text(
                  'Mentorship Marketplace',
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
            'Pakistani professionals in tech, business, finance, design and data.',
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
                _StatBit(label: 'Expert Mentors', value: s.totalMentors),
                _StatBit(label: 'Verified Public Profiles', value: s.verifiedMentors),
                _StatBit(label: 'Available now', value: s.availableNow),
                _StatBit(label: 'Free sessions', value: s.freeMentors),
                _StatBit(label: 'Sessions (sample data)', value: s.sessionsDelivered),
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
  final MentorFilter filter;
  final ValueChanged<MentorFilter> onChanged;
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
              hintText: 'Search by name, company, or role...',
              prefixIcon: Icon(Icons.search),
            ),
            onSubmitted: (v) => onChanged(filter.copyWith(query: v.trim())),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text('Expertise:',
                  style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600)),
              for (final MapEntry(key: value, value: label) in const {
                '': 'All',
                'tech': 'Tech',
                'business': 'Business',
                'finance': 'Finance',
                'design': 'Design',
                'data': 'Data',
              }.entries)
                _FilterChip(
                  label: label,
                  selected: filter.category == value,
                  onTap: () => onChanged(filter.copyWith(category: value)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip(
      {required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
        decoration: BoxDecoration(
          gradient: selected ? AppGradients.aurora : null,
          color: selected ? null : AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
              color: selected ? Colors.transparent : AppColors.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : AppColors.textBody,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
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
        'ℹ️ CareerIQ features Verified Public Profiles (real Pakistani public figures '
        'you can connect with directly on LinkedIn) and Sample Profiles '
        '(representative mentors — click \'Find Real Mentors Like This\' to '
        'search for similar professionals). Production version will integrate '
        'with ADPList and direct partnerships with Pakistani alumni networks '
        'for verified mentor onboarding.',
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

/// The student's three best mentors.
class _Recommended extends ConsumerWidget {
  const _Recommended();

  static String _subtitle(RecommendedMentors? r) {
    final signals = [
      if (r != null && r.fieldOfStudy.isNotEmpty) 'your field (${r.fieldOfStudy})',
      if (r != null && r.basedOn.isNotEmpty) r.basedOn.join(', '),
    ];
    return signals.isEmpty
        ? 'Matched to your field of study and career.'
        : 'Based on ${signals.join(' and ')}.';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(recommendedMentorsProvider);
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
              const ShimmerGrid(columns: 3, count: 3, cardHeight: 360),
          error: (e, _) => Text(e.toString(),
              style: const TextStyle(color: AppColors.danger)),
          data: (r) => r.items.isEmpty
              ? _Notice(r.needsInfo
                  ? 'Complete an assessment, or add your field of study to '
                      'your profile, to get matches.'
                  : 'We don\'t have a mentor for your field yet. You can still '
                      'browse all mentors below.')
              : _Grid(cards: [
                  for (final (i, m) in r.items.indexed)
                    _MentorCard(m: m.mentor, match: m, rank: i),
                ]),
        ),
      ],
    );
  }
}

class _Grid extends StatelessWidget {
  const _Grid({required this.cards});
  final List<_MentorCard> cards;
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
              key: ValueKey(cards[i].m.slug),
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

class _MentorCard extends StatelessWidget {
  const _MentorCard({required this.m, this.match, this.rank = 0});
  final Mentor m;
  final MentorMatch? match;
  final int rank; // position among the matches, 0 = best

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
                '${rank < _medals.length ? _medals[rank] : ''}'
                '${match!.percent}% MATCH',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(height: 14),
          ],
          Row(
            children: [
              Stack(
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      gradient: AppGradients.aurora,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.4),
                          blurRadius: 16,
                          spreadRadius: -2,
                        ),
                      ],
                    ),
                    child: Center(
                      child: Text(
                        m.imageInitial,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 20,
                        ),
                      ),
                    ),
                  ),
                  if (m.available)
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          color: Colors.greenAccent.shade400,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.surface,
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      m.name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.text,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      m.role,
                      style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      m.company,
                      style: const TextStyle(
                          color: AppColors.primaryBright,
                          fontSize: 12,
                          fontWeight: FontWeight.w700),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(Icons.location_on_outlined,
                  size: 12, color: AppColors.textMuted),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  m.city,
                  style: const TextStyle(
                      color: AppColors.textMuted, fontSize: 11.5),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if (m.rating != null) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.star_rounded,
                    size: 14, color: AppColors.warning),
                const SizedBox(width: 4),
                Text(
                  '${m.rating!.toStringAsFixed(1)} (${m.sessionsCount} sessions)',
                  style: const TextStyle(
                      color: AppColors.textMuted, fontSize: 11.5),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          _StatusBadge(verified: m.isVerified),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.primaryTint,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              m.mentorshipFocus,
              style: const TextStyle(
                color: AppColors.primaryBright,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            m.bio,
            style: const TextStyle(
                color: AppColors.textBody, fontSize: 12.5, height: 1.5),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 10),
          const Text('Expertise',
              style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final e in m.expertise.take(4))
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Text(
                    e,
                    style: const TextStyle(
                        color: AppColors.textBody, fontSize: 10.5),
                  ),
                ),
            ],
          ),
          if (match != null) ...[
            const SizedBox(height: 8),
            WhyThisMatch(reasons: match!.reasons),
          ],
          const SizedBox(height: 16),
          if (m.isVerified) ...[
            GradientButton(
              label: '🔗 View LinkedIn Profile',
              fullWidth: true,
              height: 42,
              onPressed: () => _openLinkedIn(context),
            ),
            const SizedBox(height: 8),
            const Text(
              'Featured public Pakistani professional. Not affiliated with '
              'CareerIQ. For educational FYP demonstration only. Production '
              'version will require explicit mentor permissions.',
              style: TextStyle(
                  color: AppColors.textMuted, fontSize: 11, height: 1.4),
            ),
          ] else ...[
            GradientButton(
              label: '📅 Book Session',
              fullWidth: true,
              height: 42,
              onPressed: () => _bookSample(context),
            ),
            const SizedBox(height: 10),
            GhostButton(
              label: '🔍 Find Real Mentors Like This',
              fullWidth: true,
              height: 40,
              onPressed: () => _openLinkedIn(context),
            ),
          ],
        ],
      ),
    );
  }

  void _openLinkedIn(BuildContext context) {
    final api = ProviderScope.containerOf(context, listen: false).read(apiClientProvider);
    trackActivity(api, 'mentor_view', item: m.slug);
    openWebsite(context, m.linkedinUrl);
  }

  /// A sample mentor is not a person, so there is nobody to book.
  void _bookSample(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('This is a sample profile'),
        content: Text(
          '${m.name} shows what a CareerIQ mentor could look like, so sessions '
          'can\'t be booked yet. You can look for real professionals with a '
          'similar background on LinkedIn.',
          style: const TextStyle(color: AppColors.textBody, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(),
            child: const Text('Close'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(dialog).pop();
              _openLinkedIn(context);
            },
            child: const Text('Search LinkedIn'),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.verified});
  final bool verified;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: verified ? AppColors.successTint : AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
            color: verified
                ? AppColors.success.withValues(alpha: 0.5)
                : AppColors.border),
      ),
      child: Text(
        verified ? '✓ Verified Public Profile' : 'ℹ️ Sample Profile',
        style: TextStyle(
          color: verified ? AppColors.success : AppColors.textMuted,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

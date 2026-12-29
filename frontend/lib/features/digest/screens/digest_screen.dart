import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/expanded_when.dart';
import '../../../shared/widgets/shimmer_box.dart';
import '../digest_models.dart';
import '../digest_providers.dart';
import '../widgets/digest_cards.dart';

/// Daily Career Digest (Phase 25).
class DigestScreen extends ConsumerStatefulWidget {
  const DigestScreen({super.key});

  @override
  ConsumerState<DigestScreen> createState() => _DigestScreenState();
}

class _DigestScreenState extends ConsumerState<DigestScreen> {
  Timer? _nextDay;

  @override
  void dispose() {
    _nextDay?.cancel();
    super.dispose();
  }

  void _refresh() {
    ref.invalidate(digestProvider);
    ref.invalidate(dailyQuoteProvider);
    ref.invalidate(dailyFactProvider);
  }

  /// Loads the new content when the day changes while the page is open.
  void _scheduleNextDay(DateTime? at) {
    _nextDay?.cancel();
    if (at == null) return;
    final wait = at.difference(DateTime.now()) + const Duration(seconds: 5);
    // A device clock that runs ahead must not cause a stream of requests.
    const shortest = Duration(minutes: 5);
    _nextDay = Timer(wait.isNegative ? shortest : wait, _refresh);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(digestProvider, (_, next) {
      if (!next.isLoading && next.hasValue) _scheduleNextDay(next.requireValue.nextUpdateAt);
    });
    final async = ref.watch(digestProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 48),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: async.when(
            loading: () => const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ShimmerBox(width: double.infinity, height: 180, radius: 22),
                SizedBox(height: 20),
                ShimmerBox(width: double.infinity, height: 240, radius: 20),
                SizedBox(height: 20),
                ShimmerBox(width: double.infinity, height: 140, radius: 20),
              ],
            ),
            error: (e, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.toString(), style: const TextStyle(color: AppColors.danger)),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Try again'),
                ),
              ],
            ),
            data: (d) => _Body(digest: d),
          ),
        ),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.digest});
  final DailyDigest digest;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quote = ref.watch(dailyQuoteProvider).valueOrNull;
    final fact = ref.watch(dailyFactProvider).valueOrNull;
    final updates = [digest.updatedAt, quote?.updatedAt, fact?.updatedAt].whereType<DateTime>();
    final updatedAt = updates.isEmpty ? null : updates.reduce((a, b) => a.isAfter(b) ? a : b);
    final fieldTip = digest.fieldTip;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DigestHero(date: digest.date, updatedAt: updatedAt)
            .animate()
            .fadeIn(duration: 600.ms)
            .slideY(begin: 0.1),
        const SizedBox(height: 24),
        _FadeSwap(
          id: digest.tipOfDay.id,
          child: TipOfDayCard(tip: digest.tipOfDay),
        ).animate().fadeIn(delay: 150.ms, duration: 500.ms).slideY(begin: 0.08),
        const SizedBox(height: 18),
        if (fieldTip != null) ...[
          _FadeSwap(
            id: fieldTip.tip.id,
            child: TipRow(
              tip: fieldTip.tip,
              label: 'FOR YOUR FIELD: ${fieldTip.label.toUpperCase()}',
            ),
          ).animate().fadeIn(delay: 220.ms, duration: 500.ms),
          const SizedBox(height: 6),
        ],
        LayoutBuilder(builder: (c, cs) {
          final wide = cs.maxWidth >= 720;
          return Flex(
            direction: wide ? Axis.horizontal : Axis.vertical,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExpandedWhen(
                wide: wide,
                child: _FadeSwap(
                  id: quote?.body,
                  child: quote == null ? const _LoadingCard() : QuoteCard(quote: quote),
                ),
              ),
              SizedBox(width: wide ? 18 : 0, height: wide ? 0 : 18),
              ExpandedWhen(
                wide: wide,
                child: _FadeSwap(
                  id: fact?.body,
                  child: fact == null ? const _LoadingCard() : FactCard(fact: fact),
                ),
              ),
            ],
          );
        }),
        const SizedBox(height: 28),
        const _SectionTitle('More Tips for This Week'),
        const SizedBox(height: 16),
        for (final (i, tip) in digest.weeklyTips.indexed)
          TipRow(key: ValueKey('week-${tip.id}'), tip: tip)
              .animate()
              .fadeIn(delay: (300 + i * 100).ms, duration: 400.ms)
              .slideX(begin: 0.1),
        const SizedBox(height: 16),
        const _SavedTips(),
        const SizedBox(height: 28),
        DigestSources(quote: quote, fact: fact),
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
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: AppColors.text,
          letterSpacing: -0.4,
        ),
      );
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard();

  @override
  Widget build(BuildContext context) =>
      const ShimmerBox(width: double.infinity, height: 170, radius: 20);
}

/// Fades from the old content to the new one when [id] changes.
class _FadeSwap extends StatelessWidget {
  const _FadeSwap({required this.id, required this.child});
  final String? id;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 450),
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.topLeft,
          children: [...previous, if (current != null) current],
        ),
        child: KeyedSubtree(key: ValueKey(id), child: child),
      );
}

class _SavedTips extends ConsumerStatefulWidget {
  const _SavedTips();

  @override
  ConsumerState<_SavedTips> createState() => _SavedTipsState();
}

class _SavedTipsState extends ConsumerState<_SavedTips> {
  static const _shortList = 3;
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(savedTipsProvider);
    final tips = saved.valueOrNull ?? const <DigestTip>[];
    const hint = TextStyle(color: AppColors.textMuted, fontSize: 13.5, height: 1.5);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(tips.isEmpty ? 'My Saved Tips' : 'My Saved Tips (${tips.length})'),
        const SizedBox(height: 16),
        if (saved.isLoading && !saved.hasValue)
          const ShimmerBox(width: double.infinity, height: 80, radius: 16)
        else if (saved.hasError && !saved.hasValue) ...[
          const Text('Your saved tips could not be loaded.', style: hint),
          TextButton(
            onPressed: () => ref.invalidate(savedTipsProvider),
            child: const Text('Try again'),
          ),
        ] else if (tips.isEmpty)
          const Text('Tap the heart on any tip to keep it here.', style: hint)
        else ...[
          for (final tip in _showAll ? tips : tips.take(_shortList))
            TipRow(key: ValueKey('saved-${tip.id}'), tip: tip),
          if (tips.length > _shortList)
            TextButton(
              onPressed: () => setState(() => _showAll = !_showAll),
              child: Text(_showAll ? 'Show fewer' : 'Show all ${tips.length}'),
            ),
        ],
      ],
    );
  }
}

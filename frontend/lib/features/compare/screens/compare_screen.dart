import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/layout/app_card.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/gradient_text.dart';
import '../compare_models.dart';
import '../compare_providers.dart';

/// Career Comparison Tool (Phase 19).
class CompareScreen extends ConsumerStatefulWidget {
  const CompareScreen({super.key});

  @override
  ConsumerState<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends ConsumerState<CompareScreen> {
  final _resultsKey = GlobalKey();

  /// The user tried to add a career to a full selection.
  bool _limitReached = false;

  void _select(List<String> slugs) {
    setState(() => _limitReached = false);
    ref.read(selectedCareerSlugsProvider.notifier).state = slugs;
  }

  void _toggle(String slug) {
    final selected = ref.read(selectedCareerSlugsProvider);
    if (selected.contains(slug)) {
      _select([for (final s in selected) if (s != slug) s]);
    } else if (selected.length < maxComparedCareers) {
      _select([...selected, slug]);
    } else {
      setState(() => _limitReached = true);
    }
  }

  void _compare() {
    ref.read(comparedCareerSlugsProvider.notifier).state = ref.read(selectedCareerSlugsProvider);
    // Asks the server again when the same careers were compared before.
    ref.invalidate(comparisonProvider);
    _showResults();
  }

  /// The results are below the long career list, so bring them into view.
  void _showResults() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _resultsKey.currentContext;
      if (!mounted || target == null) return;
      Scrollable.ensureVisible(target,
          duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
    });
  }

  @override
  Widget build(BuildContext context) {
    final selected = ref.watch(selectedCareerSlugsProvider);
    final compared = ref.watch(comparedCareerSlugsProvider);
    final comparison = ref.watch(comparisonProvider);
    final popular = ref.watch(popularPairsProvider);
    final careers = ref.watch(allCareersProvider);
    final showsResults = selected.length >= 2 && listEquals(selected, compared);

    // The finished table is taller than the spinner, so the page can only now scroll to it.
    ref.listen(comparisonProvider, (_, next) {
      if (!next.isLoading && next.hasValue && next.requireValue.isNotEmpty) _showResults();
    });

    final side = MediaQuery.sizeOf(context).width < 600 ? 16.0 : 24.0;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(side, 28, side, 48),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1250),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Hero().animate().fadeIn(duration: 600.ms).slideY(begin: 0.1),
                    const SizedBox(height: 16),
                    popular.when(
                      skipLoadingOnRefresh: false,
                      loading: () => const SizedBox(height: 40),
                      error: (_, __) => TextButton.icon(
                        onPressed: () => ref.invalidate(popularPairsProvider),
                        icon: const Icon(Icons.refresh, size: 16),
                        label: const Text('Quick picks did not load. Try again'),
                      ),
                      data: (pairs) =>
                          _QuickPicks(pairs: pairs, selected: selected, onPick: _select),
                    ),
                    const SizedBox(height: 16),
                    _Picker(
                      selected: selected,
                      careers: careers,
                      onToggle: _toggle,
                      onClear: () => _select(const []),
                      onRetry: () => ref.invalidate(allCareersProvider),
                    ),
                    const SizedBox(height: 28),
                    SizedBox(
                      key: _resultsKey,
                      width: double.infinity,
                      child: !showsResults
                          ? _EmptyState(ready: selected.length >= 2)
                          : comparison.when(
                              skipLoadingOnRefresh: false,
                              loading: () => const _LoadingState(),
                              error: (e, _) => GlassCard(
                                hoverable: false,
                                child: ErrorState(message: e.toString(), onRetry: _compare),
                              ),
                              data: (items) => _ComparisonTable(items: items)
                                  .animate()
                                  .fadeIn(duration: 500.ms),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (selected.isNotEmpty)
          _CompareBar(
            count: selected.length,
            limitReached: _limitReached,
            loading: showsResults && comparison.isLoading,
            onCompare: selected.length >= 2 ? _compare : null,
          ),
      ],
    );
  }
}

/// Stays at the bottom of the page, so the button is in view anywhere in the career list.
class _CompareBar extends StatelessWidget {
  const _CompareBar({
    required this.count,
    required this.limitReached,
    required this.loading,
    required this.onCompare,
  });
  final int count;
  final bool limitReached;
  final bool loading;
  final VoidCallback? onCompare;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 600;
    final status = Text(
      limitReached
          ? 'You can compare up to $maxComparedCareers careers. Remove one first.'
          : count < 2
              ? '$count of $maxComparedCareers selected. Pick 1 more to compare.'
              : '$count of $maxComparedCareers careers selected',
      style: TextStyle(
        color: limitReached ? AppColors.danger : AppColors.textBody,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
    );
    final button = GradientButton(
      label: 'Compare Careers',
      icon: Icons.compare_arrows_rounded,
      height: 48,
      fullWidth: narrow,
      loading: loading,
      onPressed: onCompare,
    );
    return Container(
      width: double.infinity,
      // The coach button floats over the right corner.
      padding: EdgeInsets.fromLTRB(narrow ? 16 : 24, 12, narrow ? 80 : 104, 12),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: narrow
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [status, const SizedBox(height: 8), button],
            )
          : Row(
              children: [Expanded(child: status), const SizedBox(width: 16), button],
            ),
    );
  }
}

class _LoadingState extends StatelessWidget {
  const _LoadingState();

  @override
  Widget build(BuildContext context) {
    return const GlassCard(
      padding: EdgeInsets.all(48),
      hoverable: false,
      child: Center(
        child: Column(
          children: [
            CircularProgressIndicator(color: AppColors.primaryBright),
            SizedBox(height: 16),
            Text('Comparing careers...', style: TextStyle(color: AppColors.textMuted)),
          ],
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
              Icon(Icons.compare_arrows_rounded,
                  color: Colors.white, size: 26),
              SizedBox(width: 12),
              Flexible(
                child: Text(
                  'Career Comparison',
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
            'Compare up to 3 careers side-by-side: salaries, demand, growth, employers, skills.',
            style: TextStyle(color: Colors.white70, fontSize: 15),
          ),
        ],
      ),
    );
  }
}

class _Picker extends StatelessWidget {
  const _Picker({
    required this.selected,
    required this.careers,
    required this.onToggle,
    required this.onClear,
    required this.onRetry,
  });
  final List<String> selected;
  final AsyncValue<List<Map<String, String>>> careers;
  final ValueChanged<String> onToggle;
  final VoidCallback onClear;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(20),
      hoverable: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'Select careers',
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.text),
              ),
              const SizedBox(width: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.primaryTint,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${selected.length}/$maxComparedCareers',
                  style: const TextStyle(
                    color: AppColors.primaryBright,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const Spacer(),
              if (selected.isNotEmpty)
                TextButton.icon(
                  onPressed: onClear,
                  icon: const Icon(Icons.clear, size: 14),
                  label: const Text('Clear'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          careers.when(
            skipLoadingOnRefresh: false,
            loading: () => const SizedBox(
              height: 50,
              child: Center(
                  child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          color: AppColors.primaryBright, strokeWidth: 2))),
            ),
            error: (e, _) => ErrorState(message: e.toString(), onRetry: onRetry),
            data: (list) => Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in list)
                  _ChipPick(
                    label: c['title'] ?? '',
                    selected: selected.contains(c['slug']),
                    onTap: () => onToggle(c['slug'] ?? ''),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChipPick extends StatelessWidget {
  const _ChipPick({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          gradient: selected ? AppGradients.aurora : null,
          color: selected ? null : AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
              color: selected ? Colors.transparent : AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selected ? Icons.check : Icons.add,
              size: 13,
              color: selected ? Colors.white : AppColors.textMuted,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : AppColors.textBody,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickPicks extends StatelessWidget {
  const _QuickPicks({required this.pairs, required this.selected, required this.onPick});
  final List<PopularPair> pairs;
  final List<String> selected;
  final ValueChanged<List<String>> onPick;

  @override
  Widget build(BuildContext context) {
    if (pairs.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          const Padding(
            padding: EdgeInsets.only(right: 4),
            child: Text(
              'Quick picks:',
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          for (final p in pairs)
            GestureDetector(
              onTap: () => onPick(p.slugs),
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                      color: listEquals(p.slugs, selected)
                          ? AppColors.primaryBright
                          : AppColors.primaryTint),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.bolt,
                        size: 13, color: AppColors.primaryBright),
                    const SizedBox(width: 5),
                    Text(
                      p.title,
                      style: const TextStyle(
                        color: AppColors.text,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.ready});

  /// Enough careers are picked; only the button is left to press.
  final bool ready;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(48),
      hoverable: false,
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              gradient: AppGradients.aurora,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.5),
                  blurRadius: 24,
                  spreadRadius: -4,
                ),
              ],
            ),
            child: const Icon(Icons.compare,
                color: Colors.white, size: 32),
          ),
          const SizedBox(height: 18),
          Text(
            ready ? 'Ready to compare' : 'Pick at least 2 careers',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.text,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            ready
                ? 'Press Compare Careers to see them side-by-side.'
                : 'Select 2 or 3 careers from the list above, then press Compare Careers.',
            textAlign: TextAlign.center,
            style:
                const TextStyle(color: AppColors.textMuted, fontSize: 13.5),
          ),
        ],
      ),
    );
  }
}

/// Below this width the row labels go above the values, to leave the columns room.
const _stackedBelow = 700.0;
const _labelWidth = 160.0;

class _ComparisonTable extends StatelessWidget {
  const _ComparisonTable({required this.items});
  final List<ComparisonItem> items;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final stacked = box.maxWidth < _stackedBelow;
        final padding = stacked ? 14.0 : 20.0;
        final needed =
            2 * padding + (stacked ? 100.0 * items.length : _labelWidth + 170.0 * items.length);
        // The columns share the width, so it has to be fixed inside the sideways scroll view.
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: box.maxWidth > needed ? box.maxWidth : needed,
            child: GlassCard(
              padding: EdgeInsets.all(padding),
              hoverable: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: _rows(stacked),
              ),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _rows(bool stacked) {
    _Row texts(String label, String Function(ComparisonItem) value) => _Row(
          label: label,
          stacked: stacked,
          cells: [for (final c in items) _TextCell(value(c))],
        );
    _Row market(String label, String Function(ComparisonItem) value) =>
        texts(label, (c) => c.hasMarketData ? value(c) : 'No data');
    _Row salary(String label, int Function(ComparisonItem) value) {
      final highest = items.map(value).fold(0, (a, b) => a > b ? a : b);
      return _Row(
        label: label,
        stacked: stacked,
        cells: [for (final c in items) _SalaryCell(value: value(c), highest: highest)],
      );
    }

    _Row lists(String label, List<String> Function(ComparisonItem) value) => _Row(
          label: label,
          stacked: stacked,
          top: true,
          cells: [for (final c in items) _ListCell(value(c))],
        );

    return [
      _Row(
        label: '',
        stacked: stacked,
        top: true,
        cells: [for (final c in items) _CareerHeader(c: c, small: stacked)],
      ),
      const SizedBox(height: 8),
      const Divider(color: AppColors.divider, height: 5),
      salary('Average salary', (c) => c.midSalaryPkr),
      salary('Entry salary', (c) => c.entrySalaryPkr),
      salary('Senior salary', (c) => c.seniorSalaryPkr),
      market('Market demand', (c) => c.demandLevel.replaceAll('_', ' ').toUpperCase()),
      market('Career growth',
          (c) => '${c.growthPercent > 0 ? '+' : ''}${c.growthPercent}% a year'),
      lists('Top employers', (c) => c.topEmployers.take(5).toList()),
      lists('Required skills', (c) => [for (final s in c.requiredSkills) '${s.name} ${s.level}/5']),
      lists('Hot skills', (c) => c.inDemandSkills.take(6).toList()),
      texts('Field', (c) => c.field.replaceAll('_', ' ').toUpperCase()),
      texts('Personality fit', (c) => c.personalityFit),
      texts('RIASEC code', (c) => c.riasecCode),
      market('Remote OK', (c) => c.remoteFriendly ? 'Yes' : 'No'),
      const SizedBox(height: 8),
      const Text(
        'Salaries are in PKR per month; the average is the mid-level estimate. '
        'Salaries, demand and growth are project estimates, not live figures. '
        'They exist for 10 careers so far. '
        'Required skills show the level the career needs, out of 5.',
        style: TextStyle(color: AppColors.textSubtle, fontSize: 12),
      ),
    ];
  }
}

/// One line of the table: a label and one cell per career.
class _Row extends StatelessWidget {
  const _Row({
    required this.label,
    required this.stacked,
    required this.cells,
    this.top = false,
  });
  final String label;
  final bool stacked;
  final List<Widget> cells;

  /// Cells of different heights start on the same line.
  final bool top;

  @override
  Widget build(BuildContext context) {
    final name = Text(
      label,
      style: const TextStyle(
        color: AppColors.textMuted,
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
      ),
    );
    final row = Row(
      crossAxisAlignment: top ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        if (!stacked) SizedBox(width: _labelWidth, child: name),
        for (final cell in cells)
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: stacked ? 4 : 10),
              child: Center(child: cell),
            ),
          ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: stacked && label.isNotEmpty
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [name, const SizedBox(height: 8), row],
            )
          : row,
    );
  }
}

class _CareerHeader extends StatelessWidget {
  const _CareerHeader({required this.c, required this.small});
  final ComparisonItem c;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final size = small ? 44.0 : 56.0;
    return Column(
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            gradient: AppGradients.aurora,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(Icons.work_outline, color: Colors.white, size: small ? 20 : 26),
        ),
        const SizedBox(height: 10),
        Text(
          c.title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: small ? 12.5 : 15,
            fontWeight: FontWeight.w800,
            color: AppColors.text,
            letterSpacing: -0.2,
          ),
        ),
      ],
    );
  }
}

class _TextCell extends StatelessWidget {
  const _TextCell(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(
        color: AppColors.text,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _SalaryCell extends StatelessWidget {
  const _SalaryCell({required this.value, required this.highest});
  final int value;
  final int highest;

  @override
  Widget build(BuildContext context) {
    if (value <= 0) return const _TextCell('No data');
    return Column(
      children: [
        GradientText(
          'PKR ${_fmt(value)}',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: value / highest,
            minHeight: 6,
            backgroundColor: AppColors.surfaceElevated,
            valueColor: const AlwaysStoppedAnimation(AppColors.primaryBright),
          ),
        ),
      ],
    );
  }

  String _fmt(int v) => v >= 1000 ? '${(v / 1000).round()}k' : '$v';
}

class _ListCell extends StatelessWidget {
  const _ListCell(this.items);
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const _TextCell('No data');
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      alignment: WrapAlignment.center,
      children: [
        for (final item in items)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(
              item,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textBody, fontSize: 11),
            ),
          ),
      ],
    );
  }
}

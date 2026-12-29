import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/layout/app_card.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import 'career_models.dart';
import 'careers_providers.dart';

class CareersScreen extends ConsumerStatefulWidget {
  const CareersScreen({super.key});

  @override
  ConsumerState<CareersScreen> createState() => _CareersScreenState();
}

class _CareersScreenState extends ConsumerState<CareersScreen> {
  CareersQuery _query = const CareersQuery();
  final _controller = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      setState(() => _query = _query.copyWith(q: value.trim(), page: 1));
    });
  }

  @override
  Widget build(BuildContext context) {
    final result = ref.watch(careersProvider(_query));
    final fields = ref.watch(fieldsProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Career catalog',
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.4)),
              const SizedBox(height: 6),
              const Text(
                'Browse every career in the system. Personalised match scores appear here after you complete your assessments.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 14.5),
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _controller,
                onChanged: _onSearchChanged,
                decoration: InputDecoration(
                  hintText: 'Search careers',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: _controller.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () {
                            _controller.clear();
                            setState(() => _query = _query.copyWith(q: '', page: 1));
                          },
                        ),
                ),
              ),
              const SizedBox(height: 12),
              fields.maybeWhen(
                data: (summary) => Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _FieldChip(
                      label: 'All',
                      selected: _query.field.isEmpty,
                      onTap: () => setState(() => _query = _query.copyWith(field: '', page: 1)),
                    ),
                    for (final f in summary.fields)
                      _FieldChip(
                        label: f.field,
                        selected: _query.field == f.field,
                        onTap: () => setState(() => _query = _query.copyWith(field: f.field, page: 1)),
                      ),
                  ],
                ),
                orElse: () => const SizedBox.shrink(),
              ),
              const SizedBox(height: 18),
              result.when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 60),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (e, _) => ErrorState(
                  message: e is ApiException ? e.message : 'Could not load careers.',
                  onRetry: () => ref.invalidate(careersProvider(_query)),
                ),
                data: (page) => _CareerResults(
                  page: page,
                  onPage: (p) => setState(() => _query = _query.copyWith(page: p)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FieldChip extends StatelessWidget {
  const _FieldChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      selectedColor: AppColors.primary,
      backgroundColor: Colors.white,
      side: BorderSide(color: selected ? AppColors.primary : AppColors.textSubtle),
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: selected ? Colors.white : AppColors.textBody,
      ),
    );
  }
}

class _CareerResults extends StatelessWidget {
  const _CareerResults({required this.page, required this.onPage});

  final CareerPage page;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) {
    if (page.items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(child: Text('No careers match your search.', style: TextStyle(color: AppColors.textMuted))),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${page.total} careers', style: const TextStyle(fontSize: 13, color: AppColors.textSubtle)),
        const SizedBox(height: 10),
        LayoutBuilder(builder: (context, constraints) {
          final columns = constraints.maxWidth >= 900 ? 3 : (constraints.maxWidth >= 560 ? 2 : 1);
          const gap = 14.0;
          final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final c in page.items) SizedBox(width: width, child: _CareerCard(career: c)),
            ],
          );
        }),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            OutlinedButton(
              onPressed: page.page > 1 ? () => onPage(page.page - 1) : null,
              child: const Text('Previous'),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text('Page ${page.page} of ${page.totalPages}',
                  style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textBody)),
            ),
            OutlinedButton(
              onPressed: page.page < page.totalPages ? () => onPage(page.page + 1) : null,
              child: const Text('Next'),
            ),
          ],
        ),
      ],
    );
  }
}

class _CareerCard extends StatelessWidget {
  const _CareerCard({required this.career});

  final Career career;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => showCareerDetail(context, career.slug),
      child: AppCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Pill(career.field),
            const SizedBox(height: 10),
            Text(career.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(
              career.description,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, height: 1.45, color: AppColors.textMuted),
            ),
            const SizedBox(height: 10),
            Text('Growth outlook: ${career.growthOutlook}',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.textSubtle)),
          ],
        ),
      ),
    );
  }
}

void showCareerDetail(BuildContext context, String slug) {
  showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 640),
        child: _CareerDetailView(slug: slug),
      ),
    ),
  );
}

class _CareerDetailView extends ConsumerWidget {
  const _CareerDetailView({required this.slug});

  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(careerDetailProvider(slug));
    return detail.when(
      loading: () => const SizedBox(height: 200, child: Center(child: CircularProgressIndicator())),
      error: (e, _) => SizedBox(
        height: 220,
        child: ErrorState(
          message: e is ApiException ? e.message : 'Could not load this career.',
          onRetry: () => ref.invalidate(careerDetailProvider(slug)),
        ),
      ),
      data: (d) => SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(child: Pill(d.career.field)),
                IconButton(
                  tooltip: 'Close',
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            Text(d.career.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(d.career.description, style: const TextStyle(height: 1.5, color: AppColors.textMuted)),
            const SizedBox(height: 16),
            const Text('Typical sectors', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final s in d.career.sectors)
                  Pill(s, background: AppColors.surfaceElevated, foreground: AppColors.textBody),
              ],
            ),
            const SizedBox(height: 18),
            const Text('Skills required (stars)', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            for (final s in d.skills)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(child: Text(s.name, style: const TextStyle(fontSize: 14))),
                    Semantics(
                      label: '${s.level} out of 5 stars',
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 1; i <= 5; i++)
                            Icon(
                              i <= s.level ? Icons.star_rounded : Icons.star_outline_rounded,
                              size: 18,
                              color: i <= s.level ? AppColors.primary : AppColors.textSubtle,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

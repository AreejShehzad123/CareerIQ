import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/layout/app_card.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../profile/profile_providers.dart';
import '../assessment_models.dart';
import '../assessment_providers.dart';
import '../widgets/assessment_header.dart';
import '../widgets/likert_selector.dart';
import 'result_widgets.dart';

class SkillsScreen extends ConsumerWidget {
  const SkillsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(skillsBundleProvider);
    return async.when(
      data: (bundle) => _Body(bundle: bundle),
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorState(
        message: e is ApiException ? e.message : e.toString(),
        onRetry: () => ref.invalidate(skillsBundleProvider),
      ),
    );
  }
}

class _Body extends ConsumerStatefulWidget {
  const _Body({required this.bundle});
  final SkillsBundle bundle;

  @override
  ConsumerState<_Body> createState() => _BodyState();
}

class _BodyState extends ConsumerState<_Body> {
  /// skill_id -> level (0..5). 0 = skipped / no rating.
  late final Map<String, int> _ratings;
  bool _submitting = false;
  Timer? _autosave;

  @override
  void initState() {
    super.initState();
    _ratings = <String, int>{};
    for (final a in widget.bundle.doc.answersDraft) {
      final id = a['skill_id']?.toString();
      final level = a['level'];
      if (id != null && level is int) _ratings[id] = level;
    }
  }

  @override
  void dispose() {
    _autosave?.cancel();
    super.dispose();
  }

  void _scheduleAutosave() {
    _autosave?.cancel();
    _autosave = Timer(const Duration(seconds: 2), _saveDraft);
  }

  Future<void> _saveDraft() async {
    final payload = _ratings.entries
        .map((e) => {'skill_id': e.key, 'level': e.value})
        .toList();
    try {
      await ref.read(assessmentRepositoryProvider).saveSkillsProgress(payload);
    } catch (_) {
      // Silent autosave.
    }
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final rated = _ratings.values.where((v) => v > 0).length;
    if (rated < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please rate at least 10 skills before submitting.')),
      );
      return;
    }
    setState(() => _submitting = true);
    _autosave?.cancel();
    try {
      // Only send skills that were actually rated (level > 0).
      final payload = _ratings.entries
          .where((e) => e.value > 0)
          .map((e) => {'skill_id': e.key, 'level': e.value})
          .toList();
      await ref.read(assessmentRepositoryProvider).submitSkills(payload);
      ref.invalidate(skillsBundleProvider);
      ref.invalidate(myDashboardProvider);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final doc = widget.bundle.doc;
    if (doc.isCompleted && doc.result != null) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: SkillsResult(
              result: doc.result!,
              onRetake: () {
                setState(_ratings.clear);
                _saveDraft();
                ref.invalidate(skillsBundleProvider);
              },
            ),
          ),
        ),
      );
    }

    final items = widget.bundle.items;
    final grouped = <String, List<SkillItem>>{};
    for (final s in items) {
      grouped.putIfAbsent(s.type, () => []).add(s);
    }
    final ratedCount = _ratings.values.where((v) => v > 0).length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AssessmentHeader(
                title: 'Skills assessment',
                subtitle:
                    'Rate each skill from 1 (new to this) to 5 (expert). Leave a skill blank to skip it.',
                answered: ratedCount,
                total: items.length,
              ),
              const SizedBox(height: 18),
              for (final type in ['technical', 'soft'])
                if (grouped[type] != null) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 6, 4, 10),
                    child: Text(
                      type == 'technical' ? 'Technical skills' : 'Soft skills',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                  ),
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (int i = 0; i < grouped[type]!.length; i++) ...[
                          if (i > 0) const Divider(height: 1, color: AppColors.divider),
                          _SkillRow(
                            item: grouped[type]![i],
                            value: _ratings[grouped[type]![i].id] ?? 0,
                            onChanged: (v) {
                              setState(() => _ratings[grouped[type]![i].id] = v);
                              _scheduleAutosave();
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    TextButton(
                      onPressed: _submitting ? null : _saveDraft,
                      child: const Text('Save progress'),
                    ),
                    FilledButton(
                      onPressed: _submitting ? null : _submit,
                      child: _submitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2),
                            )
                          : const Text('Finish & see my strengths'),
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

class _SkillRow extends StatelessWidget {
  const _SkillRow({required this.item, required this.value, required this.onChanged});
  final SkillItem item;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                Text(item.category,
                    style: const TextStyle(color: AppColors.textSubtle, fontSize: 12)),
              ],
            ),
          ),
          StarRating(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

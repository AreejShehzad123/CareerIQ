import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/app_card.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../roadmap_models.dart';
import '../roadmap_providers.dart';

/// Full step-by-step roadmap for one career. Each step is a checklist item
/// the user can tick off; the server tracks completion.
class RoadmapDetailScreen extends ConsumerWidget {
  const RoadmapDetailScreen({super.key, required this.slug});
  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(roadmapProvider(slug));
    return async.when(
      data: (roadmap) {
        if (roadmap == null) {
          return _NotGenerated(slug: slug);
        }
        return _Body(roadmap: roadmap);
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorState(
        message: e is ApiException ? e.message : e.toString(),
        onRetry: () => ref.invalidate(roadmapProvider(slug)),
      ),
    );
  }
}

class _NotGenerated extends StatelessWidget {
  const _NotGenerated({required this.slug});
  final String slug;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.alt_route_rounded, size: 36, color: AppColors.primary),
                const SizedBox(height: 10),
                const Text('No roadmap for this career yet',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                const Text(
                    'Generate one from the gap analysis to turn your gaps into concrete learning steps.',
                    style: TextStyle(color: AppColors.textMuted)),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () => GoRouter.of(context).go('/gaps/$slug'),
                  child: const Text('Open gap analysis'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Body extends ConsumerStatefulWidget {
  const _Body({required this.roadmap});
  final Roadmap roadmap;

  @override
  ConsumerState<_Body> createState() => _BodyState();
}

class _BodyState extends ConsumerState<_Body> {
  bool _busy = false;
  // Local overlay of completion flags so the UI reacts instantly before the
  // server round-trip finishes. We reconcile when the provider reloads.
  final Map<String, bool> _localCompleted = {};

  Future<void> _toggle(String stepId) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _localCompleted[stepId] = !_isCompleted(stepId);
    });
    try {
      await ref
          .read(roadmapsRepositoryProvider)
          .toggleStep(widget.roadmap.careerSlug, stepId);
      ref.invalidate(roadmapProvider(widget.roadmap.careerSlug));
      ref.invalidate(myRoadmapsProvider);
    } on ApiException catch (e) {
      setState(() => _localCompleted.remove(stepId));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool _isCompleted(String stepId) {
    if (_localCompleted.containsKey(stepId)) return _localCompleted[stepId]!;
    final step = widget.roadmap.steps.firstWhere(
      (s) => s.id == stepId,
      orElse: () => const RoadmapStep(
        id: '',
        order: 0,
        skillId: '',
        skillName: '',
        type: '',
        title: '',
        description: '',
        durationWeeks: 0,
        completed: false,
      ),
    );
    return step.completed;
  }

  Future<void> _regenerate() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(roadmapsRepositoryProvider).generate(widget.roadmap.careerSlug);
      ref.invalidate(roadmapProvider(widget.roadmap.careerSlug));
      _localCompleted.clear();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this roadmap?'),
        content: const Text('You will lose your checklist progress for this career.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
              child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _busy = true);
    try {
      await ref.read(roadmapsRepositoryProvider).delete(widget.roadmap.careerSlug);
      ref.invalidate(myRoadmapsProvider);
      if (mounted) context.go('/roadmap');
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.roadmap;
    final stepsByOrder = [...r.steps]..sort((a, b) => a.order.compareTo(b.order));
    final doneCount = stepsByOrder.where((s) => _isCompleted(s.id)).length;
    final progress = stepsByOrder.isEmpty ? 0.0 : doneCount / stepsByOrder.length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OutlinedButton.icon(
                onPressed: () => context.go('/roadmap'),
                icon: const Icon(Icons.arrow_back, size: 16),
                label: const Text('All roadmaps'),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.primary, AppColors.primaryDark],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Learning roadmap',
                        style:
                            TextStyle(color: Colors.white70, fontSize: 12, letterSpacing: 0.6)),
                    const SizedBox(height: 4),
                    Text(r.careerTitle,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Text('$doneCount of ${stepsByOrder.length} steps complete',
                            style: const TextStyle(color: Colors.white)),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text('${r.totalWeeks} wk',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, color: AppColors.primaryDark)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 8,
                        backgroundColor: Colors.white24,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              _SkillGrouping(
                steps: stepsByOrder,
                isCompleted: _isCompleted,
                onToggle: _busy ? null : _toggle,
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.end,
                children: [
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _delete,
                    icon: const Icon(Icons.delete_outline, size: 16, color: AppColors.danger),
                    label: const Text('Delete', style: TextStyle(color: AppColors.danger)),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: AppColors.danger.withValues(alpha: 0.4)),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _regenerate,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('Regenerate'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Group consecutive steps by skill, since the backend already orders them
/// skill-by-skill. The group header summarises which skill the steps address.
class _SkillGrouping extends StatelessWidget {
  const _SkillGrouping({
    required this.steps,
    required this.isCompleted,
    required this.onToggle,
  });

  final List<RoadmapStep> steps;
  final bool Function(String) isCompleted;
  final ValueChanged<String>? onToggle;

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<RoadmapStep>>{};
    for (final s in steps) {
      groups.putIfAbsent(s.skillId, () => []).add(s);
    }
    return Column(
      children: [
        for (final entry in groups.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.primaryTint,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(entry.value.first.skillName,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryBright,
                                  fontSize: 12.5)),
                        ),
                        const Spacer(),
                        Text(
                            '${entry.value.fold<int>(0, (a, s) => a + s.durationWeeks)} wk',
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, color: AppColors.textSubtle)),
                      ],
                    ),
                  ),
                  for (final step in entry.value)
                    _StepTile(
                      step: step,
                      completed: isCompleted(step.id),
                      onToggle: onToggle == null ? null : () => onToggle!(step.id),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _StepTile extends StatelessWidget {
  const _StepTile({required this.step, required this.completed, required this.onToggle});
  final RoadmapStep step;
  final bool completed;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onToggle,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(
              value: completed,
              onChanged: onToggle == null ? null : (_) => onToggle!(),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Pill(step.type,
                          background: AppColors.primaryTint,
                          foreground: AppColors.primaryBright),
                      const SizedBox(width: 6),
                      Text('${step.durationWeeks} wk',
                          style: const TextStyle(
                              fontSize: 11.5, color: AppColors.textSubtle)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    step.title,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      decoration: completed ? TextDecoration.lineThrough : null,
                      color: completed ? AppColors.textSubtle : AppColors.text,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(step.description,
                      style: const TextStyle(
                          color: AppColors.textBody, fontSize: 12.5, height: 1.4)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

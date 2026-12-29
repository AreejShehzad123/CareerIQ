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

class PersonalityScreen extends ConsumerWidget {
  const PersonalityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(personalityBundleProvider);
    return async.when(
      data: (bundle) => _Body(bundle: bundle),
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorState(
        message: e is ApiException ? e.message : e.toString(),
        onRetry: () => ref.invalidate(personalityBundleProvider),
      ),
    );
  }
}

class _Body extends ConsumerStatefulWidget {
  const _Body({required this.bundle});
  final PersonalityBundle bundle;

  @override
  ConsumerState<_Body> createState() => _BodyState();
}

class _BodyState extends ConsumerState<_Body> {
  /// id -> 1..5
  late final Map<String, int> _answers;
  bool _submitting = false;
  Timer? _autosave;

  @override
  void initState() {
    super.initState();
    _answers = <String, int>{};
    for (final a in widget.bundle.doc.answersDraft) {
      final id = a['question_id']?.toString();
      final value = a['value'];
      if (id != null && value is int) _answers[id] = value;
    }
    // If an older completed submission is there, also prefill from result's answers.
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
    final payload = _answers.entries
        .map((e) => {'question_id': e.key, 'value': e.value})
        .toList();
    try {
      await ref.read(assessmentRepositoryProvider).savePersonalityProgress(payload);
    } catch (_) {
      // Autosave failures are silent — user doesn't need to know mid-flow.
    }
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (_answers.length < widget.bundle.questions.length) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please answer all questions before submitting.')),
      );
      return;
    }
    setState(() => _submitting = true);
    _autosave?.cancel();
    try {
      final payload = _answers.entries
          .map((e) => {'question_id': e.key, 'value': e.value})
          .toList();
      await ref.read(assessmentRepositoryProvider).submitPersonality(payload);
      ref.invalidate(personalityBundleProvider);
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
    // If this user already completed it, show the result page straight away.
    if (doc.isCompleted && doc.result != null) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: PersonalityResult(
              result: doc.result!,
              onRetake: () {
                setState(() {
                  _answers.clear();
                });
                _saveDraft(); // clears the draft serverside too
                ref.invalidate(personalityBundleProvider);
              },
            ),
          ),
        ),
      );
    }

    final questions = widget.bundle.questions;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AssessmentHeader(
                title: 'Personality assessment',
                subtitle:
                    'MBTI-inspired. Answer honestly — there are no right or wrong answers. Your progress is saved as you go.',
                answered: _answers.length,
                total: questions.length,
              ),
              const SizedBox(height: 18),
              for (int i = 0; i < questions.length; i++)
                _QuestionCard(
                  index: i + 1,
                  question: questions[i],
                  value: _answers[questions[i].id],
                  onChanged: (v) {
                    setState(() => _answers[questions[i].id] = v);
                    _scheduleAutosave();
                  },
                ),
              const SizedBox(height: 8),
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
                          : const Text('Finish & see my type'),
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

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.index,
    required this.question,
    required this.value,
    required this.onChanged,
  });

  final int index;
  final PersonalityQuestion question;
  final int? value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Question $index',
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: AppColors.textSubtle)),
            const SizedBox(height: 4),
            Text(question.text,
                style: const TextStyle(
                    fontSize: 15.5, fontWeight: FontWeight.w600, height: 1.35)),
            const SizedBox(height: 14),
            LikertSelector(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}

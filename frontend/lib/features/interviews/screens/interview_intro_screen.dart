import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/app_card.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../interview_providers.dart';

/// Landing page for /interview. Lets the user pick length + category and start
/// a session, OR view their past interview history.
class InterviewIntroScreen extends ConsumerStatefulWidget {
  const InterviewIntroScreen({super.key});

  @override
  ConsumerState<InterviewIntroScreen> createState() => _InterviewIntroScreenState();
}

class _InterviewIntroScreenState extends ConsumerState<InterviewIntroScreen> {
  int _questionCount = 5;
  String? _category;
  bool _starting = false;

  Future<void> _start() async {
    if (_starting) return;
    setState(() => _starting = true);
    try {
      final session = await ref.read(interviewsRepositoryProvider).start(
            questionCount: _questionCount,
            category: _category,
          );
      ref.invalidate(myInterviewsProvider);
      if (mounted) context.go('/interview/${session.id}');
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cats = ref.watch(interviewCategoriesProvider);
    final history = ref.watch(myInterviewsProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Hero(),
              const SizedBox(height: 18),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Start a practice interview',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    const SizedBox(height: 4),
                    const Text(
                      'Pick how many questions you want and (optionally) a category. '
                      'The system will score your delivery and content for each answer.',
                      style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                    ),
                    const SizedBox(height: 16),
                    _CountPicker(
                      value: _questionCount,
                      onChanged: (v) => setState(() => _questionCount = v),
                    ),
                    const SizedBox(height: 14),
                    cats.when(
                      data: (items) => _CategoryPicker(
                        value: _category,
                        options: items,
                        onChanged: (c) => setState(() => _category = c),
                      ),
                      loading: () => const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: LinearProgressIndicator(),
                      ),
                      error: (_, __) => const SizedBox.shrink(),
                    ),
                    const SizedBox(height: 18),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton.icon(
                        onPressed: _starting ? null : _start,
                        icon: _starting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                    color: Colors.white, strokeWidth: 2),
                              )
                            : const Icon(Icons.play_arrow_rounded),
                        label: Text(_starting ? 'Starting...' : 'Start interview'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const Text('Your past interviews',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              history.when(
                data: (rows) {
                  if (rows.isEmpty) {
                    return const AppCard(
                      child: Text(
                        'No interviews yet. Start one above and your history will show here.',
                        style: TextStyle(color: AppColors.textMuted),
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (final r in rows)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Material(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              onTap: () => context.go('/interview/${r.id}'),
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  border: Border.all(color: AppColors.border),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Pill(r.status.replaceAll('_', ' '),
                                                  background: r.status == 'completed'
                                                      ? AppColors.successTint
                                                      : AppColors.warningTint,
                                                  foreground: r.status == 'completed'
                                                      ? AppColors.success
                                                      : AppColors.warning),
                                              const SizedBox(width: 6),
                                              if (r.category != null)
                                                Pill(r.category!,
                                                    background: AppColors.primaryTint,
                                                    foreground: AppColors.primaryBright),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          Text('${r.questionCount} question(s)',
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.w700)),
                                          if (r.createdAt != null)
                                            Text(
                                              'Started ${_formatDate(r.createdAt!)}',
                                              style: const TextStyle(
                                                  fontSize: 12,
                                                  color: AppColors.textSubtle),
                                            ),
                                        ],
                                      ),
                                    ),
                                    if (r.overall != null)
                                      Text('${r.overall!.toStringAsFixed(0)}%',
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 18,
                                              color: AppColors.primaryBright)),
                                    const Icon(Icons.chevron_right,
                                        color: AppColors.textSubtle),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (e, _) => ErrorState(
                  message: e is ApiException ? e.message : e.toString(),
                  onRetry: () => ref.invalidate(myInterviewsProvider),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _formatDate(DateTime d) {
    const months = [
      'Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'
    ];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }
}

class _Hero extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.interviewDark, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.mic_none_rounded, color: Colors.white),
              SizedBox(width: 8),
              Text('Mock interview',
                  style: TextStyle(
                      color: Colors.white70, fontSize: 12.5, letterSpacing: 0.6)),
            ],
          ),
          SizedBox(height: 6),
          Text('Practice answering, with feedback',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3)),
          SizedBox(height: 6),
          Text(
            'Answer each question by voice (Chrome) or by typing. We will score your '
            'delivery — pace, length, filler words — and how well your answer covers the question.',
            style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _CountPicker extends StatelessWidget {
  const _CountPicker({required this.value, required this.onChanged});
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Questions', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final n in [3, 5, 7, 10])
              ChoiceChip(
                label: Text('$n'),
                selected: value == n,
                onSelected: (_) => onChanged(n),
              ),
          ],
        ),
      ],
    );
  }
}

class _CategoryPicker extends StatelessWidget {
  const _CategoryPicker({
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String? value;
  final List<String> options;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Category (optional)',
            style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Any'),
              selected: value == null,
              onSelected: (_) => onChanged(null),
            ),
            for (final opt in options)
              ChoiceChip(
                label: Text(opt.replaceAll('_', ' ')),
                selected: value == opt,
                onSelected: (_) => onChanged(opt),
              ),
          ],
        ),
      ],
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/app_card.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../profile/profile_providers.dart';
import '../interview_models.dart';
import '../interview_providers.dart';
import '../speech_recognition.dart';

class InterviewSessionScreen extends ConsumerWidget {
  const InterviewSessionScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(interviewSessionProvider(id));
    return async.when(
      data: (session) {
        if (session.isCompleted) {
          return _CompletedView(session: session);
        }
        return _ActiveSession(session: session);
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorState(
        message: e is ApiException ? e.message : e.toString(),
        onRetry: () => ref.invalidate(interviewSessionProvider(id)),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Active session (asking questions, collecting answers)
// -----------------------------------------------------------------------------

class _ActiveSession extends ConsumerStatefulWidget {
  const _ActiveSession({required this.session});
  final InterviewSession session;

  @override
  ConsumerState<_ActiveSession> createState() => _ActiveSessionState();
}

class _ActiveSessionState extends ConsumerState<_ActiveSession> {
  int _index = 0;
  final _controller = TextEditingController();
  DateTime? _startedAt;
  Timer? _ticker;
  Duration _elapsed = Duration.zero;
  bool _submitting = false;

  late final SpeechController _speech = createSpeechController();
  bool _listening = false;
  StreamSubscription<String>? _transcriptSub;
  StreamSubscription<bool>? _listeningSub;

  int get _total => widget.session.questions.length;

  @override
  void initState() {
    super.initState();
    _index = widget.session.answers.length.clamp(0, _total - 1).toInt();
    _bindSpeech();
    _resetTimer();
  }

  void _bindSpeech() {
    _transcriptSub = _speech.transcriptStream.listen((t) {
      // Append recognised text so interim and final results accumulate.
      final existing = _controller.text.trim();
      _controller.text = existing.isEmpty ? t : '$existing $t';
    });
    _listeningSub = _speech.listeningStream.listen((v) {
      if (mounted) setState(() => _listening = v);
    });
  }

  void _resetTimer() {
    _ticker?.cancel();
    _startedAt = DateTime.now();
    _elapsed = Duration.zero;
    _ticker = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (!mounted) return;
      setState(() {
        _elapsed = DateTime.now().difference(_startedAt!);
      });
    });
  }

  Future<void> _toggleRecording() async {
    if (!_speech.isSupported) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text(
            'Voice input is only available in Chrome on web. Type your answer instead.'),
      ));
      return;
    }
    if (_listening) {
      await _speech.stop();
    } else {
      await _speech.start();
    }
  }

  Future<void> _submitAnswer() async {
    if (_submitting) return;
    if (_controller.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please type or dictate an answer before submitting.')),
      );
      return;
    }
    setState(() => _submitting = true);
    try {
      if (_listening) await _speech.stop();
      final q = widget.session.questions[_index];
      final dur = _elapsed.inMilliseconds / 1000.0;
      await ref.read(interviewsRepositoryProvider).submitAnswer(
            sessionId: widget.session.id,
            questionId: q.id,
            transcript: _controller.text.trim(),
            durationSeconds: dur,
          );
      if (!mounted) return;
      // Advance OR complete.
      _controller.clear();
      if (_index + 1 < _total) {
        setState(() => _index += 1);
        _resetTimer();
      } else {
        await ref.read(interviewsRepositoryProvider).complete(widget.session.id);
        ref.invalidate(interviewSessionProvider(widget.session.id));
        ref.invalidate(myInterviewsProvider);
        ref.invalidate(myDashboardProvider);
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _transcriptSub?.cancel();
    _listeningSub?.cancel();
    _speech.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.session.questions[_index];
    final progress = (_index + 1) / _total;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OutlinedButton.icon(
                onPressed: () => context.go('/interview'),
                icon: const Icon(Icons.close, size: 16),
                label: const Text('End interview'),
              ),
              const SizedBox(height: 12),
              _HeaderCard(index: _index + 1, total: _total, elapsed: _elapsed),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor: AppColors.surfaceElevated,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 18),
              AppCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Pill(q.category.replaceAll('_', ' ')),
                        const SizedBox(width: 8),
                        Text('Question ${_index + 1} of $_total',
                            style: const TextStyle(
                                color: AppColors.textSubtle, fontSize: 12)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(q.text,
                        style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            height: 1.4)),
                    const SizedBox(height: 18),
                    TextField(
                      controller: _controller,
                      minLines: 5,
                      maxLines: 10,
                      enabled: !_submitting,
                      decoration: const InputDecoration(
                        labelText: 'Your answer',
                        hintText: 'Type here, or press the microphone to dictate.',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        FilledButton.icon(
                          onPressed: _submitting ? null : _toggleRecording,
                          icon: Icon(_listening ? Icons.stop_circle_outlined : Icons.mic_rounded),
                          label: Text(_listening ? 'Stop' : (_speech.isSupported ? 'Record voice' : 'Voice not supported')),
                          style: FilledButton.styleFrom(
                            backgroundColor: _listening ? AppColors.danger : AppColors.primary,
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: _submitting ? null : () {
                            _controller.clear();
                            _resetTimer();
                          },
                          icon: const Icon(Icons.restart_alt, size: 18),
                          label: const Text('Restart answer'),
                        ),
                        FilledButton.icon(
                          onPressed: _submitting ? null : _submitAnswer,
                          icon: const Icon(Icons.check_rounded),
                          label: Text(_index + 1 == _total ? 'Finish' : 'Submit & next'),
                        ),
                      ],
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

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.index, required this.total, required this.elapsed});
  final int index;
  final int total;
  final Duration elapsed;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.interviewDark, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(Icons.mic_rounded, color: Colors.white),
          const SizedBox(width: 10),
          Expanded(
            child: Text('Interview in progress — question $index of $total',
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5)),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
                color: Colors.white, borderRadius: BorderRadius.circular(99)),
            child: Text(_fmt(elapsed),
                style: const TextStyle(
                    fontWeight: FontWeight.w800, color: AppColors.primaryDark)),
          ),
        ],
      ),
    );
  }

  static String _fmt(Duration d) {
    final m = d.inMinutes.toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}

// -----------------------------------------------------------------------------
// Completed view (results page)
// -----------------------------------------------------------------------------

class _CompletedView extends StatelessWidget {
  const _CompletedView({required this.session});
  final InterviewSession session;

  @override
  Widget build(BuildContext context) {
    final summary = session.summary;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OutlinedButton.icon(
                onPressed: () => GoRouter.of(context).go('/interview'),
                icon: const Icon(Icons.arrow_back, size: 16),
                label: const Text('Back to interviews'),
              ),
              const SizedBox(height: 12),
              if (summary != null) _SummaryHero(summary: summary),
              const SizedBox(height: 18),
              if (summary != null) _SummaryBars(summary: summary),
              const SizedBox(height: 18),
              const Text('Per-question feedback',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(height: 10),
              for (int i = 0; i < session.answers.length; i++)
                _AnswerCard(index: i + 1, answer: session.answers[i]),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryHero extends StatelessWidget {
  const _SummaryHero({required this.summary});
  final InterviewSummary summary;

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
      child: Row(
        children: [
          Text(summary.overall.toStringAsFixed(0),
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 44,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5)),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Overall interview score',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                SizedBox(height: 4),
                Text('A blend of delivery (pace, length, fillers) and content (how well you covered the question).',
                    style: TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryBars extends StatelessWidget {
  const _SummaryBars({required this.summary});
  final InterviewSummary summary;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Bar(label: 'Delivery', value: summary.delivery),
          const SizedBox(height: 10),
          _Bar(label: 'Content', value: summary.content),
          if (summary.topFillers.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text('Most-used filler words',
                style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final f in summary.topFillers)
                  Pill('${f['filler']} · ${f['count']}',
                      background: AppColors.warningTint,
                      foreground: AppColors.warning),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.label, required this.value});
  final String label;
  final double value;
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 90,
          child: Text(label,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: (value / 100).clamp(0, 1).toDouble(),
              minHeight: 8,
              backgroundColor: AppColors.surfaceElevated,
              color: AppColors.primary,
            ),
          ),
        ),
        SizedBox(
          width: 50,
          child: Text('${value.toStringAsFixed(0)}%',
              textAlign: TextAlign.right,
              style: const TextStyle(
                  fontWeight: FontWeight.w800, color: AppColors.primaryBright)),
        ),
      ],
    );
  }
}

class _AnswerCard extends StatelessWidget {
  const _AnswerCard({required this.index, required this.answer});
  final int index;
  final InterviewAnswer answer;

  @override
  Widget build(BuildContext context) {
    final m = answer.scores.metrics;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                      color: AppColors.primaryTint,
                      borderRadius: BorderRadius.circular(6)),
                  child: Text('Q$index',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryBright,
                          fontSize: 12)),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(answer.questionText,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 14)),
                ),
                Pill('${answer.scores.overall.toStringAsFixed(0)}%'),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _Metric(label: 'Words', value: '${m['word_count']}'),
                _Metric(label: 'Duration', value: '${m['duration_seconds']}s'),
                _Metric(label: 'WPM', value: '${m['words_per_minute']}'),
                _Metric(label: 'Fillers', value: '${m['filler_count']}'),
                _Metric(
                    label: 'Keyword cover',
                    value: '${(m['keyword_matches'] as List?)?.length ?? 0} / ${m['keyword_total']}'),
                if (((m['point_total'] as num?) ?? 0) > 0)
                  _Metric(
                      label: 'Key points',
                      value: '${(m['points_covered'] as List?)?.length ?? 0} / ${m['point_total']}'),
                _Metric(
                    label: 'Content checked by',
                    value: m['content_scored_by'] == 'ai' ? 'AI' : 'fixed rules'),
              ],
            ),
            const SizedBox(height: 10),
            _Bar(label: 'Delivery', value: answer.scores.delivery),
            const SizedBox(height: 6),
            _Bar(label: 'Content', value: answer.scores.content),
            const SizedBox(height: 10),
            if ((m['feedback'] ?? '').toString().isNotEmpty) ...[
              Text('AI feedback: ${m['feedback']}',
                  style: const TextStyle(fontSize: 13, color: AppColors.textBody, height: 1.4)),
              const SizedBox(height: 10),
            ],
            if (answer.transcript.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(answer.transcript,
                    style: const TextStyle(
                        fontSize: 13, color: AppColors.textBody, height: 1.4)),
              ),
          ],
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$label: ', style: const TextStyle(color: AppColors.textSubtle, fontSize: 12)),
          Text(value,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
        ],
      ),
    );
  }
}

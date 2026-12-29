import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/expanded_when.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/gradient_text.dart';
import '../study_models.dart';
import '../study_providers.dart';

/// Study Planner + Pomodoro Timer (Phase 22).
class StudyScreen extends ConsumerStatefulWidget {
  const StudyScreen({super.key});
  @override
  ConsumerState<StudyScreen> createState() => _StudyScreenState();
}

class _StudyScreenState extends ConsumerState<StudyScreen> {
  // Pomodoro timer state
  int _secondsRemaining = 25 * 60;
  int _totalSeconds = 25 * 60;
  bool _running = false;
  Timer? _timer;
  String _mode = 'focus'; // focus, short_break, long_break

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _setMode(String mode) {
    setState(() {
      _mode = mode;
      _running = false;
      _timer?.cancel();
      switch (mode) {
        case 'focus':
          _totalSeconds = 25 * 60;
          break;
        case 'short_break':
          _totalSeconds = 5 * 60;
          break;
        case 'long_break':
          _totalSeconds = 15 * 60;
          break;
      }
      _secondsRemaining = _totalSeconds;
    });
  }

  void _toggleTimer() {
    if (_running) {
      _timer?.cancel();
      setState(() => _running = false);
    } else {
      setState(() => _running = true);
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (_secondsRemaining <= 1) {
          t.cancel();
          _onSessionComplete();
        } else {
          setState(() => _secondsRemaining--);
        }
      });
    }
  }

  void _resetTimer() {
    _timer?.cancel();
    setState(() {
      _running = false;
      _secondsRemaining = _totalSeconds;
    });
  }

  Future<void> _onSessionComplete() async {
    setState(() {
      _running = false;
      _secondsRemaining = 0;
    });
    // Log only focus sessions
    if (_mode == 'focus') {
      try {
        await ref
            .read(studyActionsProvider)
            .logSession(_totalSeconds ~/ 60, kind: 'pomodoro');
      } catch (_) {}
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                '🎉 Focus session complete — ${_totalSeconds ~/ 60} minutes logged!'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    }
    Future.delayed(const Duration(seconds: 1), () {
      if (mounted) {
        setState(() => _secondsRemaining = _totalSeconds);
      }
    });
  }

  String _formatTime(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final overviewAsync = ref.watch(studyOverviewProvider);
    final progress = 1 - (_secondsRemaining / _totalSeconds);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 48),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Hero(),
              const SizedBox(height: 24),
              LayoutBuilder(builder: (c, cs) {
                final wide = cs.maxWidth >= 900;
                return Flex(
                  direction: wide ? Axis.horizontal : Axis.vertical,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ExpandedWhen(
                      wide: wide,
                      flex: 3,
                      child: _PomodoroCard(
                        mode: _mode,
                        running: _running,
                        secondsRemaining: _secondsRemaining,
                        totalSeconds: _totalSeconds,
                        progress: progress,
                        formatTime: _formatTime,
                        onSetMode: _setMode,
                        onToggle: _toggleTimer,
                        onReset: _resetTimer,
                      ),
                    ),
                    SizedBox(width: wide ? 18 : 0, height: wide ? 0 : 18),
                    ExpandedWhen(
                      wide: wide,
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          overviewAsync.when(
                            loading: () => const SizedBox(height: 180),
                            error: (e, _) => Text(
                              e.toString(),
                              style: const TextStyle(
                                  color: AppColors.danger),
                            ),
                            data: (o) => _StatsCard(overview: o),
                          ),
                          const SizedBox(height: 18),
                          overviewAsync.when(
                            loading: () => const SizedBox(height: 180),
                            error: (_, __) => const SizedBox.shrink(),
                            data: (o) => _WeekChart(data: o.chart),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              }),
            ],
          ),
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
              Icon(Icons.timer_outlined, color: Colors.white, size: 26),
              SizedBox(width: 12),
              Flexible(
                child: Text(
                  'Study Planner & Pomodoro',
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
            'Focus sprints · daily goal · streak tracking — all tied to your learning roadmap.',
            style: TextStyle(color: Colors.white70, fontSize: 15),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 600.ms).slideY(begin: 0.1);
  }
}

class _PomodoroCard extends StatelessWidget {
  const _PomodoroCard({
    required this.mode,
    required this.running,
    required this.secondsRemaining,
    required this.totalSeconds,
    required this.progress,
    required this.formatTime,
    required this.onSetMode,
    required this.onToggle,
    required this.onReset,
  });

  final String mode;
  final bool running;
  final int secondsRemaining;
  final int totalSeconds;
  final double progress;
  final String Function(int) formatTime;
  final ValueChanged<String> onSetMode;
  final VoidCallback onToggle;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(28),
      hoverable: false,
      child: Column(
        children: [
          // Makes the card as wide as the ones below it.
          const SizedBox(width: double.infinity),
          // Mode tabs
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 10,
            children: [
              _ModeChip(
                label: 'Focus',
                duration: '25 min',
                active: mode == 'focus',
                onTap: () => onSetMode('focus'),
              ),
              _ModeChip(
                label: 'Short Break',
                duration: '5 min',
                active: mode == 'short_break',
                onTap: () => onSetMode('short_break'),
              ),
              _ModeChip(
                label: 'Long Break',
                duration: '15 min',
                active: mode == 'long_break',
                onTap: () => onSetMode('long_break'),
              ),
            ],
          ),
          const SizedBox(height: 40),

          // Circular timer
          SizedBox(
            width: 260,
            height: 260,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 260,
                  height: 260,
                  child: CustomPaint(
                    painter: _TimerRingPainter(progress: progress),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      mode.replaceAll('_', ' ').toUpperCase(),
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 10),
                    GradientText(
                      formatTime(secondsRemaining),
                      style: const TextStyle(
                        fontSize: 64,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -2,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      running ? 'Keep going!' : 'Ready when you are',
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),

          // Controls
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 14,
            runSpacing: 10,
            children: [
              GhostButton(
                label: 'Reset',
                icon: Icons.refresh,
                onPressed: onReset,
                height: 52,
              ),
              GradientButton(
                label: running ? 'Pause' : 'Start',
                icon: running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                onPressed: onToggle,
                height: 52,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            mode == 'focus'
                ? '💡 Deep focus. Silence phone. Tackle one task.'
                : '☕ Take a break — stretch, breathe, hydrate.',
            textAlign: TextAlign.center,
            style:
                const TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({
    required this.label,
    required this.duration,
    required this.active,
    required this.onTap,
  });
  final String label;
  final String duration;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          gradient: active ? AppGradients.aurora : null,
          color: active ? null : AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? Colors.transparent : AppColors.border,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                color: active ? Colors.white : AppColors.textBody,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              duration,
              style: TextStyle(
                color:
                    active ? Colors.white70 : AppColors.textMuted,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimerRingPainter extends CustomPainter {
  _TimerRingPainter({required this.progress});
  final double progress;
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 10;
    // Background track
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = const Color(0x1AFFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14,
    );
    // Progress arc
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      Paint()
        ..shader = const SweepGradient(
          startAngle: 0,
          endAngle: 2 * math.pi,
          colors: [
            Color(0xFF8B5CF6),
            Color(0xFFEC4899),
            Color(0xFF22D3EE),
            Color(0xFF8B5CF6),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius))
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 14,
    );
  }

  @override
  bool shouldRepaint(covariant _TimerRingPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({required this.overview});
  final StudyOverview overview;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.local_fire_department,
                  color: AppColors.warning, size: 22),
              const SizedBox(width: 8),
              Text(
                '${overview.streakDays}-day streak',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.text,
                  letterSpacing: -0.3,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            "Keep showing up — compounding beats intensity.",
            style:
                TextStyle(color: AppColors.textMuted, fontSize: 12.5),
          ),
          const SizedBox(height: 18),
          _StatRow(
            icon: Icons.today_outlined,
            label: 'Today',
            value:
                '${overview.todayMinutes} / ${overview.dailyGoalMinutes} min',
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: TweenAnimationBuilder<double>(
              tween: Tween(
                  begin: 0, end: (overview.goalPercent / 100).clamp(0, 1)),
              duration: const Duration(milliseconds: 1000),
              curve: Curves.easeOutCubic,
              builder: (c, v, _) => Stack(
                children: [
                  Container(
                    height: 10,
                    color: AppColors.surfaceElevated,
                  ),
                  FractionallySizedBox(
                    widthFactor: v,
                    child: Container(
                      height: 10,
                      decoration: const BoxDecoration(
                        gradient: AppGradients.aurora,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _StatRow(
            icon: Icons.calendar_view_week_outlined,
            label: 'This week',
            value: '${overview.weekMinutes} min',
          ),
          const SizedBox(height: 10),
          _StatRow(
            icon: Icons.bolt_outlined,
            label: 'Sessions today',
            value: '${overview.sessionsToday}',
          ),
        ],
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow(
      {required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 14, color: AppColors.textMuted),
        const SizedBox(width: 8),
        Text(label,
            style: const TextStyle(
                color: AppColors.textMuted, fontSize: 12.5)),
        const Spacer(),
        Text(
          value,
          style: const TextStyle(
            color: AppColors.text,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _WeekChart extends StatelessWidget {
  const _WeekChart({required this.data});
  final List<StudyDay> data;
  @override
  Widget build(BuildContext context) {
    final maxVal = data.isEmpty
        ? 1
        : data.map((d) => d.minutes).reduce(math.max).clamp(1, 1000);
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'This Week',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.text,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 110,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final d in data)
                  Expanded(
                    child: Padding(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 3),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (d.minutes > 0)
                            Text(
                              '${d.minutes}m',
                              style: const TextStyle(
                                fontSize: 9,
                                color: AppColors.textMuted,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          const SizedBox(height: 2),
                          TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: d.minutes / maxVal),
                            duration: const Duration(milliseconds: 900),
                            curve: Curves.easeOutCubic,
                            builder: (c, v, _) => Container(
                              height: 62 * v,
                              decoration: BoxDecoration(
                                gradient: d.minutes > 0
                                    ? AppGradients.aurora
                                    : null,
                                color: d.minutes > 0
                                    ? null
                                    : AppColors.surfaceElevated,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            d.day,
                            style: const TextStyle(
                              fontSize: 10,
                              color: AppColors.textSubtle,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

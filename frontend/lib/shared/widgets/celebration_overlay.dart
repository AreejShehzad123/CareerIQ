import 'dart:math' as math;

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Celebration overlay — a confetti burst from top-center + optional toast.
/// Use for achievement unlocks, milestone completions, etc.
class CelebrationController {
  CelebrationController()
      : _confetti = ConfettiController(
          duration: const Duration(seconds: 2),
        );

  final ConfettiController _confetti;

  void celebrate() {
    _confetti.play();
  }

  void dispose() {
    _confetti.dispose();
  }
}

class CelebrationOverlay extends StatelessWidget {
  const CelebrationOverlay({
    super.key,
    required this.controller,
  });

  final CelebrationController controller;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConfettiWidget(
        confettiController: controller._confetti,
        blastDirection: math.pi / 2, // downward
        blastDirectionality: BlastDirectionality.explosive,
        emissionFrequency: 0.05,
        numberOfParticles: 30,
        maxBlastForce: 20,
        minBlastForce: 8,
        gravity: 0.15,
        shouldLoop: false,
        colors: const [
          AppColors.primary,
          AppColors.primaryBright,
          AppColors.accent,
          AppColors.accentBright,
          AppColors.pink,
          AppColors.pinkBright,
          Colors.white,
          AppColors.warning,
        ],
      ),
    );
  }
}

/// A simple "You unlocked X" animated toast — slides in top-right.
class UnlockedToast extends StatefulWidget {
  const UnlockedToast({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
  });
  final String title;
  final String subtitle;
  final IconData icon;

  static void show(
    BuildContext context, {
    required String title,
    required String subtitle,
    IconData icon = Icons.emoji_events,
    Duration duration = const Duration(seconds: 4),
  }) {
    final overlay = Overlay.of(context);
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (c) => Positioned(
        top: 24,
        right: 24,
        child: Material(
          color: Colors.transparent,
          child: UnlockedToast(
              title: title, subtitle: subtitle, icon: icon),
        ),
      ),
    );
    overlay.insert(entry);
    Future.delayed(duration, () {
      if (entry.mounted) entry.remove();
    });
  }

  @override
  State<UnlockedToast> createState() => _UnlockedToastState();
}

class _UnlockedToastState extends State<UnlockedToast>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _c.forward();
    // Auto slide out after 3.5s
    Future.delayed(const Duration(milliseconds: 3500), () {
      if (mounted) _c.reverse();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(1.2, 0),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: _c, curve: Curves.easeOutCubic)),
      child: FadeTransition(
        opacity: _c,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 360),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: AppGradients.aurora,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.5),
                blurRadius: 32,
                spreadRadius: -4,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(widget.icon, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Achievement Unlocked!',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.subtitle,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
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

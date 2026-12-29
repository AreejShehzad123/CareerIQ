import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

const mysticGold = Color(0xFFF5C451);
const _goldDeep = Color(0xFFB8862F);
const mysticGradient = LinearGradient(
  colors: [Color(0xFF2E1065), Color(0xFF5B21B6), Color(0xFF7C3AED)],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

/// A purple night sky with golden stars, behind the page header.
class NightSky extends StatelessWidget {
  const NightSky({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: mysticGradient,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: mysticGold.withValues(alpha: 0.45)),
        ),
        child: CustomPaint(
          painter: const _Stars(),
          child: Padding(padding: const EdgeInsets.all(28), child: child),
        ),
      );
}

class _Stars extends CustomPainter {
  const _Stars();

  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(7); // the same sky every time
    for (var i = 0; i < 70; i++) {
      canvas.drawCircle(
        Offset(random.nextDouble() * size.width, random.nextDouble() * size.height),
        0.5 + random.nextDouble() * 1.3,
        Paint()..color = mysticGold.withValues(alpha: 0.12 + random.nextDouble() * 0.4),
      );
    }
    // A crescent moon where there is room for it.
    if (size.width > 700) {
      final center = Offset(size.width - 90, 72);
      final moon = Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: center, radius: 36)),
        Path()..addOval(Rect.fromCircle(center: center + const Offset(15, -8), radius: 31)),
      );
      canvas.drawPath(moon, Paint()..color = mysticGold.withValues(alpha: 0.85));
    }
  }

  @override
  bool shouldRepaint(_Stars oldDelegate) => false;
}

class MysticCard extends StatelessWidget {
  const MysticCard({super.key, required this.child, this.padding = const EdgeInsets.all(20)});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF1B1340), AppColors.surface],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: mysticGold.withValues(alpha: 0.22)),
        ),
        child: child,
      );
}

/// A golden circle with a number or an icon.
class NumberMedal extends StatelessWidget {
  const NumberMedal({super.key, this.text, this.icon, this.size = 62});
  final String? text;
  final IconData? icon;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(colors: [Color(0xFF3B1A86), Color(0xFF6D28D9)]),
          border: Border.all(color: mysticGold, width: 2),
          boxShadow: [
            BoxShadow(color: _goldDeep.withValues(alpha: 0.45), blurRadius: 16, spreadRadius: -2),
          ],
        ),
        child: icon != null
            ? Icon(icon, color: mysticGold, size: size * 0.5)
            : Padding(
                padding: EdgeInsets.all(size * 0.12),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    text ?? '',
                    style: TextStyle(
                        color: mysticGold, fontSize: size * 0.42, fontWeight: FontWeight.w900),
                  ),
                ),
              ),
      );
}

class MysticChip extends StatelessWidget {
  const MysticChip(this.text, {super.key, this.swatch});
  final String text;
  final Color? swatch;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.primaryTint,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.borderStrong),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (swatch != null) ...[
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                    color: swatch, shape: BoxShape.circle, border: Border.all(color: Colors.white38)),
              ),
              const SizedBox(width: 7),
            ],
            Flexible(
              child: Text(text,
                  style: const TextStyle(
                      color: AppColors.text, fontSize: 12.5, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      );
}

class NoteBox extends StatelessWidget {
  const NoteBox(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.info_outline, color: AppColors.textMuted, size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(text,
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5, height: 1.5)),
            ),
          ],
        ),
      );
}

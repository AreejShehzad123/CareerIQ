import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Full-screen animated gradient blob background — the signature "aurora" look.
/// Two colored orbs drift slowly, blurred heavily. Sits behind everything,
/// below your page scaffold.
class AuroraBackground extends StatefulWidget {
  const AuroraBackground({super.key, this.child, this.intensity = 1.0});
  final Widget? child;
  final double intensity;

  @override
  State<AuroraBackground> createState() => _AuroraBackgroundState();
}

class _AuroraBackgroundState extends State<AuroraBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    )..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Base deep-navy canvas
        Container(color: AppColors.background),
        // Animated orbs
        AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            return CustomPaint(
              painter: _AuroraPainter(
                t: _c.value,
                intensity: widget.intensity,
              ),
            );
          },
        ),
        // Grid overlay (very subtle)
        const _GridOverlay(),
        if (widget.child != null) widget.child!,
      ],
    );
  }
}

class _AuroraPainter extends CustomPainter {
  _AuroraPainter({required this.t, required this.intensity});
  final double t;
  final double intensity;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Three orbs drifting with sine waves
    _orb(
      canvas,
      Offset(w * (0.2 + 0.15 * math.sin(t * 2 * math.pi)),
          h * (0.25 + 0.08 * math.cos(t * 2 * math.pi))),
      r: math.max(w, h) * 0.45,
      color: const Color(0xFF8B5CF6), // violet
      opacity: 0.55 * intensity,
    );
    _orb(
      canvas,
      Offset(w * (0.85 + 0.1 * math.cos(t * 2 * math.pi + 1.2)),
          h * (0.6 + 0.1 * math.sin(t * 2 * math.pi + 1.2))),
      r: math.max(w, h) * 0.4,
      color: const Color(0xFF22D3EE), // cyan
      opacity: 0.45 * intensity,
    );
    _orb(
      canvas,
      Offset(w * (0.5 + 0.2 * math.sin(t * 2 * math.pi + 2.5)),
          h * (0.9 + 0.05 * math.cos(t * 2 * math.pi + 2.5))),
      r: math.max(w, h) * 0.35,
      color: const Color(0xFFEC4899), // pink
      opacity: 0.35 * intensity,
    );
  }

  void _orb(Canvas canvas, Offset c,
      {required double r, required Color color, required double opacity}) {
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [color.withValues(alpha: opacity), color.withValues(alpha: 0)],
      ).createShader(Rect.fromCircle(center: c, radius: r))
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 120);
    canvas.drawCircle(c, r, paint);
  }

  @override
  bool shouldRepaint(covariant _AuroraPainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.intensity != intensity;
}

class _GridOverlay extends StatelessWidget {
  const _GridOverlay();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        size: Size.infinite,
        painter: _GridPainter(),
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x08FFFFFF)
      ..strokeWidth = 1;
    const step = 56.0;
    for (double x = 0; x <= size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y <= size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

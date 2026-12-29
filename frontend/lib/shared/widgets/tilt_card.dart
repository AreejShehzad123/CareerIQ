import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// A card that tilts in 3D space following the mouse cursor.
/// Wrap any widget to get the effect. On touch devices, no-op.
class TiltCard extends StatefulWidget {
  const TiltCard({
    super.key,
    required this.child,
    this.maxTilt = 8.0,
    this.perspective = 0.001,
    this.scaleOnHover = 1.02,
    this.enableShine = true,
  });

  final Widget child;
  final double maxTilt; // degrees
  final double perspective;
  final double scaleOnHover;
  final bool enableShine;

  @override
  State<TiltCard> createState() => _TiltCardState();
}

class _TiltCardState extends State<TiltCard> {
  double _dx = 0;
  double _dy = 0;
  bool _hover = false;

  void _onHover(PointerHoverEvent e) {
    // The laid-out size: height constraints are often infinite, which would make
    // the tilt NaN and the card vanish.
    final size = context.size;
    if (size == null || size.isEmpty) return;
    final cx = size.width / 2;
    final cy = size.height / 2;
    setState(() {
      _dx = (e.localPosition.dx - cx) / cx;
      _dy = (e.localPosition.dy - cy) / cy;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Builder(builder: (context) {
      final rotX = -_dy * widget.maxTilt * (3.14159 / 180);
      final rotY = _dx * widget.maxTilt * (3.14159 / 180);

      return MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() {
          _hover = false;
          _dx = 0;
          _dy = 0;
        }),
        onHover: _onHover,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 100),
          curve: Curves.easeOut,
          transform: Matrix4.identity()
            ..setEntry(3, 2, widget.perspective)
            ..rotateX(_hover ? rotX : 0)
            ..rotateY(_hover ? rotY : 0)
            // ignore: deprecated_member_use
            ..scale(_hover ? widget.scaleOnHover : 1.0),
          transformAlignment: Alignment.center,
          child: Stack(
            children: [
              widget.child,
              if (widget.enableShine && _hover)
                Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 220),
                      opacity: _hover ? 0.18 : 0,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: RadialGradient(
                              center: Alignment(_dx, _dy),
                              radius: 1.2,
                              colors: const [
                                Colors.white,
                                Color(0x00FFFFFF),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }
}

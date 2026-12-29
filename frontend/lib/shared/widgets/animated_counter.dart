import 'package:flutter/material.dart';

/// Count-up animation for stat tiles. Animates from 0 to [value] once when
/// first built and again whenever [value] changes.
class AnimatedCounter extends StatefulWidget {
  const AnimatedCounter({
    super.key,
    required this.value,
    required this.style,
    this.duration = const Duration(milliseconds: 1400),
    this.suffix = '',
    this.prefix = '',
  });

  final num value;
  final TextStyle style;
  final Duration duration;
  final String suffix;
  final String prefix;

  @override
  State<AnimatedCounter> createState() => _AnimatedCounterState();
}

class _AnimatedCounterState extends State<AnimatedCounter>
    with SingleTickerProviderStateMixin {
  late AnimationController _c;
  late Animation<double> _anim;
  num _from = 0;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: widget.duration);
    _anim = Tween<double>(begin: 0, end: widget.value.toDouble())
        .chain(CurveTween(curve: Curves.easeOutCubic))
        .animate(_c);
    _c.forward();
  }

  @override
  void didUpdateWidget(covariant AnimatedCounter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _from = oldWidget.value;
      _anim = Tween<double>(begin: _from.toDouble(), end: widget.value.toDouble())
          .chain(CurveTween(curve: Curves.easeOutCubic))
          .animate(_c);
      _c
        ..reset()
        ..forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, _) {
        final current = widget.value is int
            ? _anim.value.round().toString()
            : _anim.value.toStringAsFixed(1);
        return Text(
          '${widget.prefix}$current${widget.suffix}',
          style: widget.style,
        );
      },
    );
  }
}

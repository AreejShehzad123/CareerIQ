import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Renders text with a gradient fill using a ShaderMask.
/// Use for hero headlines and emphasis spans.
class GradientText extends StatelessWidget {
  const GradientText(
    this.text, {
    super.key,
    required this.style,
    this.gradient,
    this.textAlign,
    this.maxLines,
  });

  final String text;
  final TextStyle style;
  final Gradient? gradient;
  final TextAlign? textAlign;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final grad = gradient ?? AppGradients.headline;
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) => grad.createShader(
        Rect.fromLTWH(0, 0, bounds.width, bounds.height),
      ),
      child: Text(
        text,
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: maxLines != null ? TextOverflow.ellipsis : null,
        style: style.copyWith(color: Colors.white),
      ),
    );
  }
}

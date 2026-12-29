import 'dart:ui';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// A frosted-glass card on the dark background.
/// Uses BackdropFilter + translucent fill + 1px border for the "SaaS card" look.
/// Hover lifts the card and intensifies the border (web/desktop only).
class GlassCard extends StatefulWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(22),
    this.radius = 20,
    this.borderGradient,
    this.hoverable = true,
    this.glow = true,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Gradient? borderGradient; // optional gradient border
  final bool hoverable;
  final bool glow;
  final VoidCallback? onTap;

  @override
  State<GlassCard> createState() => _GlassCardState();
}

class _GlassCardState extends State<GlassCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final border = widget.borderGradient != null
        ? widget.borderGradient!
        : LinearGradient(
            colors: _hover
                ? [AppColors.primaryBright, AppColors.accent]
                : [AppColors.border, AppColors.border],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          );

    final card = AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      transform: Matrix4.translationValues(0, _hover && widget.hoverable ? -3 : 0, 0),
      child: Stack(
        children: [
          // Gradient border via padding trick
          Container(
            padding: const EdgeInsets.all(1.1),
            decoration: BoxDecoration(
              gradient: border,
              borderRadius: BorderRadius.circular(widget.radius),
              boxShadow: widget.glow && _hover
                  ? [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.25),
                        blurRadius: 32,
                        spreadRadius: -4,
                        offset: const Offset(0, 10),
                      ),
                    ]
                  : null,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(widget.radius - 1),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                child: Container(
                  padding: widget.padding,
                  decoration: BoxDecoration(
                    color: AppColors.surface.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(widget.radius - 1),
                  ),
                  child: widget.child,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (widget.onTap == null && !widget.hoverable) return card;

    return MouseRegion(
      cursor: widget.onTap != null ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(onTap: widget.onTap, child: card),
    );
  }
}

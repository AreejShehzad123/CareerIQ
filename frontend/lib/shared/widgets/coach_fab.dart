import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';

/// Floating coach button — bottom-right, always visible.
/// Hides on the /coach screen itself to avoid a button-opening-itself loop.
class CoachFab extends StatefulWidget {
  const CoachFab({super.key, required this.currentPath, this.visible = true});
  final String currentPath;
  final bool visible;

  @override
  State<CoachFab> createState() => _CoachFabState();
}

class _CoachFabState extends State<CoachFab> {
  bool _hover = false;
  bool _showHint = true;

  @override
  void initState() {
    super.initState();
    // Hide hint after 5s
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted) setState(() => _showHint = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    // Don't show on the coach screen itself
    if (widget.currentPath == '/coach') return const SizedBox.shrink();

    final phone = MediaQuery.sizeOf(context).width < 600;
    final size = phone ? 52.0 : 60.0;
    return Positioned(
      bottom: phone ? 14 : 24,
      right: phone ? 14 : 24,
      child: IgnorePointer(
        ignoring: !widget.visible,
        child: AnimatedOpacity(
          opacity: widget.visible ? 1 : 0,
          duration: const Duration(milliseconds: 180),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_showHint && _hover)
                Container(
                  margin: const EdgeInsets.only(right: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.3),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: const Text(
                    'Chat with CareerIQ Coach',
                    style: TextStyle(
                      color: AppColors.text,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ).animate().fadeIn(duration: 200.ms).slideX(begin: 0.2),
              MouseRegion(
                cursor: SystemMouseCursors.click,
                onEnter: (_) => setState(() {
                  _hover = true;
                  _showHint = true;
                }),
                onExit: (_) => setState(() => _hover = false),
                child: GestureDetector(
                  onTap: () => context.go('/coach'),
                  child: Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                      gradient: AppGradients.aurora,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.5),
                          blurRadius: 24,
                          spreadRadius: _hover ? 2 : -2,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Stack(
                      children: [
                        const Center(
                          child: Icon(
                            Icons.smart_toy_outlined,
                            semanticLabel: 'Open Career Coach',
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                        // Online pulsing dot
                        Positioned(
                          top: 10,
                          right: 10,
                          child: Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: Colors.greenAccent.shade400,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 2,
                              ),
                            ),
                          ).animate(onPlay: (c) => c.repeat(reverse: true)).scale(
                                begin: const Offset(1, 1),
                                end: const Offset(1.2, 1.2),
                                duration: 1000.ms,
                              ),
                        ),
                      ],
                    ),
                  ).animate(onPlay: (c) => c.repeat(reverse: true)).scale(
                        begin: const Offset(1, 1),
                        end: const Offset(1.03, 1.03),
                        duration: 2500.ms,
                        curve: Curves.easeInOut,
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

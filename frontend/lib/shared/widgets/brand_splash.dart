import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme/app_theme.dart';
import 'aurora_background.dart';

/// Branded loading splash — shown while app bootstraps (reading tokens, etc).
/// Animated logo + name + "Preparing your career journey..." tagline.
class BrandSplash extends StatelessWidget {
  const BrandSplash({super.key, this.tagline});
  final String? tagline;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AuroraBackground(
        intensity: 0.8,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Logo tile
              Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  gradient: AppGradients.aurora,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.6),
                      blurRadius: 40,
                      spreadRadius: -4,
                      offset: const Offset(0, 16),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.insights,
                  color: Colors.white,
                  size: 50,
                ),
              )
                  .animate()
                  .scale(
                    begin: const Offset(0.6, 0.6),
                    end: const Offset(1, 1),
                    duration: 700.ms,
                    curve: Curves.easeOutBack,
                  )
                  .then()
                  .shimmer(duration: 1200.ms, color: Colors.white54),

              const SizedBox(height: 28),

              // Brand name with gradient shimmer
              const Text(
                'CareerIQ',
                style: TextStyle(
                  fontSize: 42,
                  fontWeight: FontWeight.w800,
                  color: AppColors.text,
                  letterSpacing: -1.5,
                ),
              )
                  .animate()
                  .fadeIn(delay: 300.ms, duration: 600.ms)
                  .slideY(begin: 0.2, curve: Curves.easeOut),

              const SizedBox(height: 12),

              Text(
                tagline ??
                    'Preparing your career journey...',
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textMuted,
                  letterSpacing: 0.3,
                ),
              )
                  .animate()
                  .fadeIn(delay: 600.ms, duration: 600.ms),

              const SizedBox(height: 40),

              // Animated loading dots
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (int i = 0; i < 3; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          gradient: AppGradients.aurora,
                          shape: BoxShape.circle,
                        ),
                      )
                          .animate(onPlay: (c) => c.repeat(reverse: true))
                          .scale(
                            begin: const Offset(0.6, 0.6),
                            end: const Offset(1.3, 1.3),
                            delay: (i * 200).ms,
                            duration: 700.ms,
                            curve: Curves.easeInOut,
                          )
                          .fadeIn(
                            delay: (i * 200).ms,
                            duration: 700.ms,
                          ),
                    ),
                ],
              )
                  .animate()
                  .fadeIn(delay: 800.ms, duration: 500.ms),
            ],
          ),
        ),
      ),
    );
  }
}

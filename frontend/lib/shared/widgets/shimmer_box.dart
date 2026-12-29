import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// A shimmering skeleton box — replaces CircularProgressIndicator everywhere.
/// Animates a gradient shine from left to right across a dim box.
class ShimmerBox extends StatefulWidget {
  const ShimmerBox({
    super.key,
    required this.width,
    required this.height,
    this.radius = 8,
  });

  final double width;
  final double height;
  final double radius;

  @override
  State<ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<ShimmerBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.radius),
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              gradient: LinearGradient(
                begin: Alignment(-3 + 4 * _c.value, 0),
                end: Alignment(-1 + 4 * _c.value, 0),
                colors: const [
                  AppColors.surfaceElevated,
                  Color(0xFF2A2C5C),
                  AppColors.surfaceElevated,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A pre-built skeleton for a typical card (icon + title + rows).
class ShimmerCard extends StatelessWidget {
  const ShimmerCard({super.key, this.height = 200});
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: LayoutBuilder(
        builder: (context, cs) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                ShimmerBox(width: 40, height: 40, radius: 10),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ShimmerBox(
                        width: double.infinity,
                        height: 14,
                        radius: 4,
                      ),
                      SizedBox(height: 6),
                      ShimmerBox(width: 100, height: 10, radius: 4),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const ShimmerBox(
                width: double.infinity, height: 10, radius: 4),
            const SizedBox(height: 8),
            const ShimmerBox(width: 240, height: 10, radius: 4),
            if (cs.maxHeight >= 128) ...const [
              SizedBox(height: 8),
              ShimmerBox(width: 180, height: 10, radius: 4),
            ],
            if (cs.maxHeight >= 110) ...const [
              Spacer(),
              Row(
                children: [
                  ShimmerBox(width: 70, height: 24, radius: 999),
                  SizedBox(width: 8),
                  ShimmerBox(width: 70, height: 24, radius: 999),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A grid of shimmer cards (for the many list screens).
class ShimmerGrid extends StatelessWidget {
  const ShimmerGrid({
    super.key,
    this.columns = 3,
    this.count = 6,
    this.cardHeight = 200,
  });
  final int columns;
  final int count;
  final double cardHeight;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth >= 1100 ? columns : (c.maxWidth >= 720 ? 2 : 1);
      const gap = 18.0;
      final tileW = (c.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (int i = 0; i < count; i++)
            SizedBox(
              width: tileW,
              height: cardHeight,
              child: const ShimmerCard(),
            ),
        ],
      );
    });
  }
}

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Title + subtitle + linear progress bar shown above each assessment screen.
class AssessmentHeader extends StatelessWidget {
  const AssessmentHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.answered,
    required this.total,
  });

  final String title;
  final String subtitle;
  final int answered;
  final int total;

  @override
  Widget build(BuildContext context) {
    final pct = total == 0 ? 0.0 : answered / total;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(subtitle, style: const TextStyle(color: AppColors.textMuted)),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: pct,
                  minHeight: 8,
                  backgroundColor: AppColors.surfaceElevated,
                  color: AppColors.primary,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text('$answered of $total',
                style: const TextStyle(
                    fontWeight: FontWeight.w700, color: AppColors.primaryBright)),
          ],
        ),
      ],
    );
  }
}

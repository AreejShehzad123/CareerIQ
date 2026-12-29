import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// A 5-point selector (strongly disagree → strongly agree) that works on web,
/// tablet and phone. Current value is highlighted in the brand colour.
class LikertSelector extends StatelessWidget {
  const LikertSelector({
    super.key,
    required this.value,
    required this.onChanged,
    this.labels = const [
      'Strongly\ndisagree',
      'Disagree',
      'Neutral',
      'Agree',
      'Strongly\nagree',
    ],
  });

  final int? value;
  final ValueChanged<int> onChanged;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 420;
        const endStyle = TextStyle(fontSize: 12, color: AppColors.textMuted);
        return Column(
          children: [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (int i = 0; i < 5; i++) ...[
                    if (i > 0) SizedBox(width: narrow ? 6 : 8),
                    Expanded(
                      child: _Dot(
                        label: narrow ? '${i + 1}' : labels[i],
                        semanticLabel: labels[i].replaceAll('\n', ' '),
                        selected: value == (i + 1),
                        onTap: () => onChanged(i + 1),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            // Numbers alone do not say which end means "agree".
            if (narrow) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(child: Text(labels.first.replaceAll('\n', ' '), style: endStyle)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(labels.last.replaceAll('\n', ' '),
                        textAlign: TextAlign.end, style: endStyle),
                  ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({
    required this.label,
    required this.semanticLabel,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final String semanticLabel;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primary : AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: selected ? AppColors.primary : AppColors.border),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
            child: Center(
              child: Text(
                label,
                semanticsLabel: semanticLabel,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                  color: selected ? Colors.white : AppColors.textBody,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Row of 1-5 stars for the skills screen. 0 (no rating) renders empty.
class StarRating extends StatelessWidget {
  const StarRating({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final int value; // 0..5
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int i = 1; i <= 5; i++)
          IconButton(
            tooltip: '$i star${i == 1 ? '' : 's'}',
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.all(2),
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            icon: Icon(
              i <= value ? Icons.star_rounded : Icons.star_border_rounded,
              color: i <= value ? AppColors.warning : AppColors.textSubtle,
              size: 24,
            ),
            // Tapping the current value resets to 0 (skip).
            onPressed: () => onChanged(i == value ? 0 : i),
          ),
      ],
    );
  }
}

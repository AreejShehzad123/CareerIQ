import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../models/match_reason.dart';

/// Expandable list of what earned (or lost) points.
class WhyThisMatch extends StatefulWidget {
  const WhyThisMatch({super.key, required this.reasons});
  final List<MatchReason> reasons;

  @override
  State<WhyThisMatch> createState() => _WhyThisMatchState();
}

class _WhyThisMatchState extends State<WhyThisMatch> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextButton.icon(
          onPressed: () => setState(() => _open = !_open),
          style: TextButton.styleFrom(
            foregroundColor: AppColors.primaryBright,
            padding: const EdgeInsets.symmetric(horizontal: 4),
          ),
          icon: Icon(_open ? Icons.expand_less : Icons.expand_more, size: 18),
          label: const Text('Why this match?',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
        ),
        if (_open)
          for (final r in widget.reasons)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    r.matched ? Icons.check_circle : Icons.remove_circle_outline,
                    size: 14,
                    color: r.matched ? AppColors.success : AppColors.textMuted,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(r.text,
                        style: const TextStyle(
                            color: AppColors.textBody,
                            fontSize: 12,
                            height: 1.35)),
                  ),
                  const SizedBox(width: 6),
                  Text('${r.points.round()}/${r.maxPoints}',
                      style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700)),
                ],
              ),
            ),
      ],
    );
  }
}

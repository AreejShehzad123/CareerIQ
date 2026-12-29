import 'package:flutter/material.dart';

import '../../core/layout/app_card.dart';
import '../../core/layout/nav_items.dart';
import '../../core/theme/app_theme.dart';

/// Placeholder for modules scheduled for a later build phase. Shows no fake results.
class ComingSoonScreen extends StatelessWidget {
  const ComingSoonScreen({super.key, required this.item});

  final NavItem item;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: AppCard(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(color: AppColors.primaryTint, borderRadius: BorderRadius.circular(14)),
                  child: Icon(item.icon, color: AppColors.primary),
                ),
                const SizedBox(height: 16),
                Text(item.label, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text(
                  'This module is being built in phase ${item.phase}. It will use real data from your account, not sample results.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.textMuted, height: 1.5),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/glass_card.dart';
import '../../shared/widgets/gradient_button.dart';
import '../../shared/widgets/shimmer_box.dart';

/// What the server suggests on one page for the student's careers and field.
class ForField {
  ForField.fromJson(Map<String, dynamic> j, String section)
      : needsAssessment = j['status'] == 'needs_assessment',
        field = j['field'] as String? ?? '',
        fieldUsed = j['field_used'] as bool? ?? false,
        careers = (j['careers'] as List? ?? []).cast<String>(),
        items = ((j[section] as Map?)?['items'] as List? ?? []).cast<Map<String, dynamic>>(),
        message = (j[section] as Map?)?['message'] as String? ?? '';

  final bool needsAssessment;
  final String field; // from the profile, '' if not set
  final bool fieldUsed; // false if the field is empty or unknown to us
  final List<String> careers;
  final List<Map<String, dynamic>> items;
  final String message; // why there are no items
}

/// By page: universities, events or certifications. autoDispose so a newly completed
/// assessment shows up on the next visit.
final forFieldProvider = FutureProvider.autoDispose.family<ForField, String>((ref, section) async {
  final res = await ref
      .watch(apiClientProvider)
      .getJson('/recommendations/for-me', query: {'only': section});
  return ForField.fromJson(res, section);
});

/// "Recommended for your field", the same on all three pages. [grid] draws the items with
/// the page's own cards.
class ForFieldSection extends ConsumerWidget {
  const ForFieldSection({super.key, required this.section, required this.grid, this.hint = ''});
  final String section;
  final Widget Function(List<Map<String, dynamic>> items) grid;
  final String hint; // about the source of the items

  static String _note(ForField r) {
    final careers = r.careers.take(3).join(', ');
    return r.fieldUsed
        ? 'Recommendations are based on your field (${r.field}) and the top careers from your '
            'assessment: $careers.'
        : 'Recommendations are based on the top careers from your assessment: $careers.';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(forFieldProvider(section));
    const muted = TextStyle(color: AppColors.textMuted, fontSize: 13, height: 1.4);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '🎯 Recommended for your field',
          style: TextStyle(
              color: AppColors.text, fontSize: 21, fontWeight: FontWeight.w800, letterSpacing: -0.4),
        ),
        const SizedBox(height: 6),
        async.when(
          loading: () => const ShimmerGrid(columns: 3, count: 3, cardHeight: 320),
          error: (e, _) => Text(e.toString(), style: const TextStyle(color: AppColors.danger)),
          data: (r) => r.needsAssessment
              ? const _Prompt(
                  text: 'Complete your assessment first. Suggestions for your careers and your '
                      'field of study will then appear here.',
                  button: 'Complete your assessment',
                  route: '/personality',
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_note(r), style: muted),
                    if (hint.isNotEmpty && r.items.isNotEmpty) Text(hint, style: muted),
                    const SizedBox(height: 14),
                    if (r.items.isEmpty) _Prompt(text: r.message) else grid(r.items),
                    if (!r.fieldUsed) ...[
                      const SizedBox(height: 14),
                      _Prompt(
                        text: r.field.isEmpty
                            ? 'Add your field of study to your profile to get suggestions for it too.'
                            : 'We could not match your field "${r.field}". Try a common name in your '
                                'profile, such as Computer Science or Law.',
                        button: 'Open profile',
                        route: '/profile',
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

/// Why an item is suggested, for the top of its card.
class WhyRecommended extends StatelessWidget {
  const WhyRecommended(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.check_circle, size: 15, color: AppColors.success),
            const SizedBox(width: 6),
            Expanded(
              child: Text(text,
                  style: const TextStyle(
                      color: AppColors.textBody,
                      fontSize: 12.5,
                      height: 1.35,
                      fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );
}

/// Marks an item that was read from another website, and names it.
class LiveSource extends StatelessWidget {
  const LiveSource(this.source, {super.key});
  final String source;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.primaryTint,
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Text('LIVE',
                  style: TextStyle(
                      color: AppColors.accentBright, fontSize: 10.5, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text('via $source',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
            ),
          ],
        ),
      );
}

class _Prompt extends StatelessWidget {
  const _Prompt({required this.text, this.button, this.route});
  final String text;
  final String? button;
  final String? route;

  @override
  Widget build(BuildContext context) => GlassCard(
        padding: const EdgeInsets.all(24),
        hoverable: false,
        child: SizedBox(
          width: double.infinity,
          child: Column(
            children: [
              Text(text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.textMuted, height: 1.5)),
              if (button != null) ...[
                const SizedBox(height: 16),
                GhostButton(label: button!, height: 42, onPressed: () => context.go(route!)),
              ],
            ],
          ),
        ),
      );
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';

/// Slugs of the careers this student saved.
final careerChoicesProvider = FutureProvider.autoDispose<Set<String>>((ref) async {
  final res = await ref.watch(apiClientProvider).getJson('/career-choices');
  return {for (final c in res['items'] as List? ?? []) (c as Map)['career_slug'] as String};
});

/// Saves a recommended career, or removes it again.
class SaveCareerButton extends ConsumerStatefulWidget {
  const SaveCareerButton({super.key, required this.slug});
  final String slug;

  @override
  ConsumerState<SaveCareerButton> createState() => _SaveCareerButtonState();
}

class _SaveCareerButtonState extends ConsumerState<SaveCareerButton> {
  bool _busy = false;

  Future<void> _toggle(bool saved) async {
    final messenger = ScaffoldMessenger.of(context);
    final api = ref.read(apiClientProvider);
    final path = '/career-choices/${widget.slug}';
    setState(() => _busy = true);
    try {
      if (saved) {
        await api.delete(path);
      } else {
        await api.postJson(path);
      }
      // Wait for the new list, so the button never shows the old state again.
      if (mounted) {
        ref.invalidate(careerChoicesProvider);
        await ref.read(careerChoicesProvider.future);
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(
        content: Text(e is ApiException ? e.message : 'Could not save your choice.'),
        backgroundColor: AppColors.danger,
      ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final choices = ref.watch(careerChoicesProvider);
    final saved = choices.valueOrNull?.contains(widget.slug) ?? false;
    return OutlinedButton.icon(
      onPressed: _busy || choices.isLoading ? null : () => _toggle(saved),
      icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border, size: 16),
      label: Text(saved ? 'Saved' : 'Save this career'),
    );
  }
}

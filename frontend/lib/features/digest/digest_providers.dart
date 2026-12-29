import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import 'digest_models.dart';

/// Shown when the CareerIQ server itself cannot be reached.
const offlineQuote = DailyText(
  body: 'A journey of a thousand miles begins with a single step.',
  author: 'Lao Tzu',
);
const offlineFact = DailyText(
  body: 'The word "algorithm" comes from the name of al-Khwarizmi, a mathematician '
      'who worked in Baghdad in the ninth century.',
);

final digestProvider = FutureProvider.autoDispose<DailyDigest>((ref) async {
  final api = ref.watch(apiClientProvider);
  return DailyDigest.fromJson(await api.getJson('/digest/today'));
});

/// The quote and the fact load on their own, so a slow outside service never
/// holds up the tips.
final dailyQuoteProvider = FutureProvider.autoDispose<DailyText>(
    (ref) => _daily(ref, '/digest/daily-quote', offlineQuote));

final dailyFactProvider = FutureProvider.autoDispose<DailyText>(
    (ref) => _daily(ref, '/digest/daily-fact', offlineFact));

Future<DailyText> _daily(Ref ref, String path, DailyText fallback) async {
  try {
    final text = DailyText.fromJson(await ref.watch(apiClientProvider).getJson(path));
    return text.body.isEmpty ? fallback : text;
  } on ApiException {
    return fallback;
  }
}

final savedTipsProvider =
    AsyncNotifierProvider.autoDispose<SavedTips, List<DigestTip>>(SavedTips.new);

/// The tips saved to the student's profile, newest first.
class SavedTips extends AutoDisposeAsyncNotifier<List<DigestTip>> {
  final _busy = <String>{};

  @override
  Future<List<DigestTip>> build() async {
    final res = await ref.watch(apiClientProvider).getJson('/digest/saved');
    return (res['items'] as List? ?? [])
        .cast<Map<String, dynamic>>()
        .map(DigestTip.fromJson)
        .toList();
  }

  /// Saves the tip, or removes it if it is saved. The heart changes at once and
  /// changes back if the server refuses.
  Future<void> toggle(DigestTip tip) async {
    if (!_busy.add(tip.id)) return;
    final link = ref.keepAlive();
    try {
      final wasSaved = (await future).any((t) => t.id == tip.id);
      final api = ref.read(apiClientProvider);
      _set(tip, saved: !wasSaved);
      try {
        if (wasSaved) {
          await api.delete('/digest/saved/${tip.id}');
        } else {
          await api.putJson('/digest/saved/${tip.id}');
        }
      } catch (_) {
        _set(tip, saved: wasSaved);
        rethrow;
      }
    } finally {
      _busy.remove(tip.id);
      link.close();
    }
  }

  void _set(DigestTip tip, {required bool saved}) {
    final others = (state.valueOrNull ?? []).where((t) => t.id != tip.id);
    state = AsyncData([if (saved) tip, ...others]);
  }
}

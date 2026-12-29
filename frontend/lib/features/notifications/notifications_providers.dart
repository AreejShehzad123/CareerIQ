import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import 'notifications_models.dart';

final notificationsProvider =
    FutureProvider.autoDispose<NotificationsData>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.getJson('/notifications');
  return NotificationsData.fromJson(res);
});

class NotificationsController {
  NotificationsController(this.ref);
  final Ref ref;

  Future<void> dismiss(String id) async {
    final api = ref.read(apiClientProvider);
    await api.postJson('/notifications/$id/dismiss');
    ref.invalidate(notificationsProvider);
  }

  Future<void> clearAll() async {
    final api = ref.read(apiClientProvider);
    await api.postJson('/notifications/clear-all');
    ref.invalidate(notificationsProvider);
  }
}

final notificationsControllerProvider =
    Provider<NotificationsController>((ref) => NotificationsController(ref));

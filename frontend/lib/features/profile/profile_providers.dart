import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import 'profile_models.dart';

class ProfileRepository {
  ProfileRepository(this._api);
  final ApiClient _api;

  Future<UserProfile> getMyProfile() async {
    final res = await _api.getJson('/profile/me');
    return UserProfile.fromJson(res);
  }

  Future<UserProfile> updateMyProfile(Map<String, dynamic> patch) async {
    final res = await _api.putJson('/profile/me', body: patch);
    return UserProfile.fromJson(res);
  }

  Future<String> changePassword({required String current, required String next}) async {
    final res = await _api.postJson('/profile/change-password', body: {
      'current_password': current,
      'new_password': next,
    });
    return (res['message'] ?? 'Password updated.').toString();
  }

  Future<DashboardData> getDashboard() async {
    final res = await _api.getJson('/profile/dashboard');
    return DashboardData.fromJson(res);
  }
}

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepository(ref.watch(apiClientProvider)),
);

/// Profile for the signed-in user. Refresh with `ref.invalidate(myProfileProvider)`.
final myProfileProvider = FutureProvider.autoDispose<UserProfile>(
  (ref) => ref.watch(profileRepositoryProvider).getMyProfile(),
);

final myDashboardProvider = FutureProvider.autoDispose<DashboardData>(
  (ref) => ref.watch(profileRepositoryProvider).getDashboard(),
);

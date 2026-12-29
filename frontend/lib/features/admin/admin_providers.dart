import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import 'admin_models.dart';

class AdminRepository {
  AdminRepository(this._api);
  final ApiClient _api;

  Future<PlatformStats> stats() async {
    final res = await _api.getJson('/admin/stats');
    return PlatformStats.fromJson(res);
  }

  Future<List<AdminUser>> recentSignups({int limit = 10}) async {
    final res = await _api.getJson('/admin/recent-signups', query: {'limit': limit});
    return (res['items'] as List? ?? [])
        .whereType<Map>()
        .map((e) => AdminUser.fromJson(e.cast<String, dynamic>()))
        .toList();
  }

  Future<Map<String, dynamic>> listUsers({
    int page = 1,
    int perPage = 20,
    String q = '',
    String role = '',
  }) async {
    final res = await _api.getJson('/admin/users', query: {
      'page': page,
      'per_page': perPage,
      if (q.isNotEmpty) 'q': q,
      if (role.isNotEmpty) 'role': role,
    });
    return {
      'items': (res['items'] as List? ?? [])
          .whereType<Map>()
          .map((e) => AdminUser.fromJson(e.cast<String, dynamic>()))
          .toList(),
      'total': (res['total'] as num?)?.toInt() ?? 0,
      'page': (res['page'] as num?)?.toInt() ?? 1,
      'per_page': (res['per_page'] as num?)?.toInt() ?? perPage,
    };
  }

  Future<AdminUserDetail> userDetail(String id) async {
    final res = await _api.getJson('/admin/users/$id');
    return AdminUserDetail.fromJson(res);
  }

  Future<AdminUser> updateUser(String id, Map<String, dynamic> patch) async {
    final res = await _api.patchJson('/admin/users/$id', body: patch);
    return AdminUser.fromJson(res);
  }

  Future<void> deleteUser(String id) async {
    await _api.delete('/admin/users/$id');
  }

  Future<Map<String, dynamic>> listCareers({
    int page = 1,
    int perPage = 20,
    String q = '',
    String field = '',
  }) async {
    final res = await _api.getJson('/admin/careers', query: {
      'page': page,
      'per_page': perPage,
      if (q.isNotEmpty) 'q': q,
      if (field.isNotEmpty) 'field': field,
    });
    return {
      'items': (res['items'] as List? ?? [])
          .whereType<Map>()
          .map((e) => AdminCareer.fromJson(e.cast<String, dynamic>()))
          .toList(),
      'total': (res['total'] as num?)?.toInt() ?? 0,
      'page': (res['page'] as num?)?.toInt() ?? 1,
    };
  }

  Future<void> deleteCareer(String slug) async {
    await _api.delete('/admin/careers/$slug');
  }

  /// Adds a career when [slug] is null. Its address name is made from the title.
  Future<void> saveCareer({String? slug, required Map<String, dynamic> values}) async {
    if (slug != null) {
      await _api.putJson('/admin/careers/$slug', body: values);
      return;
    }
    final name = values['title']
        .toString()
        .toLowerCase()
        .replaceAll(RegExp('[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    await _api.postJson('/admin/careers', body: {'slug': name, ...values});
  }

  Future<CareerFormData> careerForm(String? slug) async {
    final results = await Future.wait([
      _api.getJson('/catalog/fields'),
      _api.getJson('/catalog/skills'),
      if (slug != null) _api.getJson('/catalog/careers/$slug'),
    ]);
    List<Map<String, dynamic>> items(int i) => (results[i]['items'] as List? ?? []).cast<Map<String, dynamic>>();
    return CareerFormData(
      career: slug == null ? null : AdminCareer.fromJson(results[2]),
      fields: [for (final f in items(0)) f['field'].toString()],
      skillNames: {for (final s in items(1)) s['id'].toString(): s['name'].toString()},
    );
  }
}

final adminRepositoryProvider =
    Provider<AdminRepository>((ref) => AdminRepository(ref.watch(apiClientProvider)));

final platformStatsProvider =
    FutureProvider.autoDispose<PlatformStats>((ref) => ref.watch(adminRepositoryProvider).stats());

final careerFormDataProvider = FutureProvider.autoDispose.family<CareerFormData, String?>(
    (ref, slug) => ref.watch(adminRepositoryProvider).careerForm(slug));

final recentSignupsProvider = FutureProvider.autoDispose<List<AdminUser>>(
    (ref) => ref.watch(adminRepositoryProvider).recentSignups(limit: 8));

class UsersQuery {
  const UsersQuery({this.page = 1, this.q = '', this.role = ''});
  final int page;
  final String q;
  final String role;

  @override
  bool operator ==(Object other) =>
      other is UsersQuery && other.page == page && other.q == q && other.role == role;

  @override
  int get hashCode => Object.hash(page, q, role);
}

final usersListProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, UsersQuery>(
  (ref, query) => ref
      .watch(adminRepositoryProvider)
      .listUsers(page: query.page, q: query.q, role: query.role),
);

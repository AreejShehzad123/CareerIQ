import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/app_card.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../admin_models.dart';
import '../admin_providers.dart';

class AdminUsersScreen extends ConsumerStatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  ConsumerState<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends ConsumerState<AdminUsersScreen> {
  int _page = 1;
  String _q = '';
  String _role = '';
  Timer? _debounce;
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onSearchChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      setState(() {
        _q = v.trim();
        _page = 1;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final query = UsersQuery(page: _page, q: _q, role: _role);
    final async = ref.watch(usersListProvider(query));

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Users',
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const Text('Search, filter and manage user accounts.',
                  style: TextStyle(color: AppColors.textMuted)),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: _onSearchChanged,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search, size: 18),
                        hintText: 'Search by name or email...',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  DropdownButton<String>(
                    value: _role,
                    items: const [
                      DropdownMenuItem(value: '', child: Text('All roles')),
                      DropdownMenuItem(value: 'student', child: Text('Students')),
                      DropdownMenuItem(value: 'admin', child: Text('Admins')),
                    ],
                    onChanged: (v) => setState(() {
                      _role = v ?? '';
                      _page = 1;
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              async.when(
                data: (data) {
                  final items = (data['items'] as List).cast<AdminUser>();
                  final total = data['total'] as int;
                  final perPage = data['per_page'] as int;
                  final pageCount = total == 0 ? 1 : ((total + perPage - 1) ~/ perPage);
                  return Column(
                    children: [
                      AppCard(
                        padding: EdgeInsets.zero,
                        child: items.isEmpty
                            ? const Padding(
                                padding: EdgeInsets.all(20),
                                child: Text('No users matched.',
                                    style: TextStyle(color: AppColors.textMuted)),
                              )
                            : Column(
                                children: [
                                  for (int i = 0; i < items.length; i++) ...[
                                    if (i > 0)
                                      const Divider(height: 1, color: AppColors.divider),
                                    _UserRow(user: items[i]),
                                  ],
                                ],
                              ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Text('$total users',
                              style:
                                  const TextStyle(color: AppColors.textSubtle, fontSize: 12)),
                          const Spacer(),
                          IconButton(
                            icon: const Icon(Icons.chevron_left),
                            onPressed: _page > 1 ? () => setState(() => _page -= 1) : null,
                          ),
                          Text('Page $_page / $pageCount',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                          IconButton(
                            icon: const Icon(Icons.chevron_right),
                            onPressed:
                                _page < pageCount ? () => setState(() => _page += 1) : null,
                          ),
                        ],
                      ),
                    ],
                  );
                },
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (e, _) => ErrorState(
                  message: e is ApiException ? e.message : e.toString(),
                  onRetry: () => ref.invalidate(usersListProvider(query)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UserRow extends StatelessWidget {
  const _UserRow({required this.user});
  final AdminUser user;
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => context.go('/admin/users/${user.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor:
                  user.isActive ? AppColors.primary : AppColors.textSubtle,
              child: Text(
                user.fullName.isEmpty ? '?' : user.fullName.trim()[0].toUpperCase(),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(user.fullName,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                  Text(user.email,
                      style: const TextStyle(color: AppColors.textSubtle, fontSize: 12.5)),
                ],
              ),
            ),
            if (!user.isActive)
              const Pill('inactive',
                  background: AppColors.dangerTint, foreground: AppColors.danger),
            if (!user.isActive) const SizedBox(width: 6),
            Pill(
              user.role,
              background: user.role == 'admin'
                  ? AppColors.warningTint
                  : AppColors.primaryTint,
              foreground: user.role == 'admin'
                  ? AppColors.warning
                  : AppColors.primaryBright,
            ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right, color: AppColors.textSubtle),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/app_card.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/auth_controller.dart';
import '../admin_models.dart';
import '../admin_providers.dart';

class AdminUserDetailScreen extends ConsumerStatefulWidget {
  const AdminUserDetailScreen({super.key, required this.userId});
  final String userId;

  @override
  ConsumerState<AdminUserDetailScreen> createState() =>
      _AdminUserDetailScreenState();
}

class _AdminUserDetailScreenState extends ConsumerState<AdminUserDetailScreen> {
  late Future<AdminUserDetail> _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<AdminUserDetail> _load() =>
      ref.read(adminRepositoryProvider).userDetail(widget.userId);

  Future<void> _patch(Map<String, dynamic> body) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(adminRepositoryProvider).updateUser(widget.userId, body);
      ref.invalidate(platformStatsProvider);
      ref.invalidate(recentSignupsProvider);
      setState(() => _future = _load());
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this user?'),
        content: const Text(
            'Their account, assessments, interviews, roadmaps, reports and chart will be removed permanently.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
              child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _busy = true);
    try {
      await ref.read(adminRepositoryProvider).deleteUser(widget.userId);
      ref.invalidate(platformStatsProvider);
      ref.invalidate(recentSignupsProvider);
      if (mounted) context.go('/admin/users');
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = ref.watch(authControllerProvider).session?.user.id;
    return FutureBuilder<AdminUserDetail>(
      future: _future,
      builder: (ctx, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return ErrorState(
            message: snap.error is ApiException
                ? (snap.error as ApiException).message
                : snap.error.toString(),
            onRetry: () => setState(() => _future = _load()),
          );
        }
        final d = snap.data!;
        final isSelf = currentUserId == d.user.id;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => context.go('/admin/users'),
                    icon: const Icon(Icons.arrow_back, size: 16),
                    label: const Text('All users'),
                  ),
                  const SizedBox(height: 12),
                  _Hero(user: d.user, isSelf: isSelf),
                  const SizedBox(height: 16),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Account controls',
                            style:
                                TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                        const SizedBox(height: 10),
                        if (isSelf)
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.warningTint,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              "You cannot change your own role or active status here.",
                              style: TextStyle(color: AppColors.warning, fontSize: 13),
                            ),
                          )
                        else
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              FilledButton.icon(
                                onPressed: _busy
                                    ? null
                                    : () => _patch({'is_active': !d.user.isActive}),
                                icon: Icon(d.user.isActive
                                    ? Icons.block_rounded
                                    : Icons.check_circle_outline),
                                label: Text(d.user.isActive
                                    ? 'Deactivate account'
                                    : 'Reactivate account'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: d.user.isActive
                                      ? AppColors.danger
                                      : AppColors.success,
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: _busy
                                    ? null
                                    : () => _patch({
                                          'role': d.user.role == 'admin'
                                              ? 'student'
                                              : 'admin'
                                        }),
                                icon: const Icon(Icons.shield_outlined, size: 16),
                                label: Text(d.user.role == 'admin'
                                    ? 'Demote to student'
                                    : 'Promote to admin'),
                              ),
                              OutlinedButton.icon(
                                onPressed: _busy ? null : _delete,
                                icon: const Icon(Icons.delete_outline,
                                    color: AppColors.danger),
                                label: const Text('Delete user',
                                    style: TextStyle(color: AppColors.danger)),
                                style: OutlinedButton.styleFrom(
                                  side: BorderSide(
                                      color: AppColors.danger.withValues(alpha: 0.4)),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _StatsCard(stats: d.stats),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.user, required this.isSelf});
  final AdminUser user;
  final bool isSelf;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor:
                user.isActive ? AppColors.primary : AppColors.textSubtle,
            child: Text(
              user.fullName.isEmpty ? '?' : user.fullName.trim()[0].toUpperCase(),
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w800, fontSize: 22),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(user.fullName,
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 18)),
                    ),
                    if (isSelf)
                      const Pill('you',
                          background: AppColors.warningTint,
                          foreground: AppColors.warning),
                  ],
                ),
                Text(user.email,
                    style: const TextStyle(
                        color: AppColors.textSubtle, fontSize: 13)),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Pill(user.role,
                        background: user.role == 'admin'
                            ? AppColors.warningTint
                            : AppColors.primaryTint,
                        foreground: user.role == 'admin'
                            ? AppColors.warning
                            : AppColors.primaryBright),
                    const SizedBox(width: 6),
                    Pill(user.isActive ? 'active' : 'inactive',
                        background: user.isActive
                            ? AppColors.successTint
                            : AppColors.dangerTint,
                        foreground: user.isActive
                            ? AppColors.success
                            : AppColors.danger),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({required this.stats});
  final Map<String, dynamic> stats;

  @override
  Widget build(BuildContext context) {
    final int assessmentsDone = (stats['assessments_completed'] as num?)?.toInt() ?? 0;
    final int interviews = (stats['interviews'] as num?)?.toInt() ?? 0;
    final int roadmaps = (stats['roadmaps'] as num?)?.toInt() ?? 0;
    final int reports = (stats['reports'] as num?)?.toInt() ?? 0;
    final bool hasRecs = stats['has_recommendations'] == true;
    final bool hasNumero = stats['has_numerology_profile'] == true;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Usage summary',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _Stat('Assessments done', '$assessmentsDone / 3'),
              _Stat('Interviews', '$interviews'),
              _Stat('Roadmaps', '$roadmaps'),
              _Stat('Reports', '$reports'),
              _Stat('Recommendations', hasRecs ? 'generated' : 'pending'),
              _Stat('Numerology profile', hasNumero ? 'saved' : 'not set'),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.primaryTint,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$label: ',
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
          Text(value,
              style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryBright,
                  fontSize: 12.5)),
        ],
      ),
    );
  }
}

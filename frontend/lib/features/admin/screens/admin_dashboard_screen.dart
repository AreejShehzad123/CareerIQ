import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/app_card.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../admin_models.dart';
import '../admin_providers.dart';

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(platformStatsProvider);
    final recent = ref.watch(recentSignupsProvider);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(platformStatsProvider);
        ref.invalidate(recentSignupsProvider);
      },
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.primaryTint,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: const Text('ADMIN',
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.primaryBright,
                              fontSize: 11,
                              letterSpacing: 1.2)),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text('Platform dashboard',
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                const Text(
                  "Live counts across the system. For user and content management use the sidebar's admin links.",
                  style: TextStyle(color: AppColors.textMuted),
                ),
                const SizedBox(height: 20),
                stats.when(
                  data: (s) => _StatsGrid(stats: s),
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (e, _) => ErrorState(
                    message: e is ApiException ? e.message : e.toString(),
                    onRetry: () => ref.invalidate(platformStatsProvider),
                  ),
                ),
                const SizedBox(height: 22),
                const Text('Recent signups',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                recent.when(
                  data: (items) => items.isEmpty
                      ? const AppCard(
                          child: Text('No signups yet.',
                              style: TextStyle(color: AppColors.textMuted)),
                        )
                      : AppCard(
                          padding: EdgeInsets.zero,
                          child: Column(
                            children: [
                              for (int i = 0; i < items.length; i++) ...[
                                if (i > 0) const Divider(height: 1, color: AppColors.divider),
                                _UserRow(user: items[i]),
                              ],
                            ],
                          ),
                        ),
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (e, _) => ErrorState(
                    message: e is ApiException ? e.message : e.toString(),
                    onRetry: () => ref.invalidate(recentSignupsProvider),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.stats});
  final PlatformStats stats;

  @override
  Widget build(BuildContext context) {
    final tiles = <_TileData>[
      _TileData('Users total', '${stats.usersTotal}', Icons.people_outline, note: 'Signed up on CareerIQ'),
      _TileData('Active users', '${stats.usersActive}', Icons.verified_user_outlined, note: 'Not deactivated'),
      _TileData('New this week', '${stats.newUsers7d}', Icons.person_add_outlined, note: 'Signups in last 7 days'),
      _TileData('Admins', '${stats.admins}', Icons.shield_outlined, note: 'With admin role'),
      _TileData('Careers in catalog', '${stats.careers}', Icons.work_outline, note: 'Searchable and filterable'),
      _TileData('Skills in catalog', '${stats.skills}', Icons.star_outline_rounded, note: 'Technical + soft'),
      _TileData('Assessments done', '${stats.assessmentsCompleted}', Icons.quiz_outlined, note: 'Across all users'),
      _TileData('Recommendations', '${stats.recommendationsGenerated}', Icons.auto_awesome_outlined, note: 'Computed per user'),
      _TileData('Interviews completed', '${stats.interviewsCompleted}', Icons.mic_none_rounded, note: 'Mock interview sessions'),
      _TileData('Roadmaps saved', '${stats.roadmapsSaved}', Icons.alt_route_rounded, note: 'Learning plans'),
      _TileData('Reports generated', '${stats.reportsGenerated}', Icons.description_outlined, note: 'PDF snapshots'),
      _TileData('Numerology profiles', '${stats.numerologyProfiles}', Icons.pin_outlined, note: 'Profiles calculated'),
    ];

    return LayoutBuilder(builder: (ctx, c) {
      final columns = c.maxWidth >= 920 ? 4 : c.maxWidth >= 620 ? 3 : 2;
      const gap = 14.0;
      final w = (c.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [for (final t in tiles) SizedBox(width: w, child: _Tile(data: t))],
      );
    });
  }
}

class _TileData {
  const _TileData(this.label, this.value, this.icon, {required this.note});
  final String label;
  final String value;
  final IconData icon;
  final String note;
}

class _Tile extends StatelessWidget {
  const _Tile({required this.data});
  final _TileData data;
  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: AppColors.primaryTint,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(data.icon, size: 18, color: AppColors.primaryBright),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(data.label,
                    style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(data.value,
              style: const TextStyle(
                  fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.3)),
          const SizedBox(height: 2),
          Text(data.note,
              style: const TextStyle(color: AppColors.textSubtle, fontSize: 11.5)),
        ],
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
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: AppColors.primary,
              child: Text(
                user.fullName.isEmpty ? '?' : user.fullName.trim()[0].toUpperCase(),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(user.fullName,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  Text(user.email,
                      style: const TextStyle(color: AppColors.textSubtle, fontSize: 12)),
                ],
              ),
            ),
            if (user.role == 'admin')
              const Pill('admin',
                  background: AppColors.warningTint, foreground: AppColors.warning),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right, color: AppColors.textSubtle),
          ],
        ),
      ),
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/app_card.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../admin_models.dart';
import '../admin_providers.dart';

/// Career catalog for admins: paginated list with add, edit and delete.
class AdminCareersScreen extends ConsumerStatefulWidget {
  const AdminCareersScreen({super.key});

  @override
  ConsumerState<AdminCareersScreen> createState() => _AdminCareersScreenState();
}

class _AdminCareersScreenState extends ConsumerState<AdminCareersScreen> {
  int _page = 1;
  String _q = '';
  Timer? _debounce;
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, dynamic>> _load() =>
      ref.read(adminRepositoryProvider).listCareers(page: _page, q: _q);

  void _reload() => setState(() => _future = _load());

  Future<void> _delete(AdminCareer c) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete "${c.title}"?'),
        content: const Text(
            'This removes the career from the catalog and from any cached recommendations.'),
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
    try {
      await ref.read(adminRepositoryProvider).deleteCareer(c.slug);
      ref.invalidate(platformStatsProvider);
      _reload();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Career catalog',
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const Text(
                'Search, add, edit and remove the careers students are matched with.',
                style: TextStyle(color: AppColors.textMuted),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () => context.go('/admin/careers/new'),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add career'),
              ),
              const SizedBox(height: 18),
              TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search, size: 18),
                  hintText: 'Search by title...',
                ),
                onChanged: (v) {
                  _debounce?.cancel();
                  _debounce = Timer(const Duration(milliseconds: 350), () {
                    setState(() {
                      _q = v.trim();
                      _page = 1;
                      _future = _load();
                    });
                  });
                },
              ),
              const SizedBox(height: 14),
              FutureBuilder<Map<String, dynamic>>(
                future: _future,
                builder: (ctx, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snap.hasError) {
                    return ErrorState(
                      message: snap.error is ApiException
                          ? (snap.error as ApiException).message
                          : snap.error.toString(),
                      onRetry: _reload,
                    );
                  }
                  final items = (snap.data!['items'] as List).cast<AdminCareer>();
                  final total = snap.data!['total'] as int;
                  final pageCount = total == 0 ? 1 : ((total + 19) ~/ 20);
                  return Column(
                    children: [
                      AppCard(
                        padding: EdgeInsets.zero,
                        child: items.isEmpty
                            ? const Padding(
                                padding: EdgeInsets.all(20),
                                child: Text('No careers found.',
                                    style: TextStyle(color: AppColors.textMuted)),
                              )
                            : Column(
                                children: [
                                  for (int i = 0; i < items.length; i++) ...[
                                    if (i > 0)
                                      const Divider(height: 1, color: AppColors.divider),
                                    _CareerRow(career: items[i], onDelete: () => _delete(items[i])),
                                  ],
                                ],
                              ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Text('$total careers',
                              style:
                                  const TextStyle(color: AppColors.textSubtle, fontSize: 12)),
                          const Spacer(),
                          IconButton(
                            icon: const Icon(Icons.chevron_left),
                            onPressed: _page > 1
                                ? () => setState(() {
                                      _page -= 1;
                                      _future = _load();
                                    })
                                : null,
                          ),
                          Text('Page $_page / $pageCount',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                          IconButton(
                            icon: const Icon(Icons.chevron_right),
                            onPressed: _page < pageCount
                                ? () => setState(() {
                                      _page += 1;
                                      _future = _load();
                                    })
                                : null,
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CareerRow extends StatelessWidget {
  const _CareerRow({required this.career, required this.onDelete});
  final AdminCareer career;
  final VoidCallback onDelete;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primaryTint,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.work_outline,
                size: 18, color: AppColors.primaryBright),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(career.title,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                Text('${career.field} · ${career.slug}',
                    style: const TextStyle(color: AppColors.textSubtle, fontSize: 12)),
              ],
            ),
          ),
          if (career.growthOutlook != null && career.growthOutlook!.isNotEmpty)
            Pill(career.growthOutlook!),
          const SizedBox(width: 6),
          IconButton(
            tooltip: 'Edit',
            onPressed: () => context.go('/admin/careers/edit/${career.slug}'),
            icon: const Icon(Icons.edit_outlined, color: AppColors.textSubtle),
          ),
          IconButton(
            tooltip: 'Delete',
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline, color: AppColors.textSubtle),
          ),
        ],
      ),
    );
  }
}

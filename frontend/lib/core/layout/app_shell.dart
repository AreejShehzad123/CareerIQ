import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/auth_controller.dart';
import '../../features/notifications/widgets/notifications_bell.dart';
import '../../shared/widgets/coach_fab.dart';
import '../theme/app_theme.dart';
import 'nav_items.dart';

const double _wideBreakpoint = 900;

/// Responsive frame: sidebar on wide screens (web/desktop), top and bottom bars on phones.
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  bool _showCoach = true;

  @override
  void didUpdateWidget(AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.location != widget.location) _showCoach = true;
  }

  /// Hide the floating button while reading downwards, so it never covers the
  /// buttons at the end of a page.
  bool _onScroll(UserScrollNotification n) {
    if (n.metrics.axis != Axis.vertical || n.direction == ScrollDirection.idle) return false;
    final show = n.direction == ScrollDirection.forward;
    if (show != _showCoach) setState(() => _showCoach = show);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= _wideBreakpoint;
    final page = NotificationListener<UserScrollNotification>(
      onNotification: _onScroll,
      child: widget.child,
    );
    final coach = CoachFab(currentPath: widget.location, visible: _showCoach);

    if (wide) {
      return Scaffold(
        body: SafeArea(
          child: Stack(
            children: [
              Row(
                children: [
                  _Sidebar(location: widget.location),
                  const VerticalDivider(width: 1, color: AppColors.border),
                  Expanded(child: page),
                ],
              ),
              coach,
            ],
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 56,
        titleSpacing: 16,
        title: const _Brand(compact: true),
        actions: const [NotificationsBell(), SizedBox(width: 8)],
        shape: const Border(bottom: BorderSide(color: AppColors.border)),
      ),
      body: SafeArea(top: false, bottom: false, child: Stack(children: [page, coach])),
      bottomNavigationBar: _BottomBar(location: widget.location),
    );
  }
}

bool _isActive(String location, String path) =>
    path == '/' ? location == '/' : location == path || location.startsWith('$path/');

class _Sidebar extends ConsumerWidget {
  const _Sidebar({required this.location});

  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).session?.user;

    final isAdmin = user?.isAdmin ?? false;
    final visibleGroups = [
      for (final g in navGroups)
        NavGroup(g.title, g.items.where((i) => !i.adminOnly || isAdmin).toList())
    ].where((g) => g.items.isNotEmpty).toList();

    return Container(
      width: 264,
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Expanded(child: _Brand()),
              NotificationsBell(),
            ],
          ),
          const SizedBox(height: 22),
          Expanded(
            child: ListView(
              children: [
                for (final group in visibleGroups) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                    child: Text(
                      group.title.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.9,
                        color: AppColors.textSubtle,
                      ),
                    ),
                  ),
                  for (final item in group.items)
                    _SidebarTile(item: item, active: _isActive(location, item.path)),
                  const SizedBox(height: 14),
                ],
              ],
            ),
          ),
          if (MediaQuery.sizeOf(context).height >= 640)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: const Text(
                'Numerology is a traditional reflection tool, kept separate from evidence-based career recommendations.',
                style: TextStyle(fontSize: 12, height: 1.5, color: AppColors.textMuted),
              ),
            ),
          const SizedBox(height: 12),
          if (user != null) _UserTile(name: user.fullName, email: user.email),
        ],
      ),
    );
  }
}

class _UserTile extends ConsumerWidget {
  const _UserTile({required this.name, required this.email});
  final String name;
  final String email;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final initial = (name.isEmpty ? '?' : name.trim()[0]).toUpperCase();
    return Material(
      color: AppColors.primaryTint,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: () => context.go('/profile'),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: AppColors.primary,
                child: Text(initial,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.text)),
                    Text(email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, color: AppColors.textSubtle)),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Sign out',
                icon: const Icon(Icons.logout_rounded, size: 18, color: AppColors.textBody),
                onPressed: () => _confirmLogout(context, ref),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Sign out?'),
      content: const Text('You will need to sign in again to continue.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancel')),
        FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Sign out')),
      ],
    ),
  );
  if (confirmed == true) {
    await ref.read(authControllerProvider.notifier).logout();
    if (context.mounted) context.go('/login');
  }
}

class _Brand extends StatelessWidget {
  const _Brand({this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration:
              BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(9)),
          child: const Icon(Icons.trending_up_rounded, color: Colors.white, size: 20),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('CareerIQ',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, height: 1.1)),
              if (!compact)
                const Text('Career guidance platform',
                    style: TextStyle(
                        fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textSubtle)),
            ],
          ),
        ),
      ],
    );
  }
}

class _SidebarTile extends StatelessWidget {
  const _SidebarTile({required this.item, required this.active});

  final NavItem item;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.primaryBright : AppColors.textBody;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: active ? AppColors.primaryTint : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => context.go(item.path),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(item.icon, size: 18, color: color),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(item.label,
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: color)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomBar extends ConsumerWidget {
  const _BottomBar({required this.location});

  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = [for (final p in bottomNavPaths) allNavItems.firstWhere((i) => i.path == p)];
    final inBar = bottomNavPaths.any((p) => _isActive(location, p));
    var selected = items.indexWhere((i) => _isActive(location, i.path));
    if (!inBar) selected = items.length;

    return NavigationBar(
      backgroundColor: AppColors.surface,
      indicatorColor: AppColors.primaryTint,
      selectedIndex: selected,
      height: 68,
      onDestinationSelected: (index) {
        if (index == items.length) {
          _showMore(context, ref);
        } else {
          context.go(items[index].path);
        }
      },
      destinations: [
        for (final item in items)
          NavigationDestination(
            icon: Icon(item.icon),
            label: switch (item.path) {
              '/interview' => 'Interview',
              '/careers' => 'Careers',
              _ => item.label,
            },
          ),
        const NavigationDestination(icon: Icon(Icons.menu_rounded), label: 'More'),
      ],
    );
  }

  void _showMore(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.read(authControllerProvider).session?.user.isAdmin ?? false;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      constraints:
          BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8, maxWidth: 640),
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final item in allNavItems
                .where((i) => !bottomNavPaths.contains(i.path) && (!i.adminOnly || isAdmin)))
              ListTile(
                leading: Icon(item.icon, color: AppColors.textBody),
                title: Text(item.label, style: const TextStyle(fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  context.go(item.path);
                },
              ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.logout_rounded, color: AppColors.danger),
              title: const Text('Sign out',
                  style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.danger)),
              onTap: () async {
                Navigator.of(sheetContext).pop();
                await _confirmLogout(context, ref);
              },
            ),
          ],
        ),
      ),
    );
  }
}

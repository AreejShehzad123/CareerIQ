import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../notifications_models.dart';
import '../notifications_providers.dart';

/// Bell icon with unread count badge + popover panel.
class NotificationsBell extends ConsumerStatefulWidget {
  const NotificationsBell({super.key});
  @override
  ConsumerState<NotificationsBell> createState() => _NotificationsBellState();
}

class _NotificationsBellState extends ConsumerState<NotificationsBell> {
  OverlayEntry? _entry;

  @override
  void dispose() {
    _entry?.remove();
    super.dispose();
  }

  void _close() {
    _entry?.remove();
    _entry = null;
    if (mounted) setState(() {});
  }

  void _toggle() {
    if (_entry != null) return _close();
    _entry = OverlayEntry(
      builder: (overlayContext) {
        // Open under the bell, but always fully on screen.
        final screen = MediaQuery.sizeOf(overlayContext);
        final bell = context.findRenderObject()! as RenderBox;
        final anchor = bell.localToGlobal(Offset(0, bell.size.height + 8));
        const margin = 12.0;
        final width = math.min(380.0, screen.width - 2 * margin);
        return Stack(
          children: [
            // Dismiss backdrop
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _close,
              ),
            ),
            Positioned(
              top: anchor.dy,
              left: anchor.dx.clamp(margin, screen.width - width - margin),
              width: width,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: math.max(160, math.min(520, screen.height - anchor.dy - margin)),
                ),
                child: _NotificationsPanel(onClose: _close),
              ),
            ),
          ],
        );
      },
    );
    Overlay.of(context).insert(_entry!);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(notificationsProvider);
    final count = async.maybeWhen(
      data: (d) => d.unreadCount,
      orElse: () => 0,
    );

    return IconButton(
      tooltip: count == 0 ? 'Notifications' : 'Notifications ($count)',
      isSelected: _entry != null,
      onPressed: _toggle,
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          const Icon(Icons.notifications_outlined, color: AppColors.textBody, size: 22),
          if (count > 0)
            Positioned(
              top: -2,
              right: -2,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  gradient: AppGradients.danger,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: AppColors.surface,
                    width: 1.5,
                  ),
                ),
                constraints: const BoxConstraints(minWidth: 18),
                child: Text(
                  count > 9 ? '9+' : '$count',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ).animate(onPlay: (c) => c.repeat(reverse: true)).scale(
                    begin: const Offset(1, 1),
                    end: const Offset(1.1, 1.1),
                    duration: 1500.ms,
                    curve: Curves.easeInOut,
                  ),
            ),
        ],
      ),
    );
  }
}

class _NotificationsPanel extends ConsumerWidget {
  const _NotificationsPanel({required this.onClose});
  final VoidCallback onClose;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(notificationsProvider);
    return Material(
      color: Colors.transparent,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.5),
              blurRadius: 40,
              spreadRadius: -8,
              offset: const Offset(0, 16),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.divider)),
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Notifications',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.text,
                      ),
                    ),
                  ),
                  async.maybeWhen(
                    data: (d) => d.items.isEmpty
                        ? const SizedBox.shrink()
                        : TextButton(
                            onPressed: () async {
                              await ref.read(notificationsControllerProvider).clearAll();
                            },
                            child: const Text('Clear all', style: TextStyle(fontSize: 12)),
                          ),
                    orElse: () => const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
            Flexible(
              child: async.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(
                      child: SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: AppColors.primaryBright))),
                ),
                error: (e, _) => Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(e.toString(), style: const TextStyle(color: AppColors.danger)),
                ),
                data: (d) {
                  if (d.items.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check_circle_outline, size: 36, color: AppColors.success),
                          SizedBox(height: 10),
                          Text(
                            'You\'re all caught up!',
                            style: TextStyle(
                              color: AppColors.text,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    );
                  }
                  return ListView.separated(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    itemCount: d.items.length,
                    separatorBuilder: (_, __) => const Divider(height: 1, color: AppColors.divider),
                    itemBuilder: (context, i) => _NotifTile(
                      n: d.items[i],
                      onAction: () {
                        onClose();
                        context.go(d.items[i].actionPath);
                      },
                      onDismiss: () =>
                          ref.read(notificationsControllerProvider).dismiss(d.items[i].id),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 160.ms).slideY(begin: -0.08);
  }
}

class _NotifTile extends StatelessWidget {
  const _NotifTile({
    required this.n,
    required this.onAction,
    required this.onDismiss,
  });
  final AppNotification n;
  final VoidCallback onAction;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final color = _priorityColor(n.priority);
    return InkWell(
      onTap: onAction,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(_iconFor(n.icon), color: color, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    n.title,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.text,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    n.body,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    n.actionLabel,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.primaryBright,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close, size: 14, color: AppColors.textMuted),
              tooltip: 'Dismiss',
              visualDensity: VisualDensity.compact,
              onPressed: onDismiss,
            ),
          ],
        ),
      ),
    );
  }

  Color _priorityColor(String p) => switch (p) {
        'high' => AppColors.danger,
        'medium' => AppColors.warning,
        _ => AppColors.primaryBright,
      };

  IconData _iconFor(String name) => switch (name) {
        'quiz' => Icons.quiz_outlined,
        'school' => Icons.school_outlined,
        'event' => Icons.event_outlined,
        'auto_awesome' => Icons.auto_awesome,
        'record_voice_over' => Icons.record_voice_over,
        'trending_up' => Icons.trending_up,
        'campaign' => Icons.campaign_outlined,
        'compare_arrows' => Icons.compare_arrows_rounded,
        _ => Icons.notifications_none,
      };
}

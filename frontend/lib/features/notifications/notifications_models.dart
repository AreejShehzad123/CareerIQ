class AppNotification {
  AppNotification({
    required this.id,
    required this.category,
    required this.icon,
    required this.title,
    required this.body,
    required this.actionPath,
    required this.actionLabel,
    required this.timestamp,
    required this.priority,
  });

  final String id;
  final String category;
  final String icon;
  final String title;
  final String body;
  final String actionPath;
  final String actionLabel;
  final String timestamp;
  final String priority;

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id: j['id'] as String,
        category: j['category'] as String? ?? '',
        icon: j['icon'] as String? ?? 'notifications',
        title: j['title'] as String? ?? '',
        body: j['body'] as String? ?? '',
        actionPath: j['action_path'] as String? ?? '',
        actionLabel: j['action_label'] as String? ?? 'Open',
        timestamp: j['timestamp'] as String? ?? '',
        priority: j['priority'] as String? ?? 'low',
      );
}

class NotificationsData {
  NotificationsData({required this.items, required this.unreadCount});
  final List<AppNotification> items;
  final int unreadCount;

  factory NotificationsData.fromJson(Map<String, dynamic> j) =>
      NotificationsData(
        items: (j['items'] as List? ?? [])
            .cast<Map<String, dynamic>>()
            .map(AppNotification.fromJson)
            .toList(),
        unreadCount: (j['unread_count'] as num?)?.toInt() ?? 0,
      );
}

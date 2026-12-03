import '../models/notification_counts.dart';
import '../models/notification_item.dart';

class NotificationPage {
  const NotificationPage({required this.items, required this.hasMore});
  final List<NotificationItem> items;
  final bool hasMore;
}

/// Abstract contract for in-app notification operations.
abstract class NotificationRepository {
  /// Fetches the list of notifications (`GET /app-notifications`)
  Future<NotificationPage> getNotifications({
    int page = 1,
    int limit = 20,
    String? status,
    String? search,
    String? category,
  });

  /// Fetches unread notification counts (`GET /app-notifications/counts`)
  Future<NotificationCounts> getNotificationCounts();

  /// Marks all notifications as read (`PATCH /app-notifications/read-all`)
  Future<void> markAllAsRead();
  Future<void> markAsRead(String id);
}

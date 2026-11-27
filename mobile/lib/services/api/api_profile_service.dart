import '../../core/api/api_client.dart';
import '../../core/database/offline_cache.dart';
import '../../features/profile/data/notification_local_dao.dart';
import '../../models/notification.dart';
import '../interfaces/profile_service.dart';

class ApiProfileService implements ProfileService {
  ApiProfileService({NotificationLocalDao? local}) : _local = local ?? NotificationLocalDao();

  /// Cache SQLite des notifications (table `notifications_cache`).
  final NotificationLocalDao _local;

  @override
  Future<List<AppNotification>> getNotifications(String userId) {
    return networkFirst(
      remote: () async => ApiClient.handleResponse(await ApiClient.get('/notifications')),
      save: (json) => _local.saveList(json),
      load: () => _local.loadList(orderBy: 'created_at DESC'),
      parse: (data) => data == null
          ? <AppNotification>[]
          : (data as List).map((json) => AppNotification.fromJson(json)).toList(),
    );
  }

  @override
  Future<void> markNotificationAsRead(String notificationId) async {
    final response = await ApiClient.put('/notifications/$notificationId/read', {});
    ApiClient.handleResponse(response);
    await updateCacheSafely(() => _local.markAsRead(notificationId)); // UPDATE local
  }

  @override
  Future<void> addNotification(AppNotification notification) async {
    // Notifications are only ever created server-side as a side effect of a real
    // action (reservation update, hangout request, review, ...); clients don't post them directly.
  }
}

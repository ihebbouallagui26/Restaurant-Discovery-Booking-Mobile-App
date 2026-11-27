import '../../../core/database/json_cache_dao.dart';
import '../../../core/database/local_table.dart';

/// Gestion PROFIL (notifications) — table `notifications_cache`.
class NotificationLocalDao extends EntityCacheDao {
  NotificationLocalDao({super.helper});

  static final LocalTable table = EntityCacheDao.buildTable(
    'notifications_cache',
    extraColumns: 'type TEXT, is_read INTEGER NOT NULL DEFAULT 0, created_at TEXT',
    indexes: ['created_at'],
  );

  @override
  LocalTable get localTable => table;

  @override
  Map<String, Object?> extractColumns(Map<String, dynamic> json) => {
        'type': sqlText(json['type']),
        'is_read': sqlBool(json['read']),
        'created_at': sqlText(json['createdAt']),
      };

  /// UPDATE local : marque une notification comme lue (colonne + JSON).
  Future<void> markAsRead(String id) async {
    final json = await loadOne(id);
    if (json == null) return;
    json['read'] = true;
    await update(json);
  }
}

import '../../../core/database/json_cache_dao.dart';
import '../../../core/database/local_table.dart';

/// Gestion HANG OUT (sorties sociales) — table `hangouts_cache`.
class HangOutLocalDao extends EntityCacheDao {
  HangOutLocalDao({super.helper});

  static final LocalTable table = EntityCacheDao.buildTable(
    'hangouts_cache',
    extraColumns: 'restaurant_id TEXT, creator_id TEXT, planned_date TEXT, max_participants INTEGER',
    indexes: ['planned_date'],
  );

  @override
  LocalTable get localTable => table;

  @override
  Map<String, Object?> extractColumns(Map<String, dynamic> json) => {
        'restaurant_id': sqlText(json['restaurantId']),
        'creator_id': sqlText(json['creatorId']),
        'planned_date': sqlText(json['plannedDateTime']),
        'max_participants': sqlInt(json['maxParticipants']),
      };
}

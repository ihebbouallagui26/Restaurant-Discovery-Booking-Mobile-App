import '../../../core/database/json_cache_dao.dart';
import '../../../core/database/local_table.dart';

/// Gestion ÉVÉNEMENTS — table `events_cache`.
class EventLocalDao extends EntityCacheDao {
  EventLocalDao({super.helper});

  static final LocalTable table = EntityCacheDao.buildTable(
    'events_cache',
    extraColumns: 'restaurant_id TEXT, title TEXT, category TEXT, event_date TEXT, '
        'available_spots INTEGER, booked_spots INTEGER',
    indexes: ['restaurant_id', 'event_date'],
  );

  @override
  LocalTable get localTable => table;

  @override
  Map<String, Object?> extractColumns(Map<String, dynamic> json) => {
        'restaurant_id': sqlText(json['restaurantId']),
        'title': sqlText(json['title']),
        'category': sqlText(json['category']),
        'event_date': sqlText(json['eventDate']),
        'available_spots': sqlInt(json['availableSpots']),
        'booked_spots': sqlInt(json['bookedSpots']),
      };
}

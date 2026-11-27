import '../../../core/database/json_cache_dao.dart';
import '../../../core/database/local_table.dart';

/// Gestion RÉSERVATIONS — table `reservations_cache` (mes réservations).
class ReservationLocalDao extends EntityCacheDao {
  ReservationLocalDao({super.helper});

  static final LocalTable table = EntityCacheDao.buildTable(
    'reservations_cache',
    extraColumns: 'restaurant_id TEXT, event_id TEXT, status TEXT, '
        'reservation_date TEXT, party_size INTEGER',
    indexes: ['reservation_date', 'status'],
  );

  @override
  LocalTable get localTable => table;

  @override
  Map<String, Object?> extractColumns(Map<String, dynamic> json) => {
        'restaurant_id': sqlText(json['restaurantId']),
        'event_id': sqlText(json['eventId']),
        'status': sqlText(json['status']),
        'reservation_date': sqlText(json['reservationDateTime']),
        'party_size': sqlInt(json['partySize']),
      };
}

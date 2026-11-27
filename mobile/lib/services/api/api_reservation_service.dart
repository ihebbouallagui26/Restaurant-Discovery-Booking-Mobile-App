import '../../core/api/api_client.dart';
import '../../core/database/offline_cache.dart';
import '../../features/reservations/data/reservation_local_dao.dart';
import '../../models/reservation.dart';
import '../interfaces/reservation_service.dart';

class ApiReservationService implements ReservationService {
  ApiReservationService({ReservationLocalDao? local}) : _local = local ?? ReservationLocalDao();

  /// Cache SQLite de la gestion réservations (table `reservations_cache`).
  final ReservationLocalDao _local;

  @override
  Future<List<Reservation>> getUserReservations(String userId) {
    // The backend derives "my reservations" from the auth token, not a path param.
    return networkFirst(
      remote: () async => ApiClient.handleResponse(await ApiClient.get('/reservations')),
      save: (json) => _local.saveList(json),
      load: () => _local.loadList(orderBy: 'reservation_date DESC'),
      parse: (data) => data == null
          ? <Reservation>[]
          : (data as List).map((json) => Reservation.fromJson(json)).toList(),
    );
  }

  @override
  Future<Reservation> createReservation(Reservation reservation) async {
    final body = {
      'restaurantId': reservation.restaurantId,
      'reservationDateTime': reservation.datetime.toIso8601String(),
      'partySize': reservation.guests,
      'specialRequests': reservation.notes,
      'contactName': reservation.contactName,
      'contactPhone': reservation.contactPhone,
      if (reservation.orderItems.isNotEmpty)
        'items': reservation.orderItems
            .map((item) => {
                  'menuItemId': item.menuItemId,
                  'quantity': item.quantity,
                })
            .toList(),
    };

    final response = await ApiClient.post('/reservations', body);
    final data = ApiClient.handleResponse(response);
    final created = Reservation.fromJson(data);
    await updateCacheSafely(() => _local.saveOne(data)); // INSERT local
    return created;
  }

  @override
  Future<void> cancelReservation(String reservationId) async {
    final response = await ApiClient.delete('/reservations/$reservationId');
    ApiClient.handleResponse(response);
    await updateCacheSafely(() => _local.delete(reservationId)); // DELETE local
  }
}

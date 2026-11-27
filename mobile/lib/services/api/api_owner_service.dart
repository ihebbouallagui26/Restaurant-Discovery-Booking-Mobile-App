import '../../core/api/api_client.dart';
import '../../core/database/offline_cache.dart';
import '../../features/owner/data/owner_local_dao.dart';
import '../../models/loyalty.dart';
import '../../models/restaurant.dart';
import '../../models/reservation.dart';
import '../../models/review.dart';
import '../../models/owner_restaurant.dart';
import '../../models/owner_event.dart';
import '../../models/owner_stats.dart';
import '../interfaces/owner_service.dart';

class ApiOwnerService implements OwnerService {
  ApiOwnerService({OwnerLocalDao? local}) : _local = local ?? OwnerLocalDao();

  /// Cache SQLite de la console propriétaire (table `owner_cache`).
  final OwnerLocalDao _local;

  /// GET avec repli SQLite : une ligne `owner_cache` par écran ([key]).
  Future<T> _cached<T>(String key, String endpoint, T Function(dynamic data) parse) {
    return networkFirst(
      remote: () async => ApiClient.handleResponse(await ApiClient.get(endpoint)),
      save: (json) => _local.saveDoc(key, json),
      load: () => _local.loadDoc(key),
      parse: parse,
    );
  }

  /// Après une modification réussie, applique le même changement à la liste
  /// enregistrée pour que l'affichage hors-ligne reste cohérent.
  Future<void> _editCachedList(String key, List<dynamic> Function(List<dynamic> list) edit) {
    return updateCacheSafely(() async {
      final cached = await _local.loadDoc(key);
      if (cached is List) await _local.saveDoc(key, edit(List<dynamic>.from(cached)));
    });
  }

  Future<void> _upsertInCachedList(String key, dynamic item) {
    if (item is! Map) return Future.value();
    return _editCachedList(key, (list) {
      final index = list.indexWhere((e) => e is Map && e['id'] == item['id']);
      if (index >= 0) {
        list[index] = item;
      } else {
        list.add(item);
      }
      return list;
    });
  }

  Future<void> _removeFromCachedList(String key, String id) =>
      _editCachedList(key, (list) => list..removeWhere((e) => e is Map && e['id'] == id));

  static List<T> _list<T>(dynamic data, T Function(dynamic json) parse) =>
      data == null ? <T>[] : (data as List).map(parse).toList();

  @override
  Future<OwnerRestaurant> getMyRestaurant() => _cached(
        OwnerLocalDao.restaurantKey,
        '/owner/restaurant',
        (data) => OwnerRestaurant.fromJson(data),
      );

  @override
  Future<OwnerRestaurant> updateMyRestaurant(OwnerRestaurant restaurant) async {
    final response = await ApiClient.put('/owner/restaurant', restaurant.toJson());
    final data = ApiClient.handleResponse(response);
    final updated = OwnerRestaurant.fromJson(data);
    await updateCacheSafely(() => _local.saveDoc(OwnerLocalDao.restaurantKey, data));
    return updated;
  }

  @override
  Future<List<MenuItem>> getMyMenuItems() => _cached(
        OwnerLocalDao.menuItemsKey,
        '/owner/menu-items',
        (data) => _list(data, (json) => MenuItem.fromJson(json)),
      );

  @override
  Future<MenuItem> createMenuItem(MenuItem item) async {
    final response = await ApiClient.post('/owner/menu-items', item.toJson());
    final data = ApiClient.handleResponse(response);
    final created = MenuItem.fromJson(data);
    await _upsertInCachedList(OwnerLocalDao.menuItemsKey, data);
    return created;
  }

  @override
  Future<MenuItem> updateMenuItem(String id, MenuItem item) async {
    final response = await ApiClient.put('/owner/menu-items/$id', item.toJson());
    final data = ApiClient.handleResponse(response);
    final updated = MenuItem.fromJson(data);
    await _upsertInCachedList(OwnerLocalDao.menuItemsKey, data);
    return updated;
  }

  @override
  Future<void> deleteMenuItem(String id) async {
    final response = await ApiClient.delete('/owner/menu-items/$id');
    ApiClient.handleResponse(response);
    await _removeFromCachedList(OwnerLocalDao.menuItemsKey, id);
  }

  @override
  Future<List<Reservation>> getMyReservations() => _cached(
        OwnerLocalDao.reservationsKey,
        '/owner/reservations',
        (data) => _list(data, (json) => Reservation.fromJson(json)),
      );

  @override
  Future<Reservation> updateReservationStatus(String id, String status) async {
    final response = await ApiClient.put(
      '/owner/reservations/$id/status',
      {'status': status},
    );
    final data = ApiClient.handleResponse(response);
    final updated = Reservation.fromJson(data);
    await _upsertInCachedList(OwnerLocalDao.reservationsKey, data);
    return updated;
  }

  @override
  Future<List<OwnerEvent>> getMyEvents() => _cached(
        OwnerLocalDao.eventsKey,
        '/owner/events',
        (data) => _list(data, (json) => OwnerEvent.fromJson(json)),
      );

  @override
  Future<OwnerEvent> createEvent(OwnerEvent event) async {
    final response = await ApiClient.post('/owner/events', event.toJson());
    final data = ApiClient.handleResponse(response);
    final created = OwnerEvent.fromJson(data);
    await _upsertInCachedList(OwnerLocalDao.eventsKey, data);
    return created;
  }

  @override
  Future<OwnerEvent> updateEvent(String id, OwnerEvent event) async {
    final response = await ApiClient.put('/owner/events/$id', event.toJson());
    final data = ApiClient.handleResponse(response);
    final updated = OwnerEvent.fromJson(data);
    await _upsertInCachedList(OwnerLocalDao.eventsKey, data);
    return updated;
  }

  @override
  Future<void> deleteEvent(String id) async {
    final response = await ApiClient.delete('/owner/events/$id');
    ApiClient.handleResponse(response);
    await _removeFromCachedList(OwnerLocalDao.eventsKey, id);
  }

  @override
  Future<List<Review>> getMyReviews() => _cached(
        OwnerLocalDao.reviewsKey,
        '/owner/reviews',
        (data) => _list(data, (json) => Review.fromJson(json)),
      );

  @override
  Future<OwnerStats> getStats() => _cached(
        OwnerLocalDao.statsKey,
        '/owner/stats',
        (data) => OwnerStats.fromJson(data),
      );

  @override
  Future<OwnerRestaurant> setLoyaltyEnabled(bool enabled) async {
    final response = await ApiClient.put('/owner/loyalty', {'enabled': enabled});
    final data = ApiClient.handleResponse(response);
    final updated = OwnerRestaurant.fromJson(data);
    await updateCacheSafely(() => _local.saveDoc(OwnerLocalDao.restaurantKey, data));
    return updated;
  }

  // Caisse : toujours en ligne (on valide un QR code / un bon une seule fois).

  @override
  Future<MemberLookup> lookupMember(String code) async {
    final response = await ApiClient.get('/owner/members/${Uri.encodeComponent(code)}');
    return MemberLookup.fromJson(ApiClient.handleResponse(response) as Map<String, dynamic>);
  }

  @override
  Future<Voucher> useVoucher(String voucherId) async {
    final response = await ApiClient.post('/owner/vouchers/$voucherId/use', {});
    return Voucher.fromJson(ApiClient.handleResponse(response) as Map<String, dynamic>);
  }
}

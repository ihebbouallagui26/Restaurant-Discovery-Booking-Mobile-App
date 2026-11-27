import '../../core/api/api_client.dart';
import '../../core/database/offline_cache.dart';
import '../../features/admin/data/admin_local_dao.dart';
import '../../features/restaurants/data/restaurant_local_dao.dart';
import '../../models/admin_stats.dart';
import '../../models/admin_user.dart';
import '../../models/owner_application.dart';
import '../../models/reservation.dart';
import '../../models/restaurant.dart';
import '../../models/review.dart';
import '../interfaces/admin_service.dart';

class ApiAdminService implements AdminService {
  ApiAdminService({AdminLocalDao? local, RestaurantLocalDao? restaurantsLocal})
      : _local = local ?? AdminLocalDao(),
        _restaurantsLocal = restaurantsLocal ?? RestaurantLocalDao();

  /// Cache SQLite de la console admin (table `admin_cache`).
  final AdminLocalDao _local;

  /// Table de la gestion restaurants : grâce à la base COMMUNE, une
  /// modification faite par l'admin est visible tout de suite côté restaurants.
  final RestaurantLocalDao _restaurantsLocal;

  /// GET avec repli SQLite : une ligne `admin_cache` par écran ([key]).
  Future<T> _cached<T>(String key, String endpoint, T Function(dynamic data) parse) {
    return networkFirst(
      remote: () async => ApiClient.handleResponse(await ApiClient.get(endpoint)),
      save: (json) => _local.saveDoc(key, json),
      load: () => _local.loadDoc(key),
      parse: parse,
    );
  }

  static List<T> _list<T>(dynamic data, T Function(dynamic json) parse) =>
      data == null ? <T>[] : (data as List).map(parse).toList();

  /// Applique [edit] à toutes les listes enregistrées dont la clé commence par [prefix].
  Future<void> _editCachedLists(String prefix, List<dynamic> Function(List<dynamic> list) edit) {
    return updateCacheSafely(() async {
      final docs = await _local.getAll(where: 'cache_key LIKE ?', whereArgs: ['$prefix%']);
      for (final doc in docs) {
        if (doc.data is List) {
          await _local.saveDoc(doc.key, edit(List<dynamic>.from(doc.data as List)));
        }
      }
    });
  }

  /// Remplace l'élément de même id dans les listes [prefix]* (sans en ajouter).
  Future<void> _replaceInCachedLists(String prefix, dynamic item) {
    if (item is! Map) return Future.value();
    return _editCachedLists(prefix, (list) {
      for (var i = 0; i < list.length; i++) {
        final e = list[i];
        if (e is Map && e['id'] == item['id']) list[i] = item;
      }
      return list;
    });
  }

  Future<void> _removeFromCachedLists(String prefix, String id) =>
      _editCachedLists(prefix, (list) => list..removeWhere((e) => e is Map && e['id'] == id));

  Future<AdminUser> _userChanged(dynamic data) async {
    final user = AdminUser.fromJson(data);
    await _replaceInCachedLists('users:', data);
    await updateCacheSafely(() => _local.saveDoc(AdminLocalDao.userKey(user.id), data));
    return user;
  }

  Future<Restaurant> _restaurantChanged(dynamic data) async {
    final restaurant = Restaurant.fromJson(data);
    await updateCacheSafely(() => _restaurantsLocal.saveOne(data));
    return restaurant;
  }

  // --- Users ---------------------------------------------------------

  @override
  Future<List<AdminUser>> getUsers({String? role}) => _cached(
        AdminLocalDao.usersKey(role),
        role != null ? '/admin/users?role=$role' : '/admin/users',
        (data) => _list(data, (json) => AdminUser.fromJson(json)),
      );

  @override
  Future<AdminUser> getUserById(String id) => _cached(
        AdminLocalDao.userKey(id),
        '/admin/users/$id',
        (data) => AdminUser.fromJson(data),
      );

  @override
  Future<AdminUser> setUserActive(String id, bool active) async {
    final response = await ApiClient.put('/admin/users/$id/status', {'active': active});
    return _userChanged(ApiClient.handleResponse(response));
  }

  @override
  Future<AdminUser> setUserRole(String id, String role) async {
    final response = await ApiClient.put('/admin/users/$id/role', {'role': role});
    return _userChanged(ApiClient.handleResponse(response));
  }

  @override
  Future<AdminUser> assignOwner(String userId, String restaurantId) async {
    final response = await ApiClient.post(
      '/admin/users/$userId/assign-owner',
      {'restaurantId': restaurantId},
    );
    return _userChanged(ApiClient.handleResponse(response));
  }

  @override
  Future<AdminUser> unassignOwner(String userId) async {
    final response = await ApiClient.post('/admin/users/$userId/unassign-owner', {});
    return _userChanged(ApiClient.handleResponse(response));
  }

  @override
  Future<void> deleteUser(String id) async {
    final response = await ApiClient.delete('/admin/users/$id');
    ApiClient.handleResponse(response);
    await _removeFromCachedLists('users:', id);
    await updateCacheSafely(() async {
      await _local.delete(AdminLocalDao.userKey(id));
    });
  }

  // --- Restaurants -----------------------------------------------------

  @override
  Future<Restaurant> createRestaurant(Map<String, dynamic> data) async {
    final response = await ApiClient.post('/restaurants', data);
    return _restaurantChanged(ApiClient.handleResponse(response));
  }

  @override
  Future<Restaurant> updateRestaurant(String id, Map<String, dynamic> data) async {
    final response = await ApiClient.put('/restaurants/$id', data);
    return _restaurantChanged(ApiClient.handleResponse(response));
  }

  @override
  Future<void> deleteRestaurant(String id) async {
    final response = await ApiClient.delete('/restaurants/$id');
    ApiClient.handleResponse(response);
    await updateCacheSafely(() async {
      await _restaurantsLocal.delete(id);
    });
  }

  @override
  Future<Map<String, dynamic>> getRestaurantRaw(String id) {
    // Le cache restaurants garde justement le JSON brut complet.
    return networkFirst(
      remote: () async => ApiClient.handleResponse(await ApiClient.get('/restaurants/$id')),
      save: (json) => _restaurantsLocal.saveOne(json),
      load: () => _restaurantsLocal.loadOne(id),
      parse: (data) => data is Map<String, dynamic> ? data : <String, dynamic>{},
    );
  }

  // --- Reviews -----------------------------------------------------------

  @override
  Future<List<Review>> getAllReviews() => _cached(
        AdminLocalDao.reviewsKey,
        '/admin/reviews',
        (data) => _list(data, (json) => Review.fromJson(json)),
      );

  @override
  Future<void> deleteReview(String id) async {
    final response = await ApiClient.delete('/admin/reviews/$id');
    ApiClient.handleResponse(response);
    await _removeFromCachedLists(AdminLocalDao.reviewsKey, id);
  }

  // --- Reservations (read-only oversight) --------------------------------

  @override
  Future<List<Reservation>> getAllReservations() => _cached(
        AdminLocalDao.reservationsKey,
        '/admin/reservations',
        (data) => _list(data, (json) => Reservation.fromJson(json)),
      );

  // --- Stats ---------------------------------------------------------

  @override
  Future<AdminStats> getStats() => _cached(
        AdminLocalDao.statsKey,
        '/admin/stats',
        (data) => AdminStats.fromJson(data),
      );

  // --- Restaurant owner requests ----------------------------------------

  @override
  Future<List<OwnerApplication>> getOwnerApplications({String? status}) => _cached(
        AdminLocalDao.applicationsKey(status),
        status != null ? '/admin/owner-applications?status=$status' : '/admin/owner-applications',
        (data) => _list(data, (json) => OwnerApplication.fromJson(json)),
      );

  @override
  Future<OwnerApplication> acceptOwnerApplication(String id) async {
    final data = ApiClient.handleResponse(await ApiClient.post('/admin/owner-applications/$id/accept', {}));
    final application = OwnerApplication.fromJson(data);
    await _replaceInCachedLists('owner_applications:', data);
    return application;
  }

  @override
  Future<OwnerApplication> rejectOwnerApplication(String id, {String? reason}) async {
    final data = ApiClient.handleResponse(
      await ApiClient.post('/admin/owner-applications/$id/reject', {'reason': reason ?? ''}),
    );
    final application = OwnerApplication.fromJson(data);
    await _replaceInCachedLists('owner_applications:', data);
    return application;
  }

  // --- Restaurant + owner in one step ------------------------------------

  @override
  Future<Restaurant> createRestaurantWithOwner(
    Map<String, dynamic> restaurant, {
    Map<String, dynamic>? newOwner,
    String? existingOwnerId,
  }) async {
    final body = <String, dynamic>{
      'restaurant': restaurant,
      if (newOwner != null) 'owner': newOwner,
      if (existingOwnerId != null) 'existingOwnerId': existingOwnerId,
    };
    final data = ApiClient.handleResponse(await ApiClient.post('/admin/restaurants', body));
    return _restaurantChanged(data);
  }
}

import '../../core/api/api_client.dart';
import '../../core/database/offline_cache.dart';
import '../../features/restaurants/data/restaurant_local_dao.dart';
import '../../models/restaurant.dart';
import '../interfaces/restaurant_service.dart';

class ApiRestaurantService implements RestaurantService {
  ApiRestaurantService({RestaurantLocalDao? local}) : _local = local ?? RestaurantLocalDao();

  /// Cache SQLite de la gestion restaurants (table `restaurants_cache`).
  final RestaurantLocalDao _local;

  static List<Restaurant> _parseList(dynamic data) => data == null
      ? <Restaurant>[]
      : (data as List).map((json) => Restaurant.fromJson(json)).toList();

  @override
  Future<List<Restaurant>> getRestaurants() {
    return networkFirst(
      remote: () async => ApiClient.handleResponse(await ApiClient.get('/restaurants')),
      save: (json) => _local.saveList(json),
      load: () => _local.loadList(orderBy: 'name COLLATE NOCASE ASC'),
      parse: _parseList,
    );
  }

  @override
  Future<Restaurant?> getRestaurantById(String id) {
    return networkFirst(
      remote: () async => ApiClient.handleResponse(await ApiClient.get('/restaurants/$id')),
      save: (json) => _local.saveOne(json),
      load: () => _local.loadOne(id),
      parse: (data) => data != null ? Restaurant.fromJson(data) : null,
    );
  }

  @override
  Future<List<Restaurant>> searchRestaurants(String query) async {
    // getRestaurants() bascule déjà sur SQLite hors-ligne : la recherche
    // fonctionne donc avec ou sans réseau.
    final restaurants = await getRestaurants();
    return restaurants
        .where((r) =>
            r.name.toLowerCase().contains(query.toLowerCase()) ||
            r.cuisine.toLowerCase().contains(query.toLowerCase()))
        .toList();
  }
}

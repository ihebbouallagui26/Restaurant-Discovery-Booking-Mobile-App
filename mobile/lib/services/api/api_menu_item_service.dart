import '../../core/api/api_client.dart';
import '../../core/database/offline_cache.dart';
import '../../features/restaurants/data/menu_item_local_dao.dart';
import '../../models/restaurant.dart';
import '../interfaces/menu_item_service.dart';

class ApiMenuItemService implements MenuItemService {
  ApiMenuItemService({MenuItemLocalDao? local}) : _local = local ?? MenuItemLocalDao();

  /// Cache SQLite des menus (table `menu_items_cache`).
  final MenuItemLocalDao _local;

  @override
  Future<List<MenuItem>> getMenuItems(String restaurantId) {
    return networkFirst(
      remote: () async =>
          ApiClient.handleResponse(await ApiClient.get('/menu-items/restaurant/$restaurantId')),
      save: (json) => _local.saveList(
        json,
        scope: 'restaurant:$restaurantId',
        where: 'restaurant_id = ?',
        whereArgs: [restaurantId],
      ),
      load: () => _local.loadList(
        scope: 'restaurant:$restaurantId',
        where: 'restaurant_id = ?',
        whereArgs: [restaurantId],
        orderBy: 'category, name',
      ),
      parse: (data) => data == null
          ? <MenuItem>[]
          : (data as List).map((json) => MenuItem.fromJson(json)).toList(),
    );
  }
}

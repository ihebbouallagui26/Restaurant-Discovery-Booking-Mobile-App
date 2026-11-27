import '../../../core/database/json_cache_dao.dart';
import '../../../core/database/local_table.dart';

/// Gestion RESTAURANTS (menus) — table `menu_items_cache`.
class MenuItemLocalDao extends EntityCacheDao {
  MenuItemLocalDao({super.helper});

  static final LocalTable table = EntityCacheDao.buildTable(
    'menu_items_cache',
    extraColumns: 'restaurant_id TEXT, name TEXT, category TEXT, price REAL',
    indexes: ['restaurant_id'],
  );

  @override
  LocalTable get localTable => table;

  @override
  Map<String, Object?> extractColumns(Map<String, dynamic> json) => {
        'restaurant_id': sqlText(json['restaurantId']),
        'name': sqlText(json['name']),
        'category': sqlText(json['category']),
        'price': sqlReal(json['price']),
      };
}

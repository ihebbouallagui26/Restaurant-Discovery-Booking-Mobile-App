import '../../../core/database/json_cache_dao.dart';
import '../../../core/database/local_table.dart';

/// Gestion RESTAURANTS — table `restaurants_cache`.
class RestaurantLocalDao extends EntityCacheDao {
  RestaurantLocalDao({super.helper});

  static final LocalTable table = EntityCacheDao.buildTable(
    'restaurants_cache',
    extraColumns: 'name TEXT, cuisine TEXT, rating REAL, is_open INTEGER',
    indexes: ['name', 'cuisine'],
  );

  @override
  LocalTable get localTable => table;

  @override
  Map<String, Object?> extractColumns(Map<String, dynamic> json) => {
        'name': sqlText(json['name']),
        'cuisine': sqlText(json['cuisine']),
        'rating': sqlReal(json['rating']),
        'is_open': sqlBool(json['isOpen']),
      };

  /// Recherche hors-ligne en SQL (LIKE) sur le nom et la cuisine.
  Future<List<Map<String, dynamic>>> searchLocal(String query) {
    final like = '%${query.trim()}%';
    return getAll(
      where: 'name LIKE ? OR cuisine LIKE ?',
      whereArgs: [like, like],
      orderBy: 'rating DESC',
    );
  }
}

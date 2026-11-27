import '../../../core/database/json_cache_dao.dart';
import '../../../core/database/local_table.dart';

/// Gestion AVIS — table `reviews_cache`.
class ReviewLocalDao extends EntityCacheDao {
  ReviewLocalDao({super.helper});

  static final LocalTable table = EntityCacheDao.buildTable(
    'reviews_cache',
    extraColumns: 'restaurant_id TEXT, user_id TEXT, rating REAL, created_at TEXT',
    indexes: ['restaurant_id', 'user_id'],
  );

  @override
  LocalTable get localTable => table;

  @override
  Map<String, Object?> extractColumns(Map<String, dynamic> json) => {
        'restaurant_id': sqlText(json['restaurantId']),
        'user_id': sqlText(json['userId']),
        'rating': sqlReal(json['rating']),
        'created_at': sqlText(json['createdAt']),
      };
}

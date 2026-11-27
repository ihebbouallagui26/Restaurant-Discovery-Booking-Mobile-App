import '../../../core/database/json_cache_dao.dart';
import '../../../core/database/local_table.dart';

/// Gestion PROPRIÉTAIRE (console owner) — table `owner_cache`.
/// Une ligne par écran du tableau de bord (restaurant, menu, réservations...).
class OwnerLocalDao extends DocumentCacheDao {
  OwnerLocalDao({super.helper});

  static final LocalTable table = DocumentCacheDao.buildTable('owner_cache');

  static const String restaurantKey = 'restaurant';
  static const String menuItemsKey = 'menu_items';
  static const String reservationsKey = 'reservations';
  static const String eventsKey = 'events';
  static const String reviewsKey = 'reviews';
  static const String statsKey = 'stats';

  @override
  LocalTable get localTable => table;
}

import '../../../core/database/json_cache_dao.dart';
import '../../../core/database/local_table.dart';

/// Gestion ADMINISTRATION — table `admin_cache`.
/// Une ligne par écran de la console admin (utilisateurs, avis, stats...).
class AdminLocalDao extends DocumentCacheDao {
  AdminLocalDao({super.helper});

  static final LocalTable table = DocumentCacheDao.buildTable('admin_cache');

  static String usersKey(String? role) => 'users:${role ?? 'ALL'}';
  static String userKey(String id) => 'user:$id';
  static const String reviewsKey = 'reviews';
  static const String reservationsKey = 'reservations';
  static const String statsKey = 'stats';
  static String applicationsKey(String? status) => 'owner_applications:${status ?? 'ALL'}';

  @override
  LocalTable get localTable => table;
}

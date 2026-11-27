import '../../../core/database/json_cache_dao.dart';
import '../../../core/database/local_table.dart';

/// Gestion RECOMMANDATIONS — table `recommendations_cache`.
class RecommendationLocalDao extends DocumentCacheDao {
  RecommendationLocalDao({super.helper});

  static final LocalTable table = DocumentCacheDao.buildTable('recommendations_cache');
  static const String mineKey = 'mine';

  @override
  LocalTable get localTable => table;
}

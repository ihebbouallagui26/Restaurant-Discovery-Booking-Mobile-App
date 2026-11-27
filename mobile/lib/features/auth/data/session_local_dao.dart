import '../../../core/database/json_cache_dao.dart';
import '../../../core/database/local_table.dart';

/// Gestion AUTHENTIFICATION — table `session_cache`.
/// Garde le profil de l'utilisateur connecté : l'app peut rouvrir la session
/// sans réseau (le jeton JWT, lui, reste dans shared_preferences).
class SessionLocalDao extends DocumentCacheDao {
  SessionLocalDao({super.helper});

  static final LocalTable table = DocumentCacheDao.buildTable('session_cache');
  static const String currentUserKey = 'current_user';

  @override
  LocalTable get localTable => table;
}

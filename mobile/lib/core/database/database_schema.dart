import '../../features/admin/data/admin_local_dao.dart';
import '../../features/auth/data/session_local_dao.dart';
import '../../features/events/data/event_local_dao.dart';
import '../../features/hangout/data/hangout_local_dao.dart';
import '../../features/loyalty/data/loyalty_local_dao.dart';
import '../../features/owner/data/owner_local_dao.dart';
import '../../features/profile/data/notification_local_dao.dart';
import '../../features/recommendations/data/recommendation_local_dao.dart';
import '../../features/reservations/data/reservation_local_dao.dart';
import '../../features/restaurants/data/menu_item_local_dao.dart';
import '../../features/restaurants/data/restaurant_local_dao.dart';
import '../../features/reviews/data/review_local_dao.dart';
import 'local_table.dart';

/// Schéma COMMUN de la base SQLite locale (fichier `hangout_local.db`).
///
/// ➜ Pour ajouter la table de votre gestion :
///   1. Déclarez-la dans votre feature, ex :
///        lib/features/events/data/event_local_dao.dart
///          static final table = EntityCacheDao.buildTable('events_cache', ...);
///   2. Ajoutez UNE ligne dans [tables] ci-dessous.
///
/// Pas besoin de toucher à la version : les tables manquantes sont créées
/// automatiquement à l'ouverture (CREATE TABLE IF NOT EXISTS), même sur un
/// téléphone où l'app était déjà installée.
///
/// Incrémentez [version] et ajoutez une étape dans [migrations] UNIQUEMENT
/// si vous modifiez une table qui existe déjà (ajout de colonne, etc.).
class DatabaseSchema {
  DatabaseSchema._();

  static const String databaseName = 'hangout_local.db';

  static const int version = 1;

  /// Table partagée : date de dernière synchronisation par clé de cache.
  /// Utilisée par toutes les gestions pour la stratégie cache-then-network.
  static const LocalTable syncMeta = LocalTable(
    name: 'sync_meta',
    columns: 'cache_key TEXT PRIMARY KEY, synced_at INTEGER NOT NULL',
  );

  /// Toutes les tables de l'application. Une ligne par gestion.
  static final List<LocalTable> tables = [
    syncMeta,                    // commun   : dates de synchronisation
    SessionLocalDao.table,       // auth     : session_cache
    RestaurantLocalDao.table,    // restos   : restaurants_cache
    MenuItemLocalDao.table,      // restos   : menu_items_cache
    EventLocalDao.table,         // events   : events_cache
    ReservationLocalDao.table,   // resas    : reservations_cache
    ReviewLocalDao.table,        // avis     : reviews_cache
    LoyaltyLocalDao.table,       // fidélité : loyalty_cache
    VoucherLocalDao.table,       // fidélité : vouchers_cache
    HangOutLocalDao.table,       // hangout  : hangouts_cache
    RecommendationLocalDao.table,// reco     : recommendations_cache
    NotificationLocalDao.table,  // profil   : notifications_cache
    OwnerLocalDao.table,         // owner    : owner_cache
    AdminLocalDao.table,         // admin    : admin_cache
  ];

  /// Migrations des tables existantes : clé = version cible.
  /// Exemple pour passer en version 2 :
  ///   2: ['ALTER TABLE events_cache ADD COLUMN price REAL DEFAULT 0'],
  static const Map<int, List<String>> migrations = {};
}

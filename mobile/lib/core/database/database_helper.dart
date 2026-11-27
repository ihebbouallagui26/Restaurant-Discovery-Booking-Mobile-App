import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'database_schema.dart';
import 'local_table.dart';

/// Point d'accès UNIQUE à la base SQLite locale, partagé par toutes les gestions.
///
/// Utilisation :
/// ```dart
/// final db = await DatabaseHelper.instance.database;
/// ```
/// En pratique, passez plutôt par un DAO qui étend `BaseLocalDao`.
class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();

  /// Future mémorisée : si deux gestions demandent la base en même temps au
  /// démarrage, elles attendent la MÊME ouverture (pas de double ouverture).
  Future<Database>? _opening;

  DatabaseFactory? _factoryOverride;
  String? _pathOverride;
  List<LocalTable>? _tablesOverride;

  Future<Database> get database => _opening ??= _open().catchError((Object e) {
        _opening = null; // permet de réessayer au prochain appel
        throw e;
      });

  DatabaseFactory get _factory {
    if (_factoryOverride != null) return _factoryOverride!;
    // Sur le web, sqflite natif n'existe pas : on utilise SQLite compilé en
    // WebAssembly (fichiers web/sqlite3.wasm et web/sqflite_sw.js).
    if (kIsWeb) return databaseFactoryFfiWeb;
    return databaseFactory; // Android / iOS
  }

  List<LocalTable> get _tables => _tablesOverride ?? DatabaseSchema.tables;

  Future<Database> _open() async {
    final String path;
    if (_pathOverride != null) {
      path = _pathOverride!;
    } else if (kIsWeb) {
      path = DatabaseSchema.databaseName;
    } else {
      path = p.join(await _factory.getDatabasesPath(), DatabaseSchema.databaseName);
    }

    return _factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: DatabaseSchema.version,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          await _ensureTables(db);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          for (var v = oldVersion + 1; v <= newVersion; v++) {
            for (final sql in DatabaseSchema.migrations[v] ?? const <String>[]) {
              await db.execute(sql);
            }
          }
          await _ensureTables(db);
        },
        // Filet de sécurité : si un membre ajoute une table sans changer la
        // version, elle est quand même créée sur les installations existantes.
        onOpen: _ensureTables,
      ),
    );
  }

  Future<void> _ensureTables(Database db) async {
    final names = <String>{};
    for (final table in _tables) {
      if (!names.add(table.name)) {
        throw StateError(
          'Table SQLite "${table.name}" déclarée deux fois dans DatabaseSchema.tables',
        );
      }
    }
    final batch = db.batch();
    for (final table in _tables) {
      for (final sql in table.createStatements) {
        batch.execute(sql);
      }
    }
    await batch.commit(noResult: true);
  }

  // ---------------------------------------------------------------------------
  // Synchronisation (table partagée sync_meta)
  // ---------------------------------------------------------------------------

  /// Enregistre que le cache [cacheKey] vient d'être rafraîchi depuis l'API.
  Future<void> markSynced(String cacheKey, {DateTime? at}) async {
    final db = await database;
    await db.insert(
      DatabaseSchema.syncMeta.name,
      {
        'cache_key': cacheKey,
        'synced_at': (at ?? DateTime.now()).millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Date de dernière synchronisation de [cacheKey], ou null si jamais.
  Future<DateTime?> lastSyncedAt(String cacheKey) async {
    final db = await database;
    final rows = await db.query(
      DatabaseSchema.syncMeta.name,
      where: 'cache_key = ?',
      whereArgs: [cacheKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return DateTime.fromMillisecondsSinceEpoch(rows.first['synced_at'] as int);
  }

  /// Vrai si le cache n'a jamais été rempli ou date de plus de [maxAge].
  Future<bool> isStale(String cacheKey, Duration maxAge) async {
    final last = await lastSyncedAt(cacheKey);
    return last == null || DateTime.now().difference(last) > maxAge;
  }

  // ---------------------------------------------------------------------------
  // Maintenance
  // ---------------------------------------------------------------------------

  /// Vide TOUTES les tables (à appeler à la déconnexion pour que les données
  /// d'un utilisateur ne soient pas visibles par le suivant).
  /// [keep] : noms des tables à conserver (ex: garder la session).
  Future<void> clearAllData({Set<String> keep = const {}}) async {
    final db = await database;
    await db.transaction((txn) async {
      for (final table in _tables) {
        if (!keep.contains(table.name)) await txn.delete(table.name);
      }
    });
  }

  /// Nombre de lignes de chaque table, dans l'ordre du schéma (écran "Stockage local").
  Future<Map<String, int>> tableCounts() async {
    final db = await database;
    final counts = <String, int>{};
    for (final table in _tables) {
      final rows = await db.rawQuery('SELECT COUNT(*) AS c FROM ${table.name}');
      counts[table.name] = rows.first['c'] as int;
    }
    return counts;
  }

  /// Date de la donnée la plus récente de chaque table de cache (colonne `cached_at`).
  Future<Map<String, DateTime>> lastCachedAt() async {
    final db = await database;
    final result = <String, DateTime>{};
    for (final table in _tables) {
      if (!table.columns.contains('cached_at')) continue;
      final rows = await db.rawQuery('SELECT MAX(cached_at) AS m FROM ${table.name}');
      final m = rows.first['m'];
      if (m is int) result[table.name] = DateTime.fromMillisecondsSinceEpoch(m);
    }
    return result;
  }

  /// Ferme la base (elle sera rouverte automatiquement au prochain accès).
  Future<void> close() async {
    final opening = _opening;
    _opening = null;
    if (opening != null) {
      try {
        await (await opening).close();
      } catch (_) {}
    }
  }

  /// Réservé aux tests : utilise une autre fabrique / un autre chemin
  /// (ex: sqflite_common_ffi + base en mémoire) et éventuellement d'autres tables.
  @visibleForTesting
  Future<void> configureForTesting({
    required DatabaseFactory factory,
    String path = inMemoryDatabasePath,
    List<LocalTable>? tables,
  }) async {
    await close();
    _factoryOverride = factory;
    _pathOverride = path;
    _tablesOverride = tables;
  }
}

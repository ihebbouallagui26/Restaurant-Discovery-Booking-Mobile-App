import 'package:sqflite/sqflite.dart';

import 'database_helper.dart';
import 'local_table.dart';

/// CRUD local générique. Chaque gestion crée un DAO qui l'étend :
///
/// ```dart
/// class EventLocalDao extends BaseLocalDao<Event> {
///   static const table = LocalTable(
///     name: 'events_cache',
///     columns: 'id TEXT PRIMARY KEY, title TEXT NOT NULL, event_date INTEGER',
///   );
///   @override LocalTable get localTable => table;
///   @override Map<String, Object?> toRow(Event e) => {...};
///   @override Event fromRow(Map<String, Object?> row) => Event(...);
/// }
/// ```
abstract class BaseLocalDao<T> {
  BaseLocalDao({DatabaseHelper? helper}) : _helper = helper ?? DatabaseHelper.instance;

  final DatabaseHelper _helper;

  /// La base commune utilisée par ce DAO.
  DatabaseHelper get helper => _helper;

  LocalTable get localTable;

  /// Nom de la colonne clé primaire (par défaut `id`).
  String get primaryKey => 'id';

  /// Objet Dart -> ligne SQLite (types autorisés : int, double, String, Uint8List, null).
  Map<String, Object?> toRow(T item);

  /// Ligne SQLite -> objet Dart.
  T fromRow(Map<String, Object?> row);

  String get tableName => localTable.name;

  Future<Database> get db => _helper.database;

  // ------------------------------- CREATE / UPDATE ---------------------------

  /// Insère ou remplace (si la clé primaire existe déjà).
  Future<void> upsert(T item) async {
    await (await db).insert(tableName, toRow(item),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Insère ou remplace plusieurs éléments en une seule transaction.
  Future<void> upsertAll(Iterable<T> items) async {
    final database = await db;
    await database.transaction((txn) async {
      final batch = txn.batch();
      for (final item in items) {
        batch.insert(tableName, toRow(item), conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    });
  }

  /// Remplace tout le contenu de la table (rafraîchissement du cache).
  /// Atomique : en cas d'erreur, l'ancien cache est conservé.
  Future<void> replaceAll(Iterable<T> items) async {
    final database = await db;
    await database.transaction((txn) async {
      await txn.delete(tableName);
      final batch = txn.batch();
      for (final item in items) {
        batch.insert(tableName, toRow(item), conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    });
  }

  /// Remplace uniquement les lignes qui correspondent à [where] (ex: les
  /// événements d'UN restaurant) sans toucher aux autres. Atomique.
  Future<void> replaceWhere(Iterable<T> items, {String? where, List<Object?>? whereArgs}) async {
    final database = await db;
    await database.transaction((txn) async {
      await txn.delete(tableName, where: where, whereArgs: whereArgs);
      final batch = txn.batch();
      for (final item in items) {
        batch.insert(tableName, toRow(item), conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    });
  }

  /// Met à jour un élément existant. Retourne le nombre de lignes modifiées.
  Future<int> update(T item) async {
    final row = toRow(item);
    return (await db).update(tableName, row,
        where: '$primaryKey = ?', whereArgs: [row[primaryKey]]);
  }

  // ------------------------------------ READ ---------------------------------

  Future<List<T>> getAll({String? where, List<Object?>? whereArgs, String? orderBy, int? limit}) async {
    final rows = await (await db).query(tableName,
        where: where, whereArgs: whereArgs, orderBy: orderBy, limit: limit);
    return rows.map(fromRow).toList();
  }

  Future<T?> getById(Object id) async {
    final rows = await (await db)
        .query(tableName, where: '$primaryKey = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : fromRow(rows.first);
  }

  Future<int> count({String? where, List<Object?>? whereArgs}) async {
    final rows = await (await db).query(tableName,
        columns: ['COUNT(*) AS c'], where: where, whereArgs: whereArgs);
    return rows.first['c'] as int;
  }

  // ----------------------------------- DELETE --------------------------------

  Future<int> delete(Object id) async {
    return (await db).delete(tableName, where: '$primaryKey = ?', whereArgs: [id]);
  }

  Future<int> clear() async => (await db).delete(tableName);
}

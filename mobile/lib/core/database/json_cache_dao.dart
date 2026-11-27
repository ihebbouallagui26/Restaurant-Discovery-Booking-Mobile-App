import 'dart:convert';

import 'base_local_dao.dart';
import 'local_table.dart';

/// Pourquoi stocker le JSON brut (`payload`) ?
/// Les modèles de l'app n'ont pas tous un `toJson()`. En gardant exactement
/// la réponse de l'API, on relit les données avec le même `Model.fromJson()`
/// qu'en ligne : aucun champ perdu, aucune différence entre en ligne et hors-ligne.
/// Les colonnes "métier" (restaurant_id, status, rating...) sont extraites en
/// plus pour pouvoir filtrer / trier en SQL.

// =============================================================================
// 1) Cache d'ENTITÉS : une ligne SQLite par objet (événement, avis, ...)
// =============================================================================

abstract class EntityCacheDao extends BaseLocalDao<Map<String, dynamic>> {
  EntityCacheDao({super.helper});

  /// Construit une table d'entités : `id`, vos colonnes métier, `payload`, `cached_at`.
  static LocalTable buildTable(
    String name, {
    String extraColumns = '',
    List<String> indexes = const [],
  }) {
    final extra = extraColumns.trim().isEmpty ? '' : '${extraColumns.trim()}, ';
    return LocalTable(
      name: name,
      columns: 'id TEXT PRIMARY KEY, $extra'
          'payload TEXT NOT NULL, cached_at INTEGER NOT NULL',
      indexes: indexes,
    );
  }

  /// Colonnes métier extraites du JSON (sans id / payload / cached_at).
  Map<String, Object?> extractColumns(Map<String, dynamic> json);

  String idOf(Map<String, dynamic> json) => (json['id'] ?? json['_id'] ?? '').toString();

  @override
  Map<String, Object?> toRow(Map<String, dynamic> json) => {
        'id': idOf(json),
        ...extractColumns(json),
        'payload': jsonEncode(json),
        'cached_at': DateTime.now().millisecondsSinceEpoch,
      };

  @override
  Map<String, dynamic> fromRow(Map<String, Object?> row) =>
      Map<String, dynamic>.from(jsonDecode(row['payload'] as String) as Map);

  String _syncKey(String scope) => '$tableName:$scope';

  static List<Map<String, dynamic>> _maps(dynamic data) => [
        if (data is List)
          for (final e in data)
            if (e is Map) Map<String, dynamic>.from(e),
      ];

  /// Enregistre une liste reçue de l'API.
  /// [scope] identifie la requête (ex: 'all', 'restaurant:42') et [where]
  /// délimite les lignes qu'elle remplace (null = toute la table).
  Future<void> saveList(
    dynamic data, {
    String scope = 'all',
    String? where,
    List<Object?>? whereArgs,
  }) async {
    final items = _maps(data).where((j) => idOf(j).isNotEmpty);
    await replaceWhere(items, where: where, whereArgs: whereArgs);
    await helper.markSynced(_syncKey(scope));
  }

  /// Relit une liste enregistrée. Retourne null si cette requête n'a JAMAIS
  /// été enregistrée (différent d'une liste vide).
  Future<List<Map<String, dynamic>>?> loadList({
    String scope = 'all',
    String? where,
    List<Object?>? whereArgs,
    String? orderBy,
  }) async {
    if (await helper.lastSyncedAt(_syncKey(scope)) == null) return null;
    return getAll(where: where, whereArgs: whereArgs, orderBy: orderBy);
  }

  /// Enregistre / remplace un seul objet (création, modification).
  Future<void> saveOne(dynamic data) async {
    if (data is Map) {
      final json = Map<String, dynamic>.from(data);
      if (idOf(json).isNotEmpty) await upsert(json);
    }
  }

  Future<Map<String, dynamic>?> loadOne(String id) => getById(id);

  Future<DateTime?> lastSync({String scope = 'all'}) => helper.lastSyncedAt(_syncKey(scope));
}

// =============================================================================
// 2) Cache de DOCUMENTS : une ligne par clé (tableau de bord, statistiques...)
// =============================================================================

class CachedDocument {
  final String key;
  final dynamic data;
  final DateTime cachedAt;
  CachedDocument(this.key, this.data, this.cachedAt);
}

abstract class DocumentCacheDao extends BaseLocalDao<CachedDocument> {
  DocumentCacheDao({super.helper});

  static LocalTable buildTable(String name) => LocalTable(
        name: name,
        columns: 'cache_key TEXT PRIMARY KEY, payload TEXT NOT NULL, cached_at INTEGER NOT NULL',
      );

  @override
  String get primaryKey => 'cache_key';

  @override
  Map<String, Object?> toRow(CachedDocument doc) => {
        'cache_key': doc.key,
        'payload': jsonEncode(doc.data),
        'cached_at': doc.cachedAt.millisecondsSinceEpoch,
      };

  @override
  CachedDocument fromRow(Map<String, Object?> row) => CachedDocument(
        row['cache_key'] as String,
        jsonDecode(row['payload'] as String),
        DateTime.fromMillisecondsSinceEpoch(row['cached_at'] as int),
      );

  Future<void> saveDoc(String key, dynamic data) =>
      upsert(CachedDocument(key, data, DateTime.now()));

  /// Données enregistrées pour [key], ou null si rien n'a jamais été enregistré.
  Future<dynamic> loadDoc(String key) async => (await getById(key))?.data;
}

// =============================================================================
// Conversions sûres JSON -> colonne SQLite (TEXT / REAL / INTEGER)
// =============================================================================

String? sqlText(dynamic v) => v?.toString();

double? sqlReal(dynamic v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');

int? sqlInt(dynamic v) => sqlReal(v)?.toInt();

int sqlBool(dynamic v) => v == true ? 1 : 0;

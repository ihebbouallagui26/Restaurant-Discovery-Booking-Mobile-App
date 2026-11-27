// Vérifie que la base SQLite COMMUNE fonctionne quand plusieurs gestions
// l'utilisent en même temps. Lancer : flutter test test/core/database_helper_test.dart

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hangout_app/core/database/base_local_dao.dart';
import 'package:hangout_app/core/database/database_helper.dart';
import 'package:hangout_app/core/database/database_schema.dart';
import 'package:hangout_app/core/database/local_table.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// ---- Trois "gestions" factices, comme le feraient trois membres du groupe ----

class Item {
  final String id;
  final String name;
  final int rank;
  Item(this.id, this.name, [this.rank = 0]);
}

class _ItemDao extends BaseLocalDao<Item> {
  _ItemDao(this.localTable);
  @override
  final LocalTable localTable;
  @override
  Map<String, Object?> toRow(Item i) => {'id': i.id, 'name': i.name, 'rank': i.rank};
  @override
  Item fromRow(Map<String, Object?> r) =>
      Item(r['id'] as String, r['name'] as String, r['rank'] as int);
}

LocalTable _table(String name) => LocalTable(
      name: name,
      columns: 'id TEXT PRIMARY KEY, name TEXT NOT NULL, rank INTEGER NOT NULL DEFAULT 0',
      indexes: const ['rank'],
    );

final eventsTable = _table('events_cache');
final restaurantsTable = _table('restaurant_favorites');
final reservationsTable = _table('reservations_history');

List<LocalTable> get allTables =>
    [DatabaseSchema.syncMeta, eventsTable, restaurantsTable, reservationsTable];

void main() {
  sqfliteFfiInit();
  final helper = DatabaseHelper.instance;
  late _ItemDao events, restaurants, reservations;

  setUp(() async {
    await helper.configureForTesting(factory: databaseFactoryFfi, tables: allTables);
    events = _ItemDao(eventsTable);
    restaurants = _ItemDao(restaurantsTable);
    reservations = _ItemDao(reservationsTable);
  });

  tearDown(() => helper.close());

  test('ouvertures simultanées -> une seule et même connexion', () async {
    final dbs = await Future.wait(List.generate(10, (_) => helper.database));
    expect(dbs.toSet().length, 1);
  });

  test('toutes les tables (et leurs index) sont créées', () async {
    final db = await helper.database;
    final rows = await db.rawQuery("SELECT type, name FROM sqlite_master WHERE type IN ('table','index')");
    final names = rows.map((r) => r['name']).toSet();
    for (final t in allTables) {
      expect(names, contains(t.name));
    }
    expect(names, contains('idx_events_cache_rank'));
  });

  test('le schéma réel de l\'app est valide', () async {
    await helper.configureForTesting(factory: databaseFactoryFfi);
    final db = await helper.database;
    for (final t in DatabaseSchema.tables) {
      final r = await db.rawQuery("SELECT name FROM sqlite_master WHERE type='table' AND name=?", [t.name]);
      expect(r, isNotEmpty, reason: 'table ${t.name} manquante');
    }
  });

  test('CRUD complet sur une gestion', () async {
    await events.upsert(Item('e1', 'Jazz', 2));
    await events.upsert(Item('e2', 'Vin', 1));
    expect(await events.count(), 2);
    expect((await events.getById('e1'))!.name, 'Jazz');

    await events.upsert(Item('e1', 'Jazz Live', 2)); // upsert = remplace
    expect(await events.count(), 2);
    expect((await events.getById('e1'))!.name, 'Jazz Live');

    expect(await events.update(Item('e2', 'Dégustation', 1)), 1);
    expect(await events.update(Item('absent', 'x')), 0);

    final sorted = await events.getAll(orderBy: 'rank ASC');
    expect(sorted.map((e) => e.id), ['e2', 'e1']);
    expect((await events.getAll(where: 'rank > ?', whereArgs: [1])).single.id, 'e1');

    expect(await events.delete('e1'), 1);
    expect(await events.getById('e1'), isNull);
  });

  test('les gestions sont isolées les unes des autres', () async {
    await events.upsertAll([Item('1', 'a'), Item('2', 'b')]);
    await restaurants.upsert(Item('1', 'Le Spot'));
    await reservations.upsert(Item('r1', 'Table 4'));

    expect(await events.count(), 2);
    expect(await restaurants.count(), 1);
    expect((await restaurants.getById('1'))!.name, 'Le Spot'); // même id, autre table

    await events.clear();
    expect(await events.count(), 0);
    expect(await restaurants.count(), 1);
    expect(await reservations.count(), 1);
  });

  test('écritures concurrentes de plusieurs gestions', () async {
    await Future.wait([
      for (var i = 0; i < 50; i++) events.upsert(Item('e$i', 'event $i', i)),
      for (var i = 0; i < 50; i++) restaurants.upsert(Item('r$i', 'resto $i', i)),
      reservations.upsertAll(List.generate(100, (i) => Item('b$i', 'resa $i', i))),
    ]);
    expect(await events.count(), 50);
    expect(await restaurants.count(), 50);
    expect(await reservations.count(), 100);
  });

  test('replaceAll est atomique : en cas d\'erreur l\'ancien cache est gardé', () async {
    await events.replaceAll([Item('old', 'ancien')]);
    final bad = _BrokenDao(eventsTable);
    await expectLater(bad.replaceAll([Item('n1', 'ok'), Item('n2', 'casse')]), throwsA(anything));
    final left = await events.getAll();
    expect(left.single.id, 'old');

    await events.replaceAll([Item('n1', 'nouveau')]);
    expect((await events.getAll()).single.id, 'n1');
  });

  test('sync_meta partagée : markSynced / lastSyncedAt / isStale', () async {
    expect(await helper.lastSyncedAt('events'), isNull);
    expect(await helper.isStale('events', const Duration(minutes: 5)), isTrue);

    await helper.markSynced('events');
    expect(await helper.isStale('events', const Duration(minutes: 5)), isFalse);

    await helper.markSynced('restaurants', at: DateTime.now().subtract(const Duration(hours: 1)));
    expect(await helper.isStale('restaurants', const Duration(minutes: 5)), isTrue);
    expect(await helper.isStale('events', const Duration(minutes: 5)), isFalse);
  });

  test('clearAllData (déconnexion) vide toutes les gestions', () async {
    await events.upsert(Item('1', 'a'));
    await restaurants.upsert(Item('1', 'b'));
    await helper.markSynced('events');
    await helper.clearAllData();
    expect(await events.count(), 0);
    expect(await restaurants.count(), 0);
    expect(await helper.lastSyncedAt('events'), isNull);
  });

  group('base sur disque', () {
    late Directory dir;
    late String path;
    setUp(() async {
      dir = await Directory.systemTemp.createTemp('hangout_db_test');
      path = p.join(dir.path, 'test.db');
    });
    tearDown(() async {
      await helper.close();
      await dir.delete(recursive: true);
    });

    test('les données survivent à la fermeture / réouverture', () async {
      await helper.configureForTesting(factory: databaseFactoryFfi, path: path, tables: allTables);
      await events.upsert(Item('keep', 'persistant'));
      await helper.close();

      expect((await events.getById('keep'))!.name, 'persistant');
    });

    test('un membre ajoute sa table plus tard : créée sans perdre les données', () async {
      // Version installée : seulement la table événements.
      await helper.configureForTesting(
          factory: databaseFactoryFfi, path: path, tables: [DatabaseSchema.syncMeta, eventsTable]);
      await events.upsert(Item('e1', 'existant'));
      await helper.close();

      // Nouvelle version de l'app : un autre membre a ajouté sa table.
      await helper.configureForTesting(factory: databaseFactoryFfi, path: path, tables: allTables);
      await restaurants.upsert(Item('r1', 'nouvelle table'));
      expect(await restaurants.count(), 1);
      expect((await events.getById('e1'))!.name, 'existant');
    });
  });

  test('deux tables avec le même nom -> erreur claire', () async {
    await helper.configureForTesting(
        factory: databaseFactoryFfi, tables: [eventsTable, _table('events_cache')]);
    await expectLater(helper.database, throwsA(isA<StateError>()));
  });
}

/// DAO qui produit une ligne invalide (name NULL) pour le 2e élément.
class _BrokenDao extends _ItemDao {
  _BrokenDao(super.t);
  @override
  Map<String, Object?> toRow(Item i) =>
      {'id': i.id, 'name': i.name == 'casse' ? null : i.name, 'rank': i.rank};
}

// Teste SQLite sur TOUTES les gestions, avec un faux serveur HTTP :
//   1. serveur en ligne  -> les données arrivent ET sont enregistrées dans SQLite
//   2. serveur coupé     -> les mêmes données sont relues depuis SQLite
// Lancer : flutter test test/core/offline_gestions_test.dart

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hangout_app/core/api/api_client.dart';
import 'package:hangout_app/core/database/database_helper.dart';
import 'package:hangout_app/core/database/database_schema.dart';
import 'package:hangout_app/core/database/local_table.dart';
import 'package:hangout_app/core/database/offline_cache.dart';
import 'package:hangout_app/services/api/api_admin_service.dart';
import 'package:hangout_app/services/api/api_auth_service.dart';
import 'package:hangout_app/services/api/api_event_service.dart';
import 'package:hangout_app/services/api/api_hangout_service.dart';
import 'package:hangout_app/services/api/api_loyalty_service.dart';
import 'package:hangout_app/services/api/api_menu_item_service.dart';
import 'package:hangout_app/services/api/api_owner_service.dart';
import 'package:hangout_app/services/api/api_profile_service.dart';
import 'package:hangout_app/services/api/api_recommendation_service.dart';
import 'package:hangout_app/services/api/api_reservation_service.dart';
import 'package:hangout_app/services/api/api_restaurant_service.dart';
import 'package:hangout_app/services/api/api_review_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// ------------------------------- Faux serveur --------------------------------

final restaurant = {'id': 'r1', 'name': 'Le Spot', 'cuisine': 'Tunisienne', 'rating': 4.5, 'isOpen': true};
final event = {
  'id': 'e1', 'restaurantId': 'r1', 'restaurantName': 'Le Spot', 'title': 'Soirée Jazz',
  'image': '', 'eventDate': '2026-12-20T20:00:00', 'description': 'Live', 'category': 'LIVE_MUSIC',
  'price': 20, 'availableSpots': 30, 'bookedSpots': 5,
};
final reservation = {
  'id': 'b1', 'userId': 'u1', 'restaurantId': 'r1', 'restaurantName': 'Le Spot',
  'reservationDateTime': '2026-12-01T19:30:00', 'partySize': 4, 'status': 'CONFIRMED',
};
final review = {
  'id': 'v1', 'userId': 'u1', 'userName': 'Sami', 'restaurantId': 'r1', 'restaurantName': 'Le Spot',
  'rating': 4.0, 'comment': 'Très bon', 'createdAt': '2026-11-01T12:00:00',
};
final menuItem = {'id': 'm1', 'restaurantId': 'r1', 'name': 'Couscous', 'category': 'MAIN_COURSES', 'price': 18};
final hangout = {
  'id': 'h1', 'creatorId': 'u1', 'creatorName': 'Sami', 'restaurantId': 'r1', 'restaurantName': 'Le Spot',
  'plannedDateTime': '2026-12-05T20:00:00', 'description': 'Dîner', 'maxParticipants': 4,
};
final voucher = {'id': 'c1', 'code': 'ABC', 'restaurantId': 'r1', 'title': 'Café offert', 'status': 'ACTIVE'};
final notification = {
  'id': 'n1', 'userId': 'u1', 'type': 'RESERVATION', 'title': 'Confirmée', 'message': 'OK',
  'read': false, 'createdAt': '2026-11-20T10:00:00',
};
final user = {'id': 'u1', 'name': 'Sami', 'email': 'sami@test.tn', 'role': 'CLIENT', 'loyaltyPoints': 120};

final Map<String, Object?> routes = {
  'GET /restaurants': [restaurant],
  'GET /restaurants/r1': restaurant,
  'GET /menu-items/restaurant/r1': [menuItem],
  'GET /events': [event],
  'GET /events/e1': event,
  'GET /events/restaurant/r1': [event],
  'GET /reservations': [reservation],
  'DELETE /reservations/b1': null,
  'GET /reviews': [review],
  'GET /reviews/restaurant/r1': [review],
  'GET /reviews/user/u1': [review],
  'GET /hangouts': [hangout],
  'GET /loyalty/overview': {'totalPoints': 120, 'memberCode': 'HG-1', 'games': [], 'restaurants': []},
  'GET /loyalty/vouchers': [voucher],
  'GET /recommendations': {'source': 'AI', 'summary': 'Pour vous', 'suggestions': []},
  'GET /notifications': [notification],
  'PUT /notifications/n1/read': null,
  'GET /auth/me': user,
  'GET /owner/restaurant': restaurant,
  'GET /owner/menu-items': [menuItem],
  'DELETE /owner/menu-items/m1': null,
  'GET /owner/reservations': [reservation],
  'GET /owner/events': [event],
  'GET /owner/reviews': [review],
  'GET /owner/stats': <String, dynamic>{},
  'GET /admin/users': [user],
  'GET /admin/reviews': [review],
  'GET /admin/reservations': [reservation],
  'GET /admin/stats': <String, dynamic>{},
  'GET /admin/owner-applications': [],
  'DELETE /restaurants/r1': null,
};

enum Server { online, offline, down500, unauthorized }

Server server = Server.online;

final mockClient = MockClient((request) async {
  switch (server) {
    case Server.offline:
      throw http.ClientException('Failed host lookup'); // pas de réseau
    case Server.down500:
      return http.Response('{"message":"panne"}', 500);
    case Server.unauthorized:
      return http.Response('{"message":"token expiré"}', 401);
    case Server.online:
      final path = request.url.path.replaceFirst(RegExp(r'^.*?/api'), '');
      final key = '${request.method} $path${request.url.hasQuery ? '?${request.url.query}' : ''}';
      if (!routes.containsKey(key)) return http.Response('{"message":"introuvable"}', 404);
      final body = routes[key];
      return http.Response(body == null ? '' : jsonEncode(body), 200,
          headers: {'content-type': 'application/json; charset=utf-8'});
  }
});

/// Exécute [body] avec le faux serveur à la place du vrai réseau.
Future<T> withServer<T>(Server state, Future<T> Function() body) {
  server = state;
  return http.runWithClient(body, () => mockClient);
}

/// Appelle [call] en ligne puis serveur coupé : les deux résultats doivent être identiques.
Future<void> expectWorksOffline<T>(Future<T> Function() call, String Function(T) describe) async {
  final online = await withServer(Server.online, call);
  expect(OfflineStatus.instance.isOffline, isFalse);
  final offline = await withServer(Server.offline, call);
  expect(OfflineStatus.instance.isOffline, isTrue, reason: 'le bandeau hors-ligne doit s\'afficher');
  expect(describe(offline), describe(online));
  // Serveur en panne (5xx) : même comportement.
  expect(describe(await withServer(Server.down500, call)), describe(online));
}

Future<int> rows(String table) async {
  final db = await DatabaseHelper.instance.database;
  return (await db.rawQuery('SELECT COUNT(*) AS c FROM $table')).first['c'] as int;
}

void main() {
  sqfliteFfiInit();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await DatabaseHelper.instance.configureForTesting(factory: databaseFactoryFfi);
    OfflineStatus.instance.reset();
  });

  tearDown(() => DatabaseHelper.instance.close());

  test('le schéma contient une table par gestion, sans doublon', () async {
    final names = DatabaseSchema.tables.map((t) => t.name).toList();
    expect(names.toSet().length, names.length);
    expect(names, containsAll([
      'sync_meta', 'session_cache', 'restaurants_cache', 'menu_items_cache', 'events_cache',
      'reservations_cache', 'reviews_cache', 'loyalty_cache', 'vouchers_cache', 'hangouts_cache',
      'recommendations_cache', 'notifications_cache', 'owner_cache', 'admin_cache',
    ]));
    final counts = await DatabaseHelper.instance.tableCounts();
    expect(counts.keys, names);
  });

  group('chaque gestion fonctionne hors-ligne', () {
    test('Restaurants (+ recherche, + menus)', () async {
      final s = ApiRestaurantService();
      await expectWorksOffline(s.getRestaurants, (l) => l.map((r) => '${r.id}/${r.name}').join());
      await expectWorksOffline(() => s.getRestaurantById('r1'), (r) => r!.name);
      await expectWorksOffline(() => s.searchRestaurants('spot'), (l) => l.map((r) => r.id).join());
      await expectWorksOffline(() => ApiMenuItemService().getMenuItems('r1'), (l) => l.map((m) => m.name).join());
      expect(await rows('restaurants_cache'), 1);
      expect(await rows('menu_items_cache'), 1);
    });

    test('Événements', () async {
      final s = ApiEventService();
      await expectWorksOffline(s.getEvents, (l) => l.map((e) => '${e.title}${e.spotsLeft}').join());
      await expectWorksOffline(() => s.getEventById('e1'), (e) => e!.title);
      await expectWorksOffline(() => s.getEventsByRestaurant('r1'), (l) => l.map((e) => e.id).join());
      expect(await rows('events_cache'), 1);
    });

    test('Réservations (+ DELETE local à l\'annulation)', () async {
      final s = ApiReservationService();
      await expectWorksOffline(() => s.getUserReservations('u1'),
          (l) => l.map((r) => '${r.id}${r.status}${r.guests}').join());
      expect(await rows('reservations_cache'), 1);
      await withServer(Server.online, () => s.cancelReservation('b1'));
      expect(await rows('reservations_cache'), 0);
    });

    test('Avis', () async {
      final s = ApiReviewService();
      await expectWorksOffline(() => s.getReviews(), (l) => l.map((r) => r.comment).join());
      await expectWorksOffline(() => s.getReviews(restaurantId: 'r1', minRating: 3),
          (l) => l.map((r) => r.id).join());
      await expectWorksOffline(() => s.getUserReviews('u1'), (l) => l.map((r) => r.id).join());
      expect(await rows('reviews_cache'), 1);
    });

    test('Hang Out', () async {
      await expectWorksOffline(ApiHangOutService().getAllHangOuts,
          (l) => l.map((h) => '${h.id}${h.maxParticipants}').join());
      expect(await rows('hangouts_cache'), 1);
    });

    test('Fidélité (points + bons)', () async {
      final s = ApiLoyaltyService();
      await expectWorksOffline(s.getOverview, (o) => '${o.totalPoints}${o.memberCode}');
      await expectWorksOffline(s.getVouchers, (l) => l.map((v) => v.code).join());
      expect(await rows('loyalty_cache'), 1);
      expect(await rows('vouchers_cache'), 1);
    });

    test('Recommandations', () async {
      await expectWorksOffline(ApiRecommendationService().getRecommendations, (r) => r.summary);
      expect(await rows('recommendations_cache'), 1);
    });

    test('Notifications (+ UPDATE local "lue")', () async {
      final s = ApiProfileService();
      await expectWorksOffline(() => s.getNotifications('u1'), (l) => l.map((n) => n.title).join());
      await withServer(Server.online, () => s.markNotificationAsRead('n1'));
      final offline = await withServer(Server.offline, () => s.getNotifications('u1'));
      expect(offline.single.read, isTrue);
    });

    test('Authentification : session rouverte sans réseau', () async {
      await ApiClient.setToken('jwt');
      await expectWorksOffline(() => ApiAuthService().fetchCurrentUser(), (u) => '${u!.id}${u.name}${u.points}');
      expect(await rows('session_cache'), 1);
    });

    test('Console propriétaire (+ suppression d\'un plat)', () async {
      final s = ApiOwnerService();
      await expectWorksOffline(s.getMyRestaurant, (r) => r.name);
      await expectWorksOffline(s.getMyMenuItems, (l) => l.map((m) => m.id).join());
      await expectWorksOffline(s.getMyReservations, (l) => l.map((r) => r.id).join());
      await expectWorksOffline(s.getMyEvents, (l) => l.map((e) => e.id).join());
      await expectWorksOffline(s.getMyReviews, (l) => l.map((r) => r.id).join());
      await expectWorksOffline(s.getStats, (st) => st.runtimeType.toString());
      expect(await rows('owner_cache'), 6);

      await withServer(Server.online, () => s.deleteMenuItem('m1'));
      expect(await withServer(Server.offline, s.getMyMenuItems), isEmpty);
    });

    test('Console admin (+ base commune avec les restaurants)', () async {
      final s = ApiAdminService();
      await expectWorksOffline(() => s.getUsers(), (l) => l.map((u) => u.id).join());
      await expectWorksOffline(s.getAllReviews, (l) => l.map((r) => r.id).join());
      await expectWorksOffline(s.getAllReservations, (l) => l.map((r) => r.id).join());
      await expectWorksOffline(s.getStats, (st) => st.runtimeType.toString());
      await expectWorksOffline(() => s.getOwnerApplications(), (l) => '${l.length}');
      await expectWorksOffline(() => s.getRestaurantRaw('r1'), (m) => m['name'] as String);

      // L'admin supprime un restaurant -> la table de la gestion restaurants est mise à jour.
      expect(await rows('restaurants_cache'), 1);
      await withServer(Server.online, () => s.deleteRestaurant('r1'));
      expect(await rows('restaurants_cache'), 0);
    });
  });

  group('règles de sécurité', () {
    test('sans cache et sans réseau : l\'erreur remonte (pas de liste vide trompeuse)', () async {
      await expectLater(withServer(Server.offline, ApiEventService().getEvents), throwsA(isA<ApiException>()));
      expect(OfflineStatus.instance.isOffline, isFalse);
    });

    test('401 : jamais de repli sur le cache (session invalide)', () async {
      final s = ApiEventService();
      await withServer(Server.online, s.getEvents);
      await expectLater(withServer(Server.unauthorized, s.getEvents), throwsA(isA<UnauthorizedException>()));
    });

    test('404 : erreur métier remontée telle quelle', () async {
      final s = ApiEventService();
      await withServer(Server.online, s.getEvents);
      await expectLater(withServer(Server.online, () => s.getEventById('inconnu')), throwsA(isA<ApiException>()));
    });

    test('retour du réseau : le bandeau hors-ligne disparaît', () async {
      final s = ApiHangOutService();
      await withServer(Server.online, s.getAllHangOuts);
      await withServer(Server.offline, s.getAllHangOuts);
      expect(OfflineStatus.instance.isOffline, isTrue);
      await withServer(Server.online, s.getAllHangOuts);
      expect(OfflineStatus.instance.isOffline, isFalse);
    });

    test('déconnexion : toutes les tables sont vidées', () async {
      await withServer(Server.online, ApiEventService().getEvents);
      await withServer(Server.online, ApiRestaurantService().getRestaurants);
      await DatabaseHelper.instance.clearAllData();
      final counts = await DatabaseHelper.instance.tableCounts();
      expect(counts.values.every((c) => c == 0), isTrue);
    });

    test('SQLite en panne : l\'app en ligne continue de fonctionner', () async {
      // Une table au SQL invalide : l'ouverture de la base échoue à coup sûr.
      await DatabaseHelper.instance.configureForTesting(
        factory: databaseFactoryFfi,
        tables: const [LocalTable(name: 'cassee', columns: 'SQL INVALIDE ((')],
      );
      await expectLater(DatabaseHelper.instance.database, throwsA(anything));
      final events = await withServer(Server.online, ApiEventService().getEvents);
      expect(events.single.title, 'Soirée Jazz');
    });
  });
}

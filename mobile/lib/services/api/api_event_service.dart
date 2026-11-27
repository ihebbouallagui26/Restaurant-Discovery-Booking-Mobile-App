import 'package:flutter/foundation.dart';

import '../../core/api/api_client.dart';
import '../../core/database/offline_cache.dart';
import '../../features/events/data/event_local_dao.dart';
import '../../models/event.dart';
import '../../models/reservation.dart';
import '../interfaces/event_service.dart';
import '../../models/weather.dart';

class ApiEventService implements EventService {
  ApiEventService({EventLocalDao? local}) : _local = local ?? EventLocalDao();

  /// Cache SQLite de la gestion événements (table `events_cache`).
  final EventLocalDao _local;

  static List<Event> _parseList(dynamic data) =>
      data == null ? <Event>[] : (data as List).map((json) => Event.fromJson(json)).toList();

  @override
  Future<List<Event>> getEvents() {
    return networkFirst(
      remote: () async => ApiClient.handleResponse(await ApiClient.get('/events')),
      save: (json) => _local.saveList(json),
      load: () => _local.loadList(orderBy: 'event_date ASC'),
      parse: _parseList,
    );
  }

  @override
  Future<Event?> getEventById(String id) {
    return networkFirst(
      remote: () async => ApiClient.handleResponse(await ApiClient.get('/events/$id')),
      save: (json) => _local.saveOne(json),
      load: () => _local.loadOne(id),
      parse: (data) => data != null ? Event.fromJson(data) : null,
    );
  }

  @override
  Future<List<Event>> getEventsByRestaurant(String restaurantId) {
    return networkFirst(
      remote: () async =>
          ApiClient.handleResponse(await ApiClient.get('/events/restaurant/$restaurantId')),
      save: (json) => _local.saveList(
        json,
        scope: 'restaurant:$restaurantId',
        where: 'restaurant_id = ?',
        whereArgs: [restaurantId],
      ),
      load: () => _local.loadList(
        scope: 'restaurant:$restaurantId',
        where: 'restaurant_id = ?',
        whereArgs: [restaurantId],
        orderBy: 'event_date ASC',
      ),
      parse: _parseList,
    );
  }

  @override
  Future<Reservation> registerForEvent(
    String eventId, {
    required String name,
    required String phone,
    required int people,
  }) async {
    final response = await ApiClient.post('/events/$eventId/register', {
      'contactName': name,
      'contactPhone': phone,
      'partySize': people,
    });
    final data = ApiClient.handleResponse(response);
    return Reservation.fromJson(data);
  }

  Future<Weather> getEventWeather(String eventId) async {
    try {
      final response = await ApiClient.get('/events/$eventId/weather');
      final data = ApiClient.handleResponse(response);

      if (data != null) {
        return Weather.fromJson(data as Map<String, dynamic>);
      }
    } catch (e) {
      // En cas d'erreur réseau ou de parsing
      debugPrint('Erreur météo: $e');
    }
    return Weather(available: false, message: 'Météo indisponible');
  }
}

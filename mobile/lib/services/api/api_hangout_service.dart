import '../../core/api/api_client.dart';
import '../../core/database/offline_cache.dart';
import '../../features/hangout/data/hangout_local_dao.dart';
import '../../models/hangout.dart';
import '../interfaces/hangout_service.dart';

class ApiHangOutService implements HangOutService {
  ApiHangOutService({HangOutLocalDao? local}) : _local = local ?? HangOutLocalDao();

  /// Cache SQLite de la gestion Hang Out (table `hangouts_cache`).
  final HangOutLocalDao _local;

  /// Enregistre la sortie renvoyée par le serveur puis la convertit.
  Future<HangOut> _saveAndParse(dynamic data) async {
    final hangout = HangOut.fromJson(data);
    await updateCacheSafely(() => _local.saveOne(data));
    return hangout;
  }

  @override
  Future<List<HangOut>> getAllHangOuts() {
    return networkFirst(
      remote: () async => ApiClient.handleResponse(await ApiClient.get('/hangouts')),
      save: (json) => _local.saveList(json),
      load: () => _local.loadList(orderBy: 'planned_date ASC'),
      parse: (data) => data == null
          ? <HangOut>[]
          : (data as List).map((json) => HangOut.fromJson(json)).toList(),
    );
  }

  @override
  Future<HangOut> createHangOut(HangOut hangout) async {
    final rawTitle = hangout.message.trim();
    final title = rawTitle.isEmpty
        ? 'Hang Out at ${hangout.restaurantName}'
        : (rawTitle.length > 60 ? rawTitle.substring(0, 60) : rawTitle);

    final body = {
      'restaurantId': hangout.restaurantId,
      'title': title,
      'description': hangout.message,
      'plannedDateTime': hangout.datetime.toIso8601String(),
      'maxParticipants': hangout.maxParticipants,
      'restaurantLatitude': hangout.restaurantLatitude,
      'restaurantLongitude': hangout.restaurantLongitude,
      'meetingPointName': hangout.meetingPointName,
      'meetingPointLatitude': hangout.meetingPointLatitude,
      'meetingPointLongitude': hangout.meetingPointLongitude,
    };

    final response = await ApiClient.post('/hangouts', body);
    final data = ApiClient.handleResponse(response);
    return _saveAndParse(data);
  }

  @override
  Future<HangOut> requestToJoin(String hangoutId) async {
    final response = await ApiClient.post('/hangouts/$hangoutId/join', {});
    return _saveAndParse(ApiClient.handleResponse(response));
  }

  @override
  Future<void> acceptRequest(String hangoutId, String requestId) async {
    final response = await ApiClient.put('/hangouts/$hangoutId/requests/$requestId/accept', {});
    ApiClient.handleResponse(response);
  }

  @override
  Future<void> declineRequest(String hangoutId, String requestId) async {
    final response = await ApiClient.put('/hangouts/$hangoutId/requests/$requestId/decline', {});
    ApiClient.handleResponse(response);
  }

  /// Update restaurant GPS coordinates for a hangout
  Future<HangOut> updateRestaurantCoordinates(
    String hangoutId,
    double latitude,
    double longitude,
  ) async {
    final body = {
      'restaurantLatitude': latitude,
      'restaurantLongitude': longitude,
    };
    final response = await ApiClient.put(
      '/hangouts/$hangoutId/restaurant-coordinates',
      body,
    );
    return _saveAndParse(ApiClient.handleResponse(response));
  }

  /// Update meeting point details for a hangout
  Future<HangOut> updateMeetingPoint(
    String hangoutId,
    String? meetingPointName,
    double? latitude,
    double? longitude,
  ) async {
    final body = {
      'meetingPointName': meetingPointName,
      'meetingPointLatitude': latitude,
      'meetingPointLongitude': longitude,
    };
    final response = await ApiClient.put(
      '/hangouts/$hangoutId/meeting-point',
      body,
    );
    return _saveAndParse(ApiClient.handleResponse(response));
  }
}

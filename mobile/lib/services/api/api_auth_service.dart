import '../../core/api/api_client.dart';
import '../../core/database/offline_cache.dart';
import '../../features/auth/data/session_local_dao.dart';
import '../../models/user.dart';
import '../interfaces/auth_service.dart';

class ApiAuthService implements AuthService {
  ApiAuthService({SessionLocalDao? local}) : _local = local ?? SessionLocalDao();

  /// Cache SQLite de la session (table `session_cache`).
  final SessionLocalDao _local;

  User? _currentUser;

  Future<void> _rememberUser(dynamic userJson) =>
      updateCacheSafely(() => _local.saveDoc(SessionLocalDao.currentUserKey, userJson));

  @override
  Future<User?> login(String email, String password) async {
    final body = {
      'email': email,
      'password': password,
    };

    final response = await ApiClient.post('/auth/login', body);
    final data = ApiClient.handleResponse(response);

    if (data != null && data['user'] != null) {
      await ApiClient.setToken(data['token']);
      _currentUser = User.fromJson(data['user']);
      await _rememberUser(data['user']);
      return _currentUser;
    }

    return null;
  }

  @override
  Future<User?> register(String name, String email, String password) async {
    final body = {
      'name': name,
      'email': email,
      'password': password,
      'phone': '',
      'avatar': 'https://randomuser.me/api/portraits/men/1.jpg',
    };

    final response = await ApiClient.post('/auth/register', body);
    final data = ApiClient.handleResponse(response);

    if (data != null && data['user'] != null) {
      await ApiClient.setToken(data['token']);
      _currentUser = User.fromJson(data['user']);
      await _rememberUser(data['user']);
      return _currentUser;
    }

    return null;
  }

  @override
  Future<void> submitOwnerApplication(Map<String, dynamic> data) async {
    final response = await ApiClient.post('/auth/owner-application', data);
    ApiClient.handleResponse(response);
  }

  @override
  Future<void> logout() async {
    _currentUser = null;
    await ApiClient.clearToken();
  }

  @override
  User? getCurrentUser() {
    return _currentUser;
  }

  @override
  Future<User?> fetchCurrentUser() async {
    if (!ApiClient.hasToken) return null;

    // Hors-ligne : on rouvre la session avec le profil enregistré dans SQLite.
    // Un jeton refusé (401/403) n'utilise jamais le cache.
    _currentUser = await networkFirst(
      remote: () async => ApiClient.handleResponse(await ApiClient.get('/auth/me')),
      save: (json) => _local.saveDoc(SessionLocalDao.currentUserKey, json),
      load: () => _local.loadDoc(SessionLocalDao.currentUserKey),
      parse: (data) => data != null ? User.fromJson(data) : null,
    );
    return _currentUser;
  }
}

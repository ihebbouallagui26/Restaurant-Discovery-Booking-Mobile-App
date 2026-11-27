import '../../core/api/api_client.dart';
import '../../core/database/offline_cache.dart';
import '../../features/recommendations/data/recommendation_local_dao.dart';
import '../../models/recommendation.dart';
import '../interfaces/recommendation_service.dart';

class ApiRecommendationService implements RecommendationService {
  ApiRecommendationService({RecommendationLocalDao? local})
      : _local = local ?? RecommendationLocalDao();

  /// Cache SQLite des recommandations (table `recommendations_cache`).
  final RecommendationLocalDao _local;

  @override
  Future<Recommendation> getRecommendations() {
    return networkFirst(
      remote: () async => ApiClient.handleResponse(await ApiClient.get('/recommendations')),
      save: (json) => _local.saveDoc(RecommendationLocalDao.mineKey, json),
      load: () => _local.loadDoc(RecommendationLocalDao.mineKey),
      parse: (data) => Recommendation.fromJson(data as Map<String, dynamic>),
    );
  }
}

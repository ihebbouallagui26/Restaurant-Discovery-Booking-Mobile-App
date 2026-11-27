import '../../core/api/api_client.dart';
import '../../core/database/offline_cache.dart';
import '../../features/reviews/data/review_local_dao.dart';
import '../../models/review.dart';
import '../interfaces/review_service.dart';

class ApiReviewService implements ReviewService {
  ApiReviewService({ReviewLocalDao? local}) : _local = local ?? ReviewLocalDao();

  /// Cache SQLite de la gestion avis (table `reviews_cache`).
  final ReviewLocalDao _local;

  static List<Review> _parseList(dynamic data) =>
      data == null ? <Review>[] : (data as List).map((json) => Review.fromJson(json)).toList();

  Future<List<Review>> _allReviews() => networkFirst(
        remote: () async => ApiClient.handleResponse(await ApiClient.get('/reviews')),
        save: (json) => _local.saveList(json),
        load: () => _local.loadList(),
        parse: _parseList,
      );

  @override
  Future<List<Review>> getReviews({
    String? restaurantId,
    double? minRating,
    String? sortBy,
  }) async {
    List<Review> reviews = restaurantId != null
        ? await getRestaurantReviews(restaurantId)
        : await _allReviews();

    // Apply filters
    if (minRating != null) {
      reviews = reviews.where((r) => r.rating >= minRating).toList();
    }

    // Apply sorting
    if (sortBy == 'rating') {
      reviews.sort((a, b) => b.rating.compareTo(a.rating));
    } else {
      reviews.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }

    return reviews;
  }

  @override
  Future<Review?> getReviewById(String id) {
    return networkFirst(
      remote: () async => ApiClient.handleResponse(await ApiClient.get('/reviews/$id')),
      save: (json) => _local.saveOne(json),
      load: () => _local.loadOne(id),
      parse: (data) => data != null ? Review.fromJson(data) : null,
    );
  }

  @override
  Future<List<Review>> getRestaurantReviews(String restaurantId) {
    return networkFirst(
      remote: () async =>
          ApiClient.handleResponse(await ApiClient.get('/reviews/restaurant/$restaurantId')),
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
        orderBy: 'created_at DESC',
      ),
      parse: _parseList,
    );
  }

  @override
  Future<List<Review>> getUserReviews(String userId) {
    return networkFirst(
      remote: () async => ApiClient.handleResponse(await ApiClient.get('/reviews/user/$userId')),
      save: (json) => _local.saveList(
        json,
        scope: 'user:$userId',
        where: 'user_id = ?',
        whereArgs: [userId],
      ),
      load: () => _local.loadList(
        scope: 'user:$userId',
        where: 'user_id = ?',
        whereArgs: [userId],
        orderBy: 'created_at DESC',
      ),
      parse: _parseList,
    );
  }

  @override
  Future<Review> createReview(Review review) async {
    final body = {
      'rating': review.rating,
      'title': review.title,
      'comment': review.comment,
      'photoUrl': review.photoUrl,
      if (review.foodScore != null) 'foodRating': review.foodScore! / 2.0,
      if (review.serviceScore != null) 'serviceRating': review.serviceScore! / 2.0,
      if (review.priceScore != null) 'priceRating': review.priceScore! / 2.0,
      if (review.ambianceScore != null) 'ambianceRating': review.ambianceScore! / 2.0,
    };

    final response = await ApiClient.post(
      '/reviews/restaurant/${review.restaurantId}',
      body,
    );

    final data = ApiClient.handleResponse(response);
    final created = Review.fromJson(data);
    await updateCacheSafely(() => _local.saveOne(data)); // INSERT local
    return created;
  }

  @override
  Future<Review> updateReview(String id, Review review) async {
    final body = {
      'rating': review.rating,
      'title': review.title,
      'comment': review.comment,
      'photoUrl': review.photoUrl,
      if (review.foodScore != null) 'foodRating': review.foodScore! / 2.0,
      if (review.serviceScore != null) 'serviceRating': review.serviceScore! / 2.0,
      if (review.priceScore != null) 'priceRating': review.priceScore! / 2.0,
      if (review.ambianceScore != null) 'ambianceRating': review.ambianceScore! / 2.0,
    };

    final response = await ApiClient.put('/reviews/$id', body);
    final data = ApiClient.handleResponse(response);
    final updated = Review.fromJson(data);
    await updateCacheSafely(() => _local.saveOne(data)); // UPDATE local
    return updated;
  }

  @override
  Future<void> deleteReview(String id) async {
    await ApiClient.delete('/reviews/$id');
    await updateCacheSafely(() => _local.delete(id)); // DELETE local
  }

  @override
  Future<void> markHelpful(String reviewId) async {
    final response = await ApiClient.put('/reviews/$reviewId/helpful', {});
    ApiClient.handleResponse(response);
  }
}

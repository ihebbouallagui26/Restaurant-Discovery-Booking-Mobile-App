import '../../core/api/api_client.dart';
import '../../core/database/offline_cache.dart';
import '../../features/loyalty/data/loyalty_local_dao.dart';
import '../../models/loyalty.dart';
import '../interfaces/loyalty_service.dart';

class ApiLoyaltyService implements LoyaltyService {
  ApiLoyaltyService({LoyaltyLocalDao? overviewLocal, VoucherLocalDao? vouchersLocal})
      : _overviewLocal = overviewLocal ?? LoyaltyLocalDao(),
        _vouchersLocal = vouchersLocal ?? VoucherLocalDao();

  /// Cache SQLite de la gestion fidélité (tables `loyalty_cache` et `vouchers_cache`).
  final LoyaltyLocalDao _overviewLocal;
  final VoucherLocalDao _vouchersLocal;

  @override
  Future<LoyaltyOverview> getOverview() {
    return networkFirst(
      remote: () async => ApiClient.handleResponse(await ApiClient.get('/loyalty/overview')),
      save: (json) => _overviewLocal.saveDoc(LoyaltyLocalDao.overviewKey, json),
      load: () => _overviewLocal.loadDoc(LoyaltyLocalDao.overviewKey),
      parse: (data) => LoyaltyOverview.fromJson(data as Map<String, dynamic>),
    );
  }

  @override
  Future<GamePlayResult> playGame(GameType type, String restaurantId) async {
    final response = await ApiClient.post('/games/${type.apiName}/play', {'restaurantId': restaurantId});
    return GamePlayResult.fromJson(ApiClient.handleResponse(response) as Map<String, dynamic>);
  }

  @override
  Future<Voucher> redeem(String restaurantId, String rewardType) async {
    final response = await ApiClient.post('/loyalty/redeem', {
      'restaurantId': restaurantId,
      'rewardType': rewardType,
    });
    final data = ApiClient.handleResponse(response);
    final voucher = Voucher.fromJson(data as Map<String, dynamic>);
    await updateCacheSafely(() => _vouchersLocal.saveOne(data)); // INSERT local
    return voucher;
  }

  @override
  Future<List<Voucher>> getVouchers() {
    return networkFirst(
      remote: () async => ApiClient.handleResponse(await ApiClient.get('/loyalty/vouchers')),
      save: (json) => _vouchersLocal.saveList(json),
      load: () => _vouchersLocal.loadList(orderBy: 'expires_at ASC'),
      parse: (data) => data == null
          ? <Voucher>[]
          : (data as List).map((v) => Voucher.fromJson(v as Map<String, dynamic>)).toList(),
    );
  }
}

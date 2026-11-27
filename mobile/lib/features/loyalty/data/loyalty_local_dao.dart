import '../../../core/database/json_cache_dao.dart';
import '../../../core/database/local_table.dart';

/// Gestion FIDÉLITÉ — table `loyalty_cache` (vue d'ensemble des points).
class LoyaltyLocalDao extends DocumentCacheDao {
  LoyaltyLocalDao({super.helper});

  static final LocalTable table = DocumentCacheDao.buildTable('loyalty_cache');
  static const String overviewKey = 'overview';

  @override
  LocalTable get localTable => table;
}

/// Gestion FIDÉLITÉ — table `vouchers_cache` (mes bons de réduction).
class VoucherLocalDao extends EntityCacheDao {
  VoucherLocalDao({super.helper});

  static final LocalTable table = EntityCacheDao.buildTable(
    'vouchers_cache',
    extraColumns: 'restaurant_id TEXT, code TEXT, status TEXT, expires_at TEXT',
    indexes: ['status'],
  );

  @override
  LocalTable get localTable => table;

  @override
  Map<String, Object?> extractColumns(Map<String, dynamic> json) => {
        'restaurant_id': sqlText(json['restaurantId']),
        'code': sqlText(json['code']),
        'status': sqlText(json['status']),
        'expires_at': sqlText(json['expiresAt']),
      };
}

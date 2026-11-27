import 'package:flutter/foundation.dart';

import '../api/api_client.dart';

/// État "hors-ligne" global de l'application, affiché par [OfflineBanner].
class OfflineStatus extends ChangeNotifier {
  OfflineStatus._();
  static final OfflineStatus instance = OfflineStatus._();

  bool _offline = false;
  DateTime? _lastAttempt;

  /// Vrai quand au moins une donnée affichée vient de SQLite faute de réseau.
  bool get isOffline => _offline;

  void markOnline() {
    if (!_offline) return;
    _offline = false;
    notifyListeners();
  }

  void markOffline() {
    _lastAttempt = DateTime.now();
    if (_offline) return;
    _offline = true;
    notifyListeners();
  }

  DateTime? get lastOfflineAt => _lastAttempt;

  @visibleForTesting
  void reset() {
    _offline = false;
    _lastAttempt = null;
  }
}

/// Stratégie "network-first, fallback SQLite" utilisée par TOUTES les gestions :
///
/// 1. On appelle l'API ([remote]) : les données sont toujours fraîches en ligne.
/// 2. Succès -> on enregistre la réponse dans SQLite ([save]) puis on la renvoie.
/// 3. Échec réseau / serveur (pas de connexion, timeout, 5xx) -> on relit
///    SQLite ([load]). S'il n'y a rien en cache, l'erreur d'origine remonte.
///
/// Les erreurs "métier" (400, 404...) et de session (401/403) ne passent PAS
/// par le cache : elles remontent telles quelles, comme avant.
/// Une panne de SQLite ne bloque jamais l'appel réseau.
Future<T> networkFirst<T>({
  required Future<dynamic> Function() remote,
  required Future<void> Function(dynamic json) save,
  required Future<dynamic> Function() load,
  required T Function(dynamic json) parse,
}) async {
  dynamic json;
  try {
    json = await remote();
  } on UnauthorizedException {
    rethrow;
  } on ApiException catch (e) {
    if (!e.isConnectivityError) rethrow;
    dynamic cached;
    try {
      cached = await load();
    } catch (dbError) {
      debugPrint('Lecture SQLite impossible : $dbError');
    }
    if (cached == null) rethrow;
    OfflineStatus.instance.markOffline();
    return parse(cached);
  }

  OfflineStatus.instance.markOnline();
  try {
    await save(json);
  } catch (dbError) {
    debugPrint('Écriture SQLite impossible : $dbError');
  }
  return parse(json);
}

/// Met à jour le cache après une action réussie (création, suppression...)
/// sans jamais faire échouer l'action si SQLite pose problème.
Future<void> updateCacheSafely(Future<void> Function() write) async {
  try {
    await write();
  } catch (dbError) {
    debugPrint('Mise à jour SQLite impossible : $dbError');
  }
}

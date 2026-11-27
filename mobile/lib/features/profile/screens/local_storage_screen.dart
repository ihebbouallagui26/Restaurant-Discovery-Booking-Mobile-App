import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/database/database_helper.dart';
import '../../../core/database/database_schema.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/data/session_local_dao.dart';

/// Écran de démonstration SQFlite : montre, pour chaque gestion, sa table
/// dans la base commune `hangout_local.db`, son nombre de lignes et la date
/// de dernière mise à jour.
class LocalStorageScreen extends StatefulWidget {
  const LocalStorageScreen({super.key});

  @override
  State<LocalStorageScreen> createState() => _LocalStorageScreenState();
}

class _LocalStorageScreenState extends State<LocalStorageScreen> {
  static const Map<String, String> _labels = {
    'sync_meta': 'Commun — synchronisations',
    'session_cache': 'Authentification — session',
    'restaurants_cache': 'Restaurants',
    'menu_items_cache': 'Restaurants — menus',
    'events_cache': 'Événements',
    'reservations_cache': 'Réservations',
    'reviews_cache': 'Avis',
    'loyalty_cache': 'Fidélité — points',
    'vouchers_cache': 'Fidélité — bons',
    'hangouts_cache': 'Hang Out',
    'recommendations_cache': 'Recommandations',
    'notifications_cache': 'Notifications',
    'owner_cache': 'Console propriétaire',
    'admin_cache': 'Console admin',
  };

  Map<String, int> _counts = {};
  Map<String, DateTime> _updated = {};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final helper = DatabaseHelper.instance;
      final counts = await helper.tableCounts();
      final updated = await helper.lastCachedAt();
      if (!mounted) return;
      setState(() {
        _counts = counts;
        _updated = updated;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Base locale indisponible : $e';
        _loading = false;
      });
    }
  }

  Future<void> _clear() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Vider le cache local ?'),
        content: const Text(
          'Les données enregistrées sur le téléphone seront supprimées. '
          'Elles seront rechargées depuis le serveur au prochain affichage.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Vider', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      // On garde la session pour ne pas déconnecter l'utilisateur.
      await DatabaseHelper.instance.clearAllData(keep: {SessionLocalDao.table.name});
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur : $e')));
      }
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final total = _counts.values.fold<int>(0, (a, b) => a + b);
    final dateFormat = DateFormat('dd/MM/yyyy HH:mm');

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Stockage local (SQLite)'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loading ? null : _load),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_error!, textAlign: TextAlign.center),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.storage, color: AppColors.accent, size: 32),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    DatabaseSchema.databaseName,
                                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${_counts.length} tables · $total lignes · '
                                    'version ${DatabaseSchema.version}',
                                    style: const TextStyle(color: AppColors.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          children: [
                            for (final entry in _counts.entries)
                              ListTile(
                                dense: true,
                                leading: const Icon(Icons.table_chart_outlined, color: AppColors.accent),
                                title: Text(_labels[entry.key] ?? entry.key),
                                subtitle: Text(
                                  _updated[entry.key] != null
                                      ? '${entry.key} · mis à jour le ${dateFormat.format(_updated[entry.key]!)}'
                                      : entry.key,
                                ),
                                trailing: Text(
                                  '${entry.value}',
                                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        onPressed: _clear,
                        icon: const Icon(Icons.delete_outline, color: AppColors.error),
                        label: const Text('Vider le cache local', style: TextStyle(color: AppColors.error)),
                      ),
                    ],
                  ),
                ),
    );
  }
}

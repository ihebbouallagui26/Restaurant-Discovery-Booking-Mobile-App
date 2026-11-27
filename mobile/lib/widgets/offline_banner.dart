import 'package:flutter/material.dart';

import '../core/database/offline_cache.dart';
import '../core/theme/app_colors.dart';

/// Bandeau affiché en bas de l'écran quand des données viennent de SQLite
/// parce que le serveur est injoignable. Il disparaît dès que le réseau revient.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: OfflineStatus.instance,
      builder: (context, _) {
        final offline = OfflineStatus.instance.isOffline;
        return Column(
          children: [
            Expanded(child: child),
            if (offline)
              const Material(
                color: AppColors.warning,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(
                      children: [
                        Icon(Icons.cloud_off, size: 18, color: AppColors.primary),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Hors-ligne : affichage des données enregistrées sur le téléphone',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

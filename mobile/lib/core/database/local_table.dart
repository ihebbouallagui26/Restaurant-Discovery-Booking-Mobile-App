/// Description d'une table SQLite locale.
///
/// Chaque gestion (événements, restaurants, réservations...) déclare SA table
/// avec cette classe, puis l'ajoute dans [DatabaseSchema.tables].
class LocalTable {
  /// Nom de la table. Préfixer par la gestion pour éviter les collisions
  /// entre membres (ex: `events_cache`, `restaurant_favorites`).
  final String name;

  /// Définition des colonnes, SANS le `CREATE TABLE` autour.
  /// Exemple : `id TEXT PRIMARY KEY, title TEXT NOT NULL, cached_at INTEGER`
  final String columns;

  /// Index optionnels : chaque entrée est le contenu de `ON <table>(...)`.
  /// Exemple : `['restaurant_id', 'event_date']`
  final List<String> indexes;

  const LocalTable({
    required this.name,
    required this.columns,
    this.indexes = const [],
  });

  /// Instructions SQL idempotentes (IF NOT EXISTS) : on peut les rejouer
  /// sans risque à chaque ouverture de la base.
  List<String> get createStatements => [
        'CREATE TABLE IF NOT EXISTS $name ($columns)',
        for (final cols in indexes)
          'CREATE INDEX IF NOT EXISTS '
              'idx_${name}_${cols.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')} '
              'ON $name ($cols)',
      ];
}

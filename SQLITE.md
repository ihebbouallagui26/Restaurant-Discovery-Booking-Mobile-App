# SQLite (SQFlite) dans HangOut

Ce document explique **pourquoi** nous utilisons SQLite, **pourquoi une seule base commune** à toutes les gestions plutôt qu'une base par gestion, et **comment / où** nous l'avons construite.

---

## 1. Pourquoi SQLite ?

HangOut a deux bases de données, à deux endroits, avec deux rôles différents :

| | MongoDB (serveur) | SQLite (téléphone) |
|---|---|---|
| Où | Dans le cloud, derrière le backend Spring Boot | Dans un fichier `hangout_local.db` sur l'appareil |
| Qui y accède | Le backend uniquement | L'app Flutter, directement, sans réseau |
| Rôle | Les données **officielles**, partagées entre clients, propriétaires et admins | Une **copie locale** des données déjà consultées |
| Package | — | `sqflite` (Android / iOS) + `sqflite_common_ffi_web` (navigateur) |

Nous l'avons ajouté pour quatre raisons :

1. **Mode hors-ligne.** Sans réseau (métro, mauvaise 4G, serveur en panne), l'utilisateur voit quand même ses réservations, ses bons de fidélité, les restaurants, les événements… au lieu d'un écran d'erreur. Un bandeau orange « Hors-ligne » indique que les données viennent du téléphone.
2. **Session conservée.** Le profil de l'utilisateur connecté est gardé localement : l'app se rouvre sans réseau, sans redemander la connexion.
3. **Une vraie base SQL, pas du clé/valeur.** `shared_preferences` ne garde que le jeton JWT. SQLite nous donne des tables, des index, des requêtes `WHERE` / `ORDER BY` et des transactions (par exemple : afficher hors-ligne les avis d'**un** restaurant avec `WHERE restaurant_id = ?`).
4. **Persistance locale.** C'est la notion du module Flutter évaluée par le critère SQFlite (/4 pour chaque membre).

### Pourquoi « réseau d'abord » et pas « cache d'abord » ?

L'app est multi-utilisateurs : une place d'événement, le statut d'une réservation ou des points de fidélité changent à cause des **autres** utilisateurs. Nous voulons donc toujours la donnée fraîche quand le réseau est là. SQLite ne sert que de **secours**. En ligne, l'app se comporte exactement comme avant.

---

## 2. Pourquoi UNE base commune plutôt qu'une base par gestion ?

Nous avons **un seul fichier** `hangout_local.db`, avec **une table par gestion**. Chaque gestion ne lit et n'écrit que dans sa propre table.

| Problème si chaque gestion ouvrait sa propre base | Ce que fait la base commune |
|---|---|
| Une dizaine de fichiers `.db` et autant de connexions ouvertes en même temps : plus de mémoire, risque de verrou (`database is locked`) | **Une seule connexion**, partagée (singleton `DatabaseHelper`). Si plusieurs écrans la demandent en même temps au démarrage, ils attendent la même ouverture. |
| Le même code (ouverture, versions, migrations) copié dans chaque gestion, écrit chaque fois différemment | Ouverture, versions et migrations écrites **une seule fois** dans `DatabaseHelper`. Le CRUD est écrit une fois dans `BaseLocalDao`. |
| À la déconnexion, il faudrait penser à vider chaque base (sinon le compte suivant voit les données du précédent) | **Un seul appel** `clearAllData()` vide toutes les tables dans une transaction |
| Impossible de faire une transaction entre deux gestions | Une gestion peut mettre à jour la table d'une autre. Exemple réel : quand l'**admin** supprime un restaurant, la table `restaurants_cache` de la gestion **restaurants** est mise à jour tout de suite. |
| Conflits de noms ou de versions quand les membres fusionnent leur code | Un **registre unique** des tables (`DatabaseSchema.tables`) : un nom en double provoque une erreur claire. Une table ajoutée par un membre est créée automatiquement, même sur un téléphone où l'app était déjà installée. |

**Et l'indépendance des membres ?** Elle est garantie au niveau des tables : chaque gestion a sa table, son fichier DAO dans son propre dossier, et le service qu'elle possède déjà. Vider ou modifier une table ne touche jamais les autres (c'est vérifié par les tests).

---

## 3. Comment ça fonctionne

### Le circuit d'une donnée

```
 Écran ──► Provider ──► Service API (ex: ApiEventService)
                              │
                              ▼
                       networkFirst(...)
                 ┌────────────┴─────────────┐
           API répond                  pas de réseau / timeout / erreur 5xx
                 │                             │
     1. enregistre le JSON dans       relit la table SQLite de la gestion
        la table SQLite de la                 │
        gestion                     ┌─────────┴─────────┐
     2. renvoie les données      données trouvées    rien en cache
        fraîches                    │                   │
                             renvoie les données    l'erreur d'origine
                             + bandeau "Hors-ligne"  remonte (comme avant)
```

Les **providers et les écrans n'ont pas changé** : toute la logique est dans la couche service. C'est le même principe que l'architecture déjà en place (interfaces `services/interfaces/` + implémentations `services/api/`).

### Règles de sécurité

| Situation | Comportement |
|---|---|
| Pas de réseau, timeout, serveur en panne (5xx) | Repli sur SQLite |
| 401 / 403 (session expirée) | **Jamais** de repli : l'erreur remonte, l'utilisateur est renvoyé au login |
| 400 / 404 (erreur métier) | **Jamais** de repli : l'erreur remonte telle quelle |
| Hors-ligne et rien en cache | L'erreur remonte (on n'affiche pas une fausse liste vide) |
| SQLite tombe en panne | L'app **en ligne** continue normalement (toutes les écritures SQLite sont protégées) |
| Déconnexion | Toutes les tables sont vidées |
| Retour du réseau | Le bandeau « Hors-ligne » disparaît au prochain chargement réussi |

### Pourquoi stocker le JSON complet (`payload`) ?

La plupart des modèles (`Event`, `Reservation`, `HangOut`…) ont un `fromJson()` mais pas de `toJson()`. En gardant **exactement** la réponse de l'API, nous relisons les données avec le même `Model.fromJson()` qu'en ligne : aucun champ perdu, aucune différence entre en ligne et hors-ligne. Les colonnes métier (`restaurant_id`, `status`, `rating`, `event_date`…) sont extraites **en plus**, pour filtrer et trier en SQL.

### Deux types de tables

| Type | Classe | Utilisé pour | Colonnes |
|---|---|---|---|
| **Entités** : une ligne par objet | `EntityCacheDao` | listes d'objets avec un id (événements, avis, réservations…) | `id` PK + colonnes métier + `payload` + `cached_at` |
| **Documents** : une ligne par écran | `DocumentCacheDao` | objets uniques ou tableaux de bord (points de fidélité, stats owner/admin…) | `cache_key` PK + `payload` + `cached_at` |

---

## 4. Où se trouve le code

### Le socle commun : `mobile/lib/core/database/`

| Fichier | Rôle |
|---|---|
| [`database_helper.dart`](mobile/lib/core/database/database_helper.dart) | **Point d'accès unique** à la base. Ouvre `hangout_local.db` une seule fois, crée les tables, gère les versions et les migrations, et choisit le moteur (mobile ou web). Fournit aussi `clearAllData()`, `tableCounts()` et `markSynced()` / `lastSyncedAt()`. |
| [`database_schema.dart`](mobile/lib/core/database/database_schema.dart) | **Registre des tables** : une ligne par gestion. Contient aussi le nom du fichier, la version et les migrations. |
| [`local_table.dart`](mobile/lib/core/database/local_table.dart) | Décrit une table (nom, colonnes, index) et génère le `CREATE TABLE IF NOT EXISTS`. |
| [`base_local_dao.dart`](mobile/lib/core/database/base_local_dao.dart) | **CRUD générique** : `upsert`, `upsertAll`, `getAll`, `getById`, `update`, `delete`, `count`, `clear`, `replaceAll`, `replaceWhere` (avec transactions). |
| [`json_cache_dao.dart`](mobile/lib/core/database/json_cache_dao.dart) | `EntityCacheDao` et `DocumentCacheDao`, construits sur `BaseLocalDao`. |
| [`offline_cache.dart`](mobile/lib/core/database/offline_cache.dart) | La stratégie `networkFirst()` (réseau d'abord, SQLite en secours) et l'état `OfflineStatus`. |

### Une table par gestion

| Gestion | Table(s) | DAO | Branché dans | Opérations SQLite |
|---|---|---|---|---|
| Commun | `sync_meta` | `DatabaseHelper` | — | date de dernière synchronisation de chaque liste |
| Authentification | `session_cache` | [`features/auth/data/session_local_dao.dart`](mobile/lib/features/auth/data/session_local_dao.dart) | `api_auth_service.dart` | enregistré au login et à l'inscription ; relu à l'ouverture hors-ligne |
| Restaurants | `restaurants_cache`, `menu_items_cache` | [`features/restaurants/data/`](mobile/lib/features/restaurants/data/) | `api_restaurant_service.dart`, `api_menu_item_service.dart` | liste, détail, recherche, menu d'un restaurant (`WHERE restaurant_id`) |
| Événements | `events_cache` | [`features/events/data/event_local_dao.dart`](mobile/lib/features/events/data/event_local_dao.dart) | `api_event_service.dart` | liste (`ORDER BY event_date`), détail, événements d'un restaurant |
| Réservations | `reservations_cache` | [`features/reservations/data/reservation_local_dao.dart`](mobile/lib/features/reservations/data/reservation_local_dao.dart) | `api_reservation_service.dart` | liste ; **INSERT** à la création ; **DELETE** à l'annulation |
| Avis | `reviews_cache` | [`features/reviews/data/review_local_dao.dart`](mobile/lib/features/reviews/data/review_local_dao.dart) | `api_review_service.dart` | par restaurant, par utilisateur ; INSERT / UPDATE / DELETE |
| Fidélité | `loyalty_cache`, `vouchers_cache` | [`features/loyalty/data/loyalty_local_dao.dart`](mobile/lib/features/loyalty/data/loyalty_local_dao.dart) | `api_loyalty_service.dart` | points ; bons (INSERT quand un bon est obtenu) |
| Hang Out | `hangouts_cache` | [`features/hangout/data/hangout_local_dao.dart`](mobile/lib/features/hangout/data/hangout_local_dao.dart) | `api_hangout_service.dart` | liste ; INSERT / UPDATE (création, demande pour rejoindre, point de rendez-vous) |
| Recommandations | `recommendations_cache` | [`features/recommendations/data/recommendation_local_dao.dart`](mobile/lib/features/recommendations/data/recommendation_local_dao.dart) | `api_recommendation_service.dart` | dernière recommandation |
| Profil (notifications) | `notifications_cache` | [`features/profile/data/notification_local_dao.dart`](mobile/lib/features/profile/data/notification_local_dao.dart) | `api_profile_service.dart` | liste ; **UPDATE** `is_read` quand une notification est lue |
| Propriétaire | `owner_cache` | [`features/owner/data/owner_local_dao.dart`](mobile/lib/features/owner/data/owner_local_dao.dart) | `api_owner_service.dart` | restaurant, menu, réservations, événements, avis, stats ; mis à jour après chaque modification |
| Admin | `admin_cache` (+ `restaurants_cache`) | [`features/admin/data/admin_local_dao.dart`](mobile/lib/features/admin/data/admin_local_dao.dart) | `api_admin_service.dart` | utilisateurs, avis, réservations, stats, demandes owner ; met aussi à jour la table restaurants |

La caisse du propriétaire (scan de QR code, validation d'un bon) reste **volontairement en ligne uniquement** : un bon ne doit être validé qu'une fois, avec la donnée du serveur.

### Les autres fichiers modifiés

| Fichier | Changement |
|---|---|
| [`mobile/pubspec.yaml`](mobile/pubspec.yaml) | `sqflite`, `path`, `sqflite_common_ffi_web` ; `sqflite_common_ffi` pour les tests |
| [`mobile/lib/main.dart`](mobile/lib/main.dart) | ouvre la base au démarrage ; ajoute le bandeau hors-ligne à toute l'app |
| [`mobile/lib/core/api/api_client.dart`](mobile/lib/core/api/api_client.dart) | `ApiException` garde le code HTTP (pour distinguer « pas de réseau » d'une erreur métier) |
| [`mobile/lib/features/auth/providers/auth_provider.dart`](mobile/lib/features/auth/providers/auth_provider.dart) | `logout()` vide toutes les tables |
| [`mobile/lib/widgets/offline_banner.dart`](mobile/lib/widgets/offline_banner.dart) | bandeau orange « Hors-ligne » |
| [`mobile/lib/features/profile/screens/local_storage_screen.dart`](mobile/lib/features/profile/screens/local_storage_screen.dart) | écran **Stockage local (SQLite)** : chaque table, son nombre de lignes, sa dernière mise à jour, et un bouton pour vider le cache |
| Écrans profil client, propriétaire et admin | entrée de menu vers cet écran |
| `mobile/web/sqlite3.wasm`, `mobile/web/sqflite_sw.js` | moteur SQLite pour la version navigateur (générés par `dart run sqflite_common_ffi_web:setup`) |

---

## 5. Ajouter ou modifier une table

**Nouvelle table** (aucune version à changer) :

1. Créer `lib/features/<gestion>/data/<x>_local_dao.dart` qui étend `EntityCacheDao` (liste d'objets) ou `DocumentCacheDao` (objet unique).
2. Ajouter `XLocalDao.table` dans `DatabaseSchema.tables`.
3. Dans le service, entourer l'appel GET avec `networkFirst(remote:, save:, load:, parse:)`.

**Modifier une table existante** (ajouter une colonne…) : passer `DatabaseSchema.version` à 2 et ajouter l'étape dans `migrations` :

```dart
static const int version = 2;
static const Map<int, List<String>> migrations = {
  2: ['ALTER TABLE events_cache ADD COLUMN price REAL'],
};
```

---

## 6. Vérifier et démontrer

### Les tests (31 au total, tous verts)

```bash
cd mobile
flutter test
```

- `test/core/database_helper_test.dart` : connexion unique, isolation entre gestions, écritures simultanées, transactions tout ou rien, persistance après réouverture, ajout de table sans perte de données, détection des doublons.
- `test/core/offline_gestions_test.dart` : pour **chaque gestion**, un faux serveur en ligne puis coupé puis en panne (500) doit donner les mêmes données ; plus les règles 401, 404, « rien en cache », déconnexion et panne SQLite.

### La démo en direct

1. Se connecter, parcourir restaurants, événements, réservations, fidélité, hang outs, notifications.
2. **Profil → Stockage local (SQLite)** : chaque table affiche son nombre de lignes et l'heure de mise à jour.
3. Arrêter le backend (ou couper le Wi-Fi du téléphone ou de l'émulateur).
4. Rouvrir les écrans : les données s'affichent toujours, avec le bandeau orange « Hors-ligne ».
5. Fermer puis relancer l'app sans réseau : la session se rouvre grâce à `session_cache`.
6. Relancer le backend : au prochain chargement, le bandeau disparaît et les données se rafraîchissent.

> Sur Android et iOS, `sqflite` utilise le SQLite natif. Dans Chrome, `sqflite_common_ffi_web` utilise SQLite compilé en WebAssembly, et la base est stockée dans le navigateur.

---

## 7. Questions probables du jury

**Q : Pourquoi pas seulement `shared_preferences` ?**
R : C'est du clé/valeur, sans tables, sans requêtes et sans transactions. Nous l'utilisons uniquement pour le jeton JWT. Pour des listes que l'on filtre (`WHERE restaurant_id = ?`) et que l'on trie (`ORDER BY event_date`), il faut une base SQL.

**Q : Que se passe-t-il si les données locales sont périmées ?**
R : En ligne, elles ne sont jamais affichées : l'API passe toujours en premier, puis le cache est remplacé. Hors-ligne, le bandeau prévient l'utilisateur que ce sont les dernières données enregistrées.

**Q : Pourquoi `replaceWhere` dans une transaction ?**
R : Le rafraîchissement d'une liste fait `DELETE` + `INSERT`. Dans une transaction, si une insertion échoue, l'ancien cache est conservé : on n'obtient jamais un cache à moitié vide.

**Q : Comment éviter que l'utilisateur suivant voie les données du précédent ?**
R : `AuthProvider.logout()` appelle `DatabaseHelper.clearAllData()`, qui vide toutes les tables dans une transaction.

**Q : Comment deux membres ajoutent-ils leurs tables sans conflit ?**
R : Chacun ajoute une ligne dans `DatabaseSchema.tables`. Les tables sont créées avec `CREATE TABLE IF NOT EXISTS` à chaque ouverture, donc une nouvelle table apparaît même sur un téléphone déjà installé. Un nom en double déclenche une erreur explicite.

**Q : Pourquoi une erreur 401 n'utilise-t-elle pas le cache ?**
R : Une session expirée ou révoquée ne doit pas donner accès aux données. L'erreur remonte et l'utilisateur doit se reconnecter.

# Soutenance – Gestion des Événements (Flutter)

---

## Carte des fichiers – Paths, rôles et relations

### Fichiers du module Événements

```
mobile/
├── lib/
│   ├── main.dart
│   │
│   ├── core/
│   │   ├── api/
│   │   │   └── api_client.dart
│   │   ├── navigation/
│   │   │   └── app_router.dart
│   │   ├── config/
│   │   │   └── app_config.dart
│   │   └── theme/
│   │       └── app_colors.dart
│   │
│   ├── models/
│   │   ├── event.dart
│   │   ├── owner_event.dart
│   │   └── weather.dart
│   │
│   ├── services/
│   │   ├── interfaces/
│   │   │   └── event_service.dart
│   │   └── api/
│   │       └── api_event_service.dart
│   │
│   ├── features/
│   │   ├── events/
│   │   │   ├── providers/
│   │   │   │   └── event_provider.dart
│   │   │   └── screens/
│   │   │       ├── events_screen.dart
│   │   │       ├── event_details_screen.dart
│   │   │       └── event_registration_screen.dart
│   │   │
│   │   ├── owner/
│   │   │   ├── providers/
│   │   │   │   └── owner_provider.dart
│   │   │   └── screens/
│   │   │       ├── owner_events_screen.dart
│   │   │       └── owner_event_form_screen.dart
│   │   │
│   │   └── admin/
│   │       ├── providers/
│   │       │   └── admin_provider.dart
│   │       └── screens/
│   │           ├── admin_main_screen.dart
│   │           └── admin_events_screen.dart
│   │
│   └── widgets/
│       ├── event_widgets.dart
│       └── event_weather_card.dart
```

---

### Description de chaque fichier

| Path complet | Rôle |
|---|---|
| `mobile/lib/main.dart` | Point d'entrée de l'app. Enregistre tous les Providers via `MultiProvider`. Initialise `ApiClient` (charge le token JWT sauvegardé). Lance `MaterialApp` avec `AppRouter`. |
| `mobile/lib/core/api/api_client.dart` | Client HTTP statique. Gère le token JWT en mémoire + `SharedPreferences`. Expose les méthodes `get`, `post`, `put`, `delete`. Ajoute automatiquement le header `Authorization: Bearer <token>` à chaque requête. |
| `mobile/lib/core/navigation/app_router.dart` | Contient toutes les constantes de routes (ex. `/event-details`) et la méthode `onGenerateRoute` qui instancie le bon écran. Route les rôles vers leur shell (`main`, `owner-main`, `admin-main`). |
| `mobile/lib/core/config/app_config.dart` | Contient l'URL de base de l'API (`API_BASE_URL`), lue depuis `--dart-define` au lancement. Valeur par défaut : `http://localhost:8080/api` (web) ou `http://10.0.2.2:8080/api` (Android). |
| `mobile/lib/core/theme/app_colors.dart` | Palette de couleurs de l'app. Toutes les couleurs utilisées dans les widgets events (`AppColors.primary`, `AppColors.accent`, `AppColors.success`, `AppColors.error`, etc.) viennent de ce fichier. |
| `mobile/lib/models/event.dart` | Modèle de données `Event` pour le CLIENT et l'ADMIN. Mappé depuis le JSON de `GET /api/events`. Contient les propriétés calculées `spotsLeft`, `isFull`, `isPast`. Méthode `copyWith` pour créer une copie modifiée. |
| `mobile/lib/models/owner_event.dart` | Modèle `OwnerEvent` pour le OWNER. Identique à `Event` en structure mais possède `toJson()` pour sérialiser les requêtes `POST/PUT /api/owner/events`. |
| `mobile/lib/models/weather.dart` | Modèle `Weather`. Contient `available` (bool), `temperature`, `tempMin`, `tempMax`, `windSpeed`, `precipitationProbability`, `condition`, `icon`. Mappé depuis le JSON de `GET /api/events/{id}/weather`. |
| `mobile/lib/services/interfaces/event_service.dart` | Interface abstraite (contrat) du service événements. Déclare les méthodes sans les implémenter : `getEvents()`, `getEventById()`, `getEventsByRestaurant()`, `registerForEvent()`. Permet de changer l'implémentation sans toucher le reste du code. |
| `mobile/lib/services/api/api_event_service.dart` | Implémentation concrète de `EventService`. Fait les vrais appels HTTP via `ApiClient`. Contient aussi `getEventWeather()` (appel à l'API météo via le backend). |
| `mobile/lib/features/events/providers/event_provider.dart` | Provider CLIENT. Gère la liste des événements, les filtres actifs, le chargement et l'inscription. Expose `filteredEvents` (liste filtrée + triée). Utilise `ChangeNotifier` pour notifier les widgets. |
| `mobile/lib/features/events/screens/events_screen.dart` | Écran liste des événements (onglet "Events" du CLIENT). Affiche `EventFilterPanel` + `EventCardGrid`. Écoute `EventProvider`. Pull-to-refresh. |
| `mobile/lib/features/events/screens/event_details_screen.dart` | Écran détail d'un événement. Reçoit un `Event` via les arguments de navigation. Lance `getEventWeather()` au démarrage. Gère les états du bouton d'inscription. |
| `mobile/lib/features/events/screens/event_registration_screen.dart` | Formulaire d'inscription. Reçoit un `Event`. Appelle `EventProvider.register()`. Retourne le nombre de personnes au screen précédent via `Navigator.pop(people)`. |
| `mobile/lib/features/owner/providers/owner_provider.dart` | Provider OWNER. Gère l'état de tous les onglets owner (restaurant, menu, réservations, événements, avis, stats). Section events : `loadEvents()`, `addEvent()`, `editEvent()`, `removeEvent()`. |
| `mobile/lib/features/owner/screens/owner_events_screen.dart` | Écran liste des événements de l'OWNER. Filtre par défaut `any` (tous y compris passés). Boutons Edit/Delete sur chaque carte. FAB "New event". |
| `mobile/lib/features/owner/screens/owner_event_form_screen.dart` | Formulaire création/modification d'un événement. Chips de catégories, date picker, time picker, création de type libre. Détecte le mode création ou édition selon si `event` est null. |
| `mobile/lib/features/admin/providers/admin_provider.dart` | Provider ADMIN. Section events : `loadAdminEvents()` (charge events + owners en parallèle), `deleteAdminEvent()`, `ownerNameForRestaurant()`. |
| `mobile/lib/features/admin/screens/admin_main_screen.dart` | Shell ADMIN avec `NavigationBar`. Contient la liste des écrans et destinations. L'onglet "Events" (index 4) y a été ajouté avec `Icons.event`. |
| `mobile/lib/features/admin/screens/admin_events_screen.dart` | Écran supervision des événements pour l'ADMIN. Recherche, filtre par propriétaire, suppression avec confirmation. |
| `mobile/lib/widgets/event_widgets.dart` | Tous les widgets et classes partagés par les 3 rôles : `EventCard`, `EventCardGrid`, `EventFilterPanel`, `EventFilters`, `EventDateFilter`, `EventCategoryOption`, `EventEmptyState`, `matchesDateFilter`. |
| `mobile/lib/widgets/event_weather_card.dart` | Widget `EventWeatherCard`. Utilise `FutureBuilder<Weather>` pour afficher la météo ou un message d'indisponibilité. |

---

### Relations entre les fichiers

```
main.dart
  └── enregistre EventProvider(ApiEventService())
        │
        ├── EventProvider  ←  event_provider.dart
        │     └── utilise EventService (interface)
        │           └── implémenté par ApiEventService  ←  api_event_service.dart
        │                 └── appelle ApiClient  ←  api_client.dart
        │                       └── lit API_BASE_URL  ←  app_config.dart
        │
        ├── EventsScreen  ←  events_screen.dart
        │     ├── écoute EventProvider (context.watch)
        │     ├── affiche EventFilterPanel  ←  event_widgets.dart
        │     ├── affiche EventCardGrid  ←  event_widgets.dart
        │     └── navigue vers EventDetailsScreen via AppRouter  ←  app_router.dart
        │           └── EventDetailsScreen  ←  event_details_screen.dart
        │                 ├── lit Event (modèle)  ←  models/event.dart
        │                 ├── appelle ApiEventService.getEventWeather()
        │                 ├── affiche EventWeatherCard  ←  event_weather_card.dart
        │                 │     └── utilise Weather (modèle)  ←  models/weather.dart
        │                 └── navigue vers EventRegistrationScreen
        │                       └── EventRegistrationScreen  ←  event_registration_screen.dart
        │                             └── appelle EventProvider.register()
        │
        ├── OwnerProvider  ←  owner_provider.dart
        │     └── section events : addEvent/editEvent/removeEvent → ApiOwnerService
        │
        ├── OwnerEventsScreen  ←  owner_events_screen.dart
        │     ├── écoute OwnerProvider
        │     ├── utilise EventFilterPanel  ←  event_widgets.dart
        │     └── navigue vers OwnerEventFormScreen
        │           └── OwnerEventFormScreen  ←  owner_event_form_screen.dart
        │                 └── lit OwnerEvent (modèle)  ←  models/owner_event.dart
        │
        └── AdminProvider  ←  admin_provider.dart
              └── section events : loadAdminEvents() / deleteAdminEvent()
                    └── AdminEventsScreen  ←  admin_events_screen.dart
                          ├── écoute AdminProvider
                          └── utilise AdminToolbar widgets  ←  widgets/admin_toolbar.dart
```

---

## 1. Interface (UI/UX) — 4 points

### Ce que j'ai réalisé

6 écrans dédiés aux événements, répartis sur 3 rôles.

**Côté CLIENT (3 écrans) :**

- `EventsScreen` (`features/events/screens/events_screen.dart`) : liste en grille responsive (1 colonne mobile, 2 tablette, 3 desktop via `LayoutBuilder`). Filtre au-dessus, grille en dessous, pull-to-refresh.

- `EventDetailsScreen` (`features/events/screens/event_details_screen.dart`) : `SliverAppBar` qui rétracte l'image. Badges catégorie + places. Météo prévue. Bouton d'action dynamique selon l'état de l'événement.

- `EventRegistrationScreen` (`features/events/screens/event_registration_screen.dart`) : carte récapitulative en gradient, champs pré-remplis depuis le profil, stepper pour le nombre de personnes, notice d'information.

**Côté OWNER (2 écrans) :**

- `OwnerEventsScreen` (`features/owner/screens/owner_events_screen.dart`) : événements passés visibles par défaut, boutons Edit/Delete sur chaque carte, FAB "New event".

- `OwnerEventFormScreen` (`features/owner/screens/owner_event_form_screen.dart`) : chips de catégories visuels, date picker + time picker natifs Flutter, création de type libre via dialog.

**Côté ADMIN (1 écran) :**

- `AdminEventsScreen` (`features/admin/screens/admin_events_screen.dart`) : liste avec miniature, titre, restaurant, propriétaire, date. Recherche + filtre par propriétaire. Suppression avec confirmation.

**Composants partagés (`mobile/lib/widgets/event_widgets.dart`) :**

- `EventCard` : bannière image avec overlay calendrier, badge catégorie, badge prix, barre de progression des places avec code couleur.
- `EventFilterPanel` : recherche texte + pills catégorie + pills date (7 options + plage personnalisée). Réutilisé sur les 3 rôles.
- `EventCardGrid` : layout responsive avec `LayoutBuilder` + `Wrap`.
- `EventEmptyState` : placeholder si liste vide ou filtre sans résultat.
- `EventWeatherCard` (`mobile/lib/widgets/event_weather_card.dart`) : `FutureBuilder<Weather>`, icône météo, température, pluie, vent.

---

## 2. Travail réalisé (Métier) — 5 points

### Flux métier complet

**Création (OWNER) :**
L'owner utilise `OwnerEventFormScreen`. Pas de champ restaurant car `OwnerProvider.addEvent()` appelle `POST /api/owner/events` avec le token JWT qui identifie automatiquement le restaurant de l'owner.

**Inscription CLIENT :**
`EventRegistrationScreen` appelle `EventProvider.register()` → `ApiEventService.registerForEvent()` → `POST /api/events/{id}/register`. La place est réservée immédiatement (avant l'acceptation) pour éviter le double-booking. Une réservation `Pending` est créée.

**Validation OWNER :**
L'owner gère depuis `OwnerReservationsScreen` (filtre Events). Pending → Accepted → Arrived (+20 points fidélité). Si retard > 30 min : annulation automatique par scheduler backend.

**Supervision ADMIN :**
`AdminEventsScreen` charge tous les événements + les owners en parallèle. L'admin peut supprimer via `DELETE /api/admin/events/{id}`.

### Règles métier dans le frontend

- Événement passé → bouton "Event ended", inscription désactivée (`event.isPast` dans `event.dart`)
- Événement complet → bouton "Fully booked" (`event.isFull`)
- Stepper limité à `min(spotsLeft, 20)`
- Après inscription : `bookedSpots` mis à jour localement dans `EventProvider`, pas de rechargement réseau
- Owner : filtre `EventDateFilter.any` par défaut (voit les passés)
- Client : filtre `EventDateFilter.upcoming` par défaut (voit seulement l'avenir)

---

## 3. SQFlite — 4 points

> Explication complète (pourquoi SQLite, pourquoi une base commune, où est le code) : voir [`SQLITE.md`](SQLITE.md).

### Ce que j'ai réalisé sur les événements

La gestion événements a sa propre table **`events_cache`** dans la base locale commune `hangout_local.db`.

- DAO : `mobile/lib/features/events/data/event_local_dao.dart` (`EventLocalDao`)
- Branché dans : `mobile/lib/services/api/api_event_service.dart`
- Stratégie : **réseau d'abord, SQLite en secours**. Chaque liste reçue de l'API est enregistrée ; sans réseau, l'app relit SQLite et affiche le bandeau « Hors-ligne ».

```sql
CREATE TABLE IF NOT EXISTS events_cache (
  id TEXT PRIMARY KEY,
  restaurant_id TEXT,
  title TEXT,
  category TEXT,
  event_date TEXT,
  available_spots INTEGER,
  booked_spots INTEGER,
  payload TEXT NOT NULL,      -- JSON complet renvoyé par l'API
  cached_at INTEGER NOT NULL  -- date d'enregistrement (ms)
);
CREATE INDEX IF NOT EXISTS idx_events_cache_restaurant_id ON events_cache (restaurant_id);
CREATE INDEX IF NOT EXISTS idx_events_cache_event_date ON events_cache (event_date);
```

| Méthode du service | Opération SQLite |
|---|---|
| `getEvents()` | remplace toute la table (`DELETE` + `INSERT` dans une transaction), relit avec `ORDER BY event_date` |
| `getEventsByRestaurant(id)` | remplace seulement `WHERE restaurant_id = ?` |
| `getEventById(id)` | `INSERT OR REPLACE` d'une ligne, relit par `id` |

### Démonstration

1. Ouvrir la liste des événements (en ligne) → les événements sont enregistrés.
2. Profil → **Stockage local (SQLite)** → la ligne « Événements » affiche le nombre de lignes et l'heure.
3. Couper le backend (ou le Wi-Fi) → rouvrir les événements : ils s'affichent toujours, avec le bandeau orange « Hors-ligne ».

---

## 4. Session Q/A — 5 points

### Questions sur les événements

**Q : Comment fonctionne le système de filtres sur les événements ?**

R : Les filtres sont dans la classe immuable `EventFilters` (`event_widgets.dart`). Elle a 4 champs : `query` (texte), `categoryKey` (null = toutes), `dateFilter` (enum `EventDateFilter` à 7 valeurs), `customRange` (plage personnalisée). `EventProvider.filteredEvents` appelle `_filters.matches()` sur chaque événement. `matches()` vérifie le texte dans le titre + restaurant + description + catégorie, puis la catégorie, puis la date via `matchesDateFilter()`. Les résultats sont triés par id décroissant (les ids MongoDB encodent la date de création).

---

**Q : Comment est géré le double-booking ?**

R : La place est réservée immédiatement côté backend (`bookedSpots++`) avant que l'owner accepte. Si deux clients s'inscrivent au dernier spot simultanément, le second reçoit l'erreur "Only 1 spot is left". Si l'owner refuse, `releaseSpots()` est appelé dans `EventService.java` pour libérer la place.

---

**Q : Comment l'événement est affecté à un restaurant sans champ dans le formulaire ?**

R : Le token JWT de l'owner est envoyé automatiquement dans le header `Authorization` par `ApiClient`. Le backend lit l'`userId` depuis le token, appelle `restaurantService.getOwnRestaurant(userId)`, et injecte ce `restaurantId` dans l'événement.

---

**Q : Comment fonctionne la navigation ?**

R : Définie dans `app_router.dart`. `EventsScreen` est un onglet du nav. La route `/event-details` est déclarée comme `static const String eventDetails = '/event-details'`. `Navigator.pushNamed(context, AppRouter.eventDetails, arguments: event)` passe l'objet `Event` à `EventDetailsScreen`. `EventRegistrationScreen` est poussé directement sans route nommée. Il retourne le résultat via `Navigator.pop(people)`.

---

**Q : Quelle est la différence entre `Event` et `OwnerEvent` ?**

R : `Event` (`models/event.dart`) est en lecture seule, utilisé pour afficher. `OwnerEvent` (`models/owner_event.dart`) est utilisé pour créer/modifier, il a `toJson()` pour sérialiser le corps des requêtes `POST/PUT`. Même structure de données, endpoints différents : `Event` ← `/api/events`, `OwnerEvent` ↔ `/api/owner/events`.

---

**Q : Comment l'admin voit le nom du propriétaire si ce champ n'est pas dans le modèle Event ?**

R : `AdminProvider.loadAdminEvents()` utilise `Future.wait([get('/events'), getUsers(role: 'RESTAURANT_OWNER')])` pour charger les deux listes en parallèle. `ownerNameForRestaurant(restaurantId)` cherche dans `_owners` l'user dont `restaurantId` correspond et retourne son `name`. Jointure locale, zéro appel réseau supplémentaire.

---

### Questions sur les notions Flutter utilisées dans le projet

**Q : Qu'est-ce que `Provider` et pourquoi l'utiliser ?**

R : `Provider` est le package de gestion d'état utilisé dans ce projet (`provider: ^6.0.0` dans `pubspec.yaml`). Il permet de partager des données entre plusieurs widgets sans les passer manuellement à travers l'arbre. Dans `main.dart`, `MultiProvider` enregistre tous les providers au démarrage. Un widget appelle `context.read<EventProvider>()` pour déclencher une action ou `context.watch<EventProvider>()` pour s'abonner aux changements et se reconstruire automatiquement.

---

**Q : Quelle est la différence entre `context.read` et `context.watch` ?**

R : `context.read<T>()` accède au provider une seule fois, sans s'abonner. Utilisé dans `initState()` ou dans des callbacks (ex. `onPressed`). `context.watch<T>()` s'abonne : chaque fois que le provider appelle `notifyListeners()`, le widget se reconstruit. Dans `EventsScreen`, `context.watch<EventProvider>()` est dans `build()` pour que la liste se rafraîchisse automatiquement après un filtre ou un chargement.

---

**Q : Qu'est-ce que `ChangeNotifier` ?**

R : C'est la classe de base que les providers étendent (`class EventProvider with ChangeNotifier`). Elle expose `notifyListeners()` qui déclenche la reconstruction de tous les widgets qui écoutent ce provider. Dans `EventProvider`, après `loadEvents()`, on appelle `notifyListeners()` pour que `EventsScreen` se reconstruise avec les nouvelles données.

---

**Q : Qu'est-ce qu'un `FutureBuilder` et où l'utilisez-vous ?**

R : `FutureBuilder<T>` est un widget Flutter qui écoute un `Future` et reconstruit son contenu selon l'état : `waiting` (chargement), `done` (données prêtes), `error`. Je l'utilise dans `EventWeatherCard` (`event_weather_card.dart`) pour afficher un indicateur de chargement pendant l'appel météo, puis la carte météo ou un message d'erreur.

---

**Q : Comment fonctionne `Navigator.pop` avec une valeur de retour ?**

R : `Navigator.pop(context, value)` ferme l'écran actuel et passe `value` à l'écran précédent. Dans `EventRegistrationScreen`, `Navigator.pop(context, _people)` retourne le nombre de personnes. Dans `EventDetailsScreen`, `final people = await Navigator.push(...)` récupère cette valeur pour mettre à jour `bookedSpots` localement.

---

**Q : Qu'est-ce qu'un `StatefulWidget` et quand l'utilisez-vous ?**

R : Un `StatefulWidget` a un état interne modifiable avec `setState()`. Je l'utilise pour les écrans qui ont des données locales qui changent : `EventsScreen` (les filtres), `EventDetailsScreen` (l'état `_registered`), `EventRegistrationScreen` (le nombre de personnes, l'état `_isSending`), `OwnerEventFormScreen` (tous les champs du formulaire). Les widgets purement d'affichage comme `EventCard` sont des `StatelessWidget`.

---

**Q : Comment fonctionne `LayoutBuilder` pour le responsive dans `EventCardGrid` ?**

R : `LayoutBuilder` donne les contraintes de largeur disponibles au moment du rendu. `EventCardGrid` (`event_widgets.dart`) l'utilise pour calculer le nombre de colonnes : largeur < 700px → 1 colonne, 700–1099px → 2 colonnes, ≥ 1100px → 3 colonnes. La largeur de chaque carte est calculée dynamiquement puis passée à un `Wrap`.

---

**Q : Qu'est-ce qu'une classe immuable `const` et pourquoi `EventFilters` l'est ?**

R : `EventFilters` est déclarée avec `const` constructor et tous ses champs sont `final`. Cela signifie qu'on ne peut pas modifier un objet `EventFilters` existant. Pour "modifier" les filtres, on crée une copie via `copyWith()`. C'est le pattern immuable : plus sûr, plus prévisible, évite les bugs d'état partagé.

---

**Q : Comment `SharedPreferences` est utilisé dans le projet ?**

R : Dans `ApiClient` (`core/api/api_client.dart`). `ApiClient.init()` est appelé au démarrage dans `main()` pour charger le token JWT sauvegardé. `ApiClient.setToken(token)` le sauvegarde après connexion. `ApiClient.clearToken()` l'efface à la déconnexion. C'est la seule persistence locale du projet.

---

**Q : Qu'est-ce que `abstract class` pour `EventService` et pourquoi ?**

R : `EventService` (`services/interfaces/event_service.dart`) est une interface abstraite : elle déclare les méthodes sans les implémenter. `ApiEventService` en est l'implémentation concrète. Dans `main.dart`, on enregistre `ApiEventService` comme `EventService`. `EventProvider` reçoit une `EventService` — il ne sait pas si c'est l'API réelle ou un mock. C'est le principe de l'injection de dépendances : on peut changer l'implémentation sans toucher le Provider ou les écrans.

---

## 5. Valeur Ajoutée — 2 points

### API météo externe : Open-Meteo

**Ce que ça apporte :**
Sur `EventDetailsScreen` (`features/events/screens/event_details_screen.dart`), une section "Weather Forecast" affiche les prévisions pour la date et l'heure exacte de l'événement. Le client peut décider de s'inscrire en connaissant les conditions météo.

**Flux technique complet :**

```
EventDetailsScreen.initState()
  └── _weatherFuture = ApiEventService().getEventWeather(event.id)
        └── ApiClient.get('/events/{id}/weather')
              └── [Backend] EventController.getWeather()
                    └── WeatherService.getWeatherForEvent(event)
                          ├── restaurantRepository.findById() → adresse du restaurant
                          ├── geocode(adresse) → GET geocoding-api.open-meteo.com
                          └── GET api.open-meteo.com/v1/forecast
                                → temperature, precipitation, wind, weather_code
              └── WeatherDto → JSON → Weather.fromJson() → weather.dart
  └── EventWeatherCard(future: _weatherFuture)   ← event_weather_card.dart
        └── FutureBuilder<Weather>
              ├── waiting → CircularProgressIndicator
              ├── available=false → "Météo indisponible"
              └── available=true → température, min/max, pluie %, vent km/h
```

**Fichiers concernés :**

| Fichier | Rôle dans la météo |
|---|---|
| `features/events/screens/event_details_screen.dart` | Lance l'appel, passe le Future au widget |
| `services/api/api_event_service.dart` | Méthode `getEventWeather()`, appel `GET /events/{id}/weather` |
| `models/weather.dart` | Modèle Dart avec `fromJson()` |
| `widgets/event_weather_card.dart` | Affichage avec `FutureBuilder<Weather>` |
| `backend/.../WeatherService.java` | Géocodage + appel Open-Meteo + cache 60 min |

**Deux APIs externes appelées par le backend :**
1. `https://geocoding-api.open-meteo.com/v1/search` — convertit l'adresse du restaurant en coordonnées GPS
2. `https://api.open-meteo.com/v1/forecast` — retourne les prévisions horaires pour une date/heure/lieu

**Cache backend :** résultats mis en mémoire 60 minutes (clé = lat + lon + date + heure) pour éviter de rappeler l'API à chaque clic.

**Gestion des cas limites :**

| Cas | Message retourné |
|---|---|
| Événement dans > 16 jours | "Les prévisions sont disponibles à 16 jours maximum." |
| Événement passé | "Événement déjà passé." |
| Adresse non reconnue | Coordonnées de Bizerte utilisées par défaut |
| Erreur réseau | "Service météo momentanément indisponible." |
| `available == false` côté Flutter | Card "Météo indisponible" sans planter l'app |

# HangOut – Module Événements Flutter (côté mobile)

Ce document décrit uniquement la partie Flutter du module événements : modèles, services, providers, écrans et widgets pour les 3 rôles (CLIENT, OWNER, ADMIN).

---

## Structure des fichiers concernés

```
mobile/lib/
├── models/
│   ├── event.dart               ← modèle CLIENT (lecture publique)
│   └── owner_event.dart         ← modèle OWNER (CRUD)
│
├── services/
│   ├── interfaces/
│   │   └── event_service.dart   ← contrat abstrait
│   └── api/
│       └── api_event_service.dart ← implémentation HTTP
│
├── features/
│   ├── events/                  ← module CLIENT
│   │   ├── providers/
│   │   │   └── event_provider.dart
│   │   └── screens/
│   │       ├── events_screen.dart
│   │       ├── event_details_screen.dart
│   │       └── event_registration_screen.dart
│   │
│   ├── owner/                   ← module OWNER
│   │   ├── providers/
│   │   │   └── owner_provider.dart  (section events)
│   │   └── screens/
│   │       ├── owner_events_screen.dart
│   │       └── owner_event_form_screen.dart
│   │
│   └── admin/                   ← module ADMIN
│       ├── providers/
│       │   └── admin_provider.dart  (section events)
│       └── screens/
│           └── admin_events_screen.dart
│
└── widgets/
    └── event_widgets.dart       ← tous les widgets partagés
```

---

## 1. Modèles de données

### `Event` (models/event.dart) — utilisé par le CLIENT et l'ADMIN

Représente un événement tel que retourné par `GET /api/events`.

| Champ | Type | Description |
|-------|------|-------------|
| `id` | String | Identifiant MongoDB |
| `restaurantId` | String | ID du restaurant |
| `restaurantName` | String | Nom du restaurant (dénormalisé) |
| `restaurantImage` | String | Image du restaurant |
| `title` | String | Titre de l'événement |
| `image` | String | URL de l'image |
| `datetime` | DateTime | Date et heure (mappé depuis `eventDate` JSON) |
| `description` | String | Description |
| `category` | String | Clé de catégorie (ex. `WINE_TASTING`) |
| `price` | double | Prix par personne |
| `availableSpots` | int | Places totales |
| `bookedSpots` | int | Places réservées |

Propriétés calculées :
- `spotsLeft` → places restantes, jamais négatif
- `isFull` → vrai si `spotsLeft <= 0`
- `isPast` → vrai si la date est dépassée

---

### `OwnerEvent` (models/owner_event.dart) — utilisé par l'OWNER

Même structure qu'`Event` mais utilisé pour les appels `POST/PUT /api/owner/events`. Possède une méthode `toJson()` pour sérialiser le corps de la requête.

---

## 2. Service HTTP

### Interface (services/interfaces/event_service.dart)

```dart
abstract class EventService {
  Future<List<Event>> getEvents();
  Future<Event?> getEventById(String id);
  Future<List<Event>> getEventsByRestaurant(String restaurantId);
  Future<Reservation> registerForEvent(String eventId, {
    required String name,
    required String phone,
    required int people,
  });
}
```

### Implémentation (services/api/api_event_service.dart)

| Méthode | Appel HTTP | Description |
|---------|-----------|-------------|
| `getEvents()` | `GET /events` | Tous les événements |
| `getEventById(id)` | `GET /events/{id}` | Détail d'un événement |
| `getEventsByRestaurant(id)` | `GET /events/restaurant/{id}` | Événements d'un restaurant |
| `registerForEvent(...)` | `POST /events/{id}/register` | Inscription avec nom, téléphone, nb personnes |
| `getEventWeather(id)` | `GET /events/{id}/weather` | Météo prévue pour la date de l'événement |

Le corps de `registerForEvent` envoyé au backend :
```json
{
  "contactName": "...",
  "contactPhone": "...",
  "partySize": 2
}
```

---

## 3. Gestion d'état (Provider)

### `EventProvider` — module CLIENT

Fichier : `features/events/providers/event_provider.dart`

Gère la liste des événements, les filtres actifs et l'inscription.

| Propriété | Type | Description |
|-----------|------|-------------|
| `events` | `List<Event>` | Tous les événements chargés |
| `filteredEvents` | `List<Event>` | Événements après application des filtres, triés du plus récent |
| `filters` | `EventFilters` | Filtres actifs (recherche + catégorie + date) |
| `isLoading` | bool | Chargement en cours |
| `error` | String? | Message d'erreur |
| `customCategories` | `List<String>` | Types libres présents dans les données |

Filtre par défaut : `EventDateFilter.upcoming` (événements à venir uniquement).

Méthodes principales :
- `loadEvents()` — charge depuis l'API
- `setFilters(filters)` — applique des filtres
- `resetFilters()` — revient aux filtres par défaut
- `register(event, name, phone, people)` — inscrit le client, met à jour `bookedSpots` localement sans second appel réseau

---

### `OwnerProvider` — section events

Fichier : `features/owner/providers/owner_provider.dart`

| Propriété | Description |
|-----------|-------------|
| `events` | Liste des `OwnerEvent` du restaurant |
| `isLoadingEvents` | Chargement en cours |
| `eventsError` | Message d'erreur |

Méthodes :
- `loadEvents()` → `GET /api/owner/events`
- `addEvent(event)` → `POST /api/owner/events` puis reload
- `editEvent(id, event)` → `PUT /api/owner/events/{id}` puis reload
- `removeEvent(id)` → `DELETE /api/owner/events/{id}` puis reload

---

### `AdminProvider` — section events

Fichier : `features/admin/providers/admin_provider.dart`

| Propriété | Description |
|-----------|-------------|
| `adminEvents` | Liste de tous les `Event` de la plateforme |
| `eventOwners` | Liste des `AdminUser` de rôle OWNER (pour résoudre le nom du propriétaire) |
| `isLoadingEvents` | Chargement en cours |
| `eventsError` | Message d'erreur |

Méthodes :
- `loadAdminEvents()` — charge `GET /api/events` et `GET /api/admin/users?role=RESTAURANT_OWNER` en parallèle via `Future.wait`
- `deleteAdminEvent(id)` → `DELETE /api/admin/events/{id}`
- `ownerNameForRestaurant(restaurantId)` — résolution locale : cherche dans `eventOwners` l'user dont `restaurantId` correspond, retourne son `name` ou `null`

---

## 4. Écrans CLIENT

### `EventsScreen` — liste des événements

Fichier : `features/events/screens/events_screen.dart`

Écran principal accessible depuis la navigation cliente (onglet "Events").

- Charge les événements au démarrage via `EventProvider.loadEvents()`
- Affiche un `EventFilterPanel` (recherche + type + date)
- Grille responsive `EventCardGrid` (1 colonne mobile, 2 tablette, 3 desktop)
- Pull-to-refresh
- États gérés : chargement, erreur avec bouton Retry, liste vide, liste filtrée vide

---

### `EventDetailsScreen` — détail d'un événement

Fichier : `features/events/screens/event_details_screen.dart`

Reçoit un objet `Event` via les arguments de navigation.

Structure de l'écran :
- `SliverAppBar` avec image en bannière expansible (250px)
- Badge catégorie + badge places restantes (vert) ou complet (rouge)
- Titre (28px, gras)
- Ligne restaurant, ligne date, ligne heure, ligne prix (si > 0)
- Section "Weather Forecast" — carte météo via `EventWeatherCard` (appel async `getEventWeather`)
- Section "About this Event" — description

Bouton fixe en bas :

| État | Texte affiché | Cliquable |
|------|--------------|-----------|
| Normal | "Register for Event" | Oui |
| Inscrit | "Request sent - awaiting the restaurant" | Non |
| Complet | "Fully booked" | Non |
| Passé | "Event ended" | Non |

Après inscription : `bookedSpots` mis à jour localement + SnackBar de confirmation.

---

### `EventRegistrationScreen` — formulaire d'inscription

Fichier : `features/events/screens/event_registration_screen.dart`

Poussé en modal par `EventDetailsScreen`.

Contenu :
- Carte récapitulative de l'événement (gradient, icône catégorie, titre, restaurant + date/heure)
- Section "Your details" : champ nom (pré-rempli avec le profil), champ téléphone
- Section "Number of people" : stepper +/- (min 1, max = min(spotsLeft, 20))
- Notice d'information : rappel que l'owner doit accepter + règle des 30 min de retard
- Bouton "Send request" avec spinner pendant l'envoi

À la soumission, appelle `EventProvider.register(...)` et retourne le nombre de personnes au screen précédent via `Navigator.pop(people)`.

---

## 5. Écrans OWNER

### `OwnerEventsScreen` — liste et gestion

Fichier : `features/owner/screens/owner_events_screen.dart`

Onglet "Events" du tableau de bord owner.

- Filtre par défaut : `EventDateFilter.any` (tous les événements, y compris les passés — contrairement au client qui voit seulement "upcoming")
- Même `EventFilterPanel` que le client
- Tri : plus récent en premier (comparaison des ids MongoDB)
- Chaque carte affiche des boutons "Edit" et "Delete" en bas
- Suppression avec dialog de confirmation
- Bouton flottant `FloatingActionButton.extended` → "New event"

---

### `OwnerEventFormScreen` — création / modification

Fichier : `features/owner/screens/owner_event_form_screen.dart`

Formulaire poussé par `OwnerEventsScreen`, pas accessible directement depuis le nav.

Champs du formulaire :

| Champ | Type | Validation |
|-------|------|------------|
| Title | TextFormField | Obligatoire |
| Description | TextFormField multiline | Facultatif |
| Image URL | TextFormField (url) | Facultatif |
| Type of event | Chips visuels + bouton "New type" | Obligatoire |
| Date | InkWell → `showDatePicker` | Dans le futur |
| Time | InkWell → `showTimePicker` | Combiné avec date |
| Price | TextFormField (decimal) | ≥ 0, obligatoire |
| Available Spots | TextFormField (int) | > 0, obligatoire |

Sélecteur de type (catégorie) :
- Chips des 6 catégories intégrées (icône + label, fond coloré si sélectionné)
- Chips des types libres déjà utilisés par le restaurant
- Bouton "New type" → dialog avec `TextField` (max 40 caractères)
  - Si le texte saisi correspond à une catégorie intégrée (ex. "wine tasting" → `WINE_TASTING`), sélectionne le built-in sans créer de doublon
  - Sinon, normalise la casse pour éviter les doublons ("karaoke" / "Karaoke" → même type)

En mode édition, le formulaire est pré-rempli avec les valeurs existantes.

---

## 6. Écran ADMIN

### `AdminEventsScreen` — supervision et suppression

Fichier : `features/admin/screens/admin_events_screen.dart`

Onglet "Events" du menu admin (icône `Icons.event`, ajouté entre "Restaurants" et "Reviews").

Fonctionnalités :
- Barre de recherche `AdminSearchBar` (titre, restaurant, description) + tri Newest/Oldest
- Chips de filtre par nom de propriétaire (générés dynamiquement depuis les données)
- Liste de cartes, chaque carte affiche :
  - Miniature de l'image (64×64)
  - Titre de l'événement
  - Nom du restaurant (avec icône)
  - Nom du propriétaire (avec icône, italique "No owner" si aucun)
  - Date formatée `MMM dd, yyyy • h:mm a`
  - Bouton poubelle rouge avec dialog de confirmation

La résolution du nom de propriétaire est faite localement : `AdminProvider.ownerNameForRestaurant(restaurantId)` cherche dans la liste des owners chargée en parallèle, sans appel réseau supplémentaire.

---

## 7. Widgets partagés (`event_widgets.dart`)

### Système de catégories

```dart
class EventCategoryOption { String key; String label; IconData icon; }

const List<EventCategoryOption> eventCategoryOptions = [
  ('WINE_TASTING', 'Wine Tasting', Icons.wine_bar),
  ('COOKING_CLASS', 'Cooking Class', Icons.soup_kitchen),
  ('LIVE_MUSIC', 'Live Music', Icons.music_note),
  ('SPECIAL_DINNER', 'Special Dinner', Icons.dinner_dining),
  ('THEMED_NIGHT', 'Themed Night', Icons.nightlife),
  ('OTHER', 'Other', Icons.celebration),
];
```

- `eventCategoryOf(key)` — résout une clé en option affichable (les types libres utilisent `Icons.local_activity`)
- `isBuiltInEventCategory(key)` — vrai si c'est une des 6 clés intégrées
- `customEventCategories(keys)` — extrait les types libres uniques, triés alphabétiquement

---

### Système de filtres

`EventFilters` — classe immuable avec :
- `query` (String) — recherche textuelle dans titre, restaurant, description, catégorie
- `categoryKey` (String?) — filtre par catégorie, null = toutes
- `dateFilter` (EventDateFilter) — filtre temporel
- `customRange` (DateTimeRange?) — plage personnalisée si `dateFilter == custom`

`EventDateFilter` — enum avec 7 valeurs :

| Valeur | Label | Logique |
|--------|-------|---------|
| `upcoming` | Upcoming | date >= maintenant |
| `any` | Any date | toujours vrai |
| `today` | Today | même jour |
| `next7Days` | Next 7 days | dans les 7 prochains jours |
| `thisMonth` | This month | même mois et année |
| `past` | Past | date < maintenant |
| `custom` | Pick dates | dans la plage sélectionnée |

`matchesDateFilter(date, filter, customRange)` — fonction pure partagée par les events et les hangouts.

---

### `EventFilterPanel`

Panneau complet de filtres utilisé par `EventsScreen`, `OwnerEventsScreen` et `AdminEventsScreen` (indirectement).

Composé de :
1. `TextField` de recherche avec bouton clear
2. Rangée horizontale scrollable de pills "Type" (All types + built-ins + custom)
3. Rangée horizontale scrollable de pills "When" (toutes les valeurs de `EventDateFilter`)
4. Ligne de résultat "N events" + bouton "Reset filters" si filtres actifs

---

### `EventCard`

Carte visuelle complète d'un événement.

Éléments affichés :
- Bannière image (160px) avec :
  - Fallback dégradé (primary → accent) si image absente/erreur
  - Calendrier blanc en haut à gauche (jour + mois)
  - Badge catégorie en haut à droite (icône + label)
  - Badge prix en bas à gauche (vert, "Free" si 0)
  - Badge "Ended" si l'événement est passé
- Titre (2 lignes max)
- Nom du restaurant
- Date + heure formatée
- Barre de disponibilité :
  - Vert si places libres > 25% des places totales
  - Orange si places libres ≤ 25%
  - Rouge si complet ("Sold out")
  - Gris si passé ("N attended")
  - Progress bar linéaire
- Prop `actions` optionnelle — affichée sous un séparateur (utilisée par l'owner pour Edit/Delete)

---

### `EventCardGrid`

Layout responsive :
- 1 colonne si largeur < 700px (mobile)
- 2 colonnes si largeur 700–1099px (tablette)
- 3 colonnes si largeur ≥ 1100px (desktop)

Utilise `LayoutBuilder` + `Wrap` pour calculer les largeurs.

---

### `EventEmptyState`

Placeholder affiché quand la liste est vide.
- Si `filtered = true` → "No events match your filters" avec bouton "Reset filters"
- Si `filtered = false` → "No events yet"

---

## 8. Navigation

| Route | Écran | Accès |
|-------|-------|-------|
| Onglet nav client | `EventsScreen` | CLIENT |
| `AppRouter.eventDetails` | `EventDetailsScreen` | CLIENT (navigué depuis EventsScreen) |
| Poussé depuis EventDetailsScreen | `EventRegistrationScreen` | CLIENT |
| Onglet nav owner | `OwnerEventsScreen` | RESTAURANT_OWNER |
| Poussé depuis OwnerEventsScreen | `OwnerEventFormScreen` | RESTAURANT_OWNER |
| Onglet nav admin | `AdminEventsScreen` | ADMIN |

---

## 9. Flux complet par rôle

### CLIENT — s'inscrire à un événement

```
EventsScreen
  → filtre/recherche
  → clique sur une EventCard
    → EventDetailsScreen (reçoit l'objet Event)
      → clique "Register for Event"
        → EventRegistrationScreen
          → remplit nom, téléphone, nombre de personnes
          → clique "Send request"
            → EventProvider.register() → POST /events/{id}/register
            → bookedSpots mis à jour localement
            → retour à EventDetailsScreen (bouton désactivé)
            → SnackBar "Request sent!"
  → inscription visible dans Profil → My Reservations (statut Pending)
```

### OWNER — créer / modifier / supprimer un événement

```
OwnerEventsScreen
  → floatingActionButton "New event"
    → OwnerEventFormScreen (mode création)
      → remplit tous les champs
      → clique "Create Event"
        → OwnerProvider.addEvent() → POST /api/owner/events
        → reload automatique
        → retour à OwnerEventsScreen
  → clique "Edit" sur une carte
    → OwnerEventFormScreen (mode édition, pré-rempli)
      → modifie, clique "Save Changes"
        → OwnerProvider.editEvent() → PUT /api/owner/events/{id}
  → clique "Delete" sur une carte
    → dialog de confirmation
      → OwnerProvider.removeEvent() → DELETE /api/owner/events/{id}
```

### ADMIN — superviser et supprimer

```
AdminEventsScreen (onglet "Events" du menu admin)
  → loadAdminEvents() charge /api/events + /api/admin/users?role=RESTAURANT_OWNER en parallèle
  → recherche / filtre par propriétaire
  → clique poubelle sur une carte
    → dialog de confirmation
      → AdminProvider.deleteAdminEvent() → DELETE /api/admin/events/{id}
      → carte retirée de la liste localement
```

---

## 10. Points techniques importants

- La place est **réservée immédiatement** à l'inscription (avant l'acceptation de l'owner) pour éviter le double-booking. Si l'owner refuse, la place est libérée côté backend.
- `EventProvider.filteredEvents` trie par id MongoDB décroissant — les ids MongoDB encodent la date de création, donc c'est un tri "plus récent en premier" fiable sans champ `createdAt`.
- `OwnerEventsScreen` utilise `EventDateFilter.any` par défaut (l'owner doit voir aussi ses événements passés), contrairement à `EventsScreen` qui utilise `upcoming`.
- La résolution owner→nom dans `AdminEventsScreen` est locale : un seul appel réseau supplémentaire au chargement, pas de requête par événement.
- `EventFilterPanel` est **partagé** entre les 3 rôles (client, owner, admin indirect) via `event_widgets.dart`.
- `matchesDateFilter` est une **fonction pure** réutilisée par le module Hang Out.

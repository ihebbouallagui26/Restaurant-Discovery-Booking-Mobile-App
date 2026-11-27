<div align="center">

<img src="docs/assets/banner.svg" alt="HangOut — Restaurant Discovery & Booking Mobile App" width="100%"/>

<br/>

![Flutter](https://img.shields.io/badge/Flutter-3.35-02569B?style=for-the-badge&logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.9-0175C2?style=for-the-badge&logo=dart&logoColor=white)
![Spring Boot](https://img.shields.io/badge/Spring_Boot-3.2-6DB33F?style=for-the-badge&logo=springboot&logoColor=white)
![Java](https://img.shields.io/badge/Java-17-ED8B00?style=for-the-badge&logo=openjdk&logoColor=white)
![MongoDB](https://img.shields.io/badge/MongoDB_Atlas-47A248?style=for-the-badge&logo=mongodb&logoColor=white)
![SQLite](https://img.shields.io/badge/SQLite-offline-003B57?style=for-the-badge&logo=sqlite&logoColor=white)
![JWT](https://img.shields.io/badge/JWT-Auth-000000?style=for-the-badge&logo=jsonwebtokens&logoColor=white)
![Gemini](https://img.shields.io/badge/Gemini_AI-8E75B2?style=for-the-badge&logo=googlegemini&logoColor=white)

**A full-stack mobile app to discover restaurants, book tables, join events, earn loyalty rewards and dine out with friends — with AI-powered reviews and an offline mode.**

[Features](#-features) · [Architecture](#%EF%B8%8F-architecture) · [Offline mode](#-offline-mode-sqlite) · [Tech stack](#%EF%B8%8F-tech-stack) · [Getting started](#-getting-started) · [Team](#-team)

</div>

---

## ✨ Highlights

| | |
|---|---|
| 📱 **3 apps in one** | Client, restaurant owner and admin experiences, routed by role after login |
| 🔌 **86 REST endpoints** | 14 Spring Boot controllers secured with JWT and role-based access control |
| 🤖 **AI review pipeline** | Aspect-based sentiment analysis, anti-fraud detection and RAG recommendations (Google Gemini) |
| 📴 **Works offline** | Shared on-device SQLite database (14 tables) with a network-first strategy |
| 🗺️ **Maps & weather** | Interactive maps, geolocation, meeting points and live event weather (Open-Meteo) |
| 🎮 **Gamified loyalty** | Points per restaurant, daily card game and lucky wheel, vouchers validated by QR code |

---

## 🚀 Features

<table>
<tr>
<td valign="top" width="33%">

### 👤 Client
- 🔍 Discover & search restaurants
- 📅 Book tables and pre-order dishes
- 🎉 Browse and register for events
- 👥 Create and join social **HangOuts**
- 🎁 Loyalty points, mini-games & vouchers
- ⭐ AI-analysed reviews
- 💡 Personalised recommendations
- 🔔 Notifications

</td>
<td valign="top" width="33%">

### 🏪 Restaurant owner
- 📊 Dashboard & statistics
- 🍽️ Menu management (CRUD)
- 📆 Accept / refuse reservations
- 🎪 Event management
- 💬 Review monitoring
- 🧾 Cashier: scan client QR codes and validate vouchers
- 🎁 Toggle the loyalty programme

</td>
<td valign="top" width="33%">

### 🛡️ Admin
- 👥 User management (roles, activation)
- 🏪 Restaurant management
- 📋 Owner applications workflow
- 🧹 Review moderation
- 📈 Platform-wide statistics
- 🔎 Reservation oversight

</td>
</tr>
</table>

### 🤖 AI-powered review system

| Feature | What it does |
|---|---|
| **ABSA** (Aspect-Based Sentiment Analysis) | Scores 4 aspects of each review — 🍔 Food, 🤝 Service, 💶 Price/Value, 🏠 Ambiance — from 1 to 10 |
| **Anti-fraud detection** | Flags contradictions between the star rating and the written text (e.g. 5 stars with a negative comment) and blocks the submission |
| **RAG recommendations** | When a review is negative, suggests better-matching restaurants using Retrieval-Augmented Generation |

---

## 🏗️ Architecture

```mermaid
flowchart LR
    subgraph Mobile["📱 Flutter app"]
        UI["Screens"] --> P["Providers<br/>(ChangeNotifier)"]
        P --> S["Service interfaces"]
        S --> API["Api*Service<br/>(HTTP)"]
        API <--> DB[("SQLite<br/>hangout_local.db")]
    end

    subgraph Backend["☕ Spring Boot API"]
        SEC["Spring Security<br/>+ JWT filter"] --> C["14 REST controllers"]
        C --> SV["Services<br/>(business rules)"]
        SV --> R["Repositories"]
    end

    API -- "REST / JSON<br/>Bearer token" --> SEC
    R --> M[("MongoDB Atlas")]
    SV --> G["Google Gemini<br/>(AI reviews, chat, recommendations)"]
    SV --> W["Open-Meteo<br/>(weather)"]
```

**Key design choices**

- **Feature-first structure**: each domain (`events`, `reservations`, `loyalty`…) owns its screens, provider and local data.
- **Screens never call the API directly**: Screen → Provider → service interface → HTTP implementation. Implementations can be swapped without touching any UI.
- **Role-based navigation**: clients, owners and admins land on different home screens after login.
- **Stateless JWT authentication**: the token is attached automatically to every request by a single `ApiClient`.

---

## 📴 Offline mode (SQLite)

Every module caches what it loads into **one shared SQLite database** on the device, with one table per module.

```mermaid
flowchart TD
    A["Screen asks for data"] --> B{"API reachable?"}
    B -- "yes" --> C["Fresh data from the server"]
    C --> D["Saved to the module's SQLite table"]
    D --> E["Displayed"]
    B -- "no network / timeout / 5xx" --> F{"Data cached?"}
    F -- "yes" --> G["Read from SQLite<br/>+ orange 'Offline' banner"]
    F -- "no" --> H["Original error shown"]
```

- **Network-first**: online, data is always fresh; SQLite is only a fallback.
- **Safe by design**: `401/403` and business errors never fall back to the cache, logout wipes every table, and a SQLite failure never breaks the online flow.
- **One database, one connection**: a single `DatabaseHelper`, a generic `BaseLocalDao` (CRUD, transactions, migrations) and a central table registry.
- **Built-in inspector**: *Profile → Stockage local (SQLite)* shows every table, its row count and its last update.

📖 Full design write-up: [`SQLITE.md`](SQLITE.md)

---

## 🛠️ Tech stack

<table>
<tr><th>Layer</th><th>Technologies</th></tr>
<tr><td><b>Mobile</b></td><td>Flutter 3.35 · Dart 3.9 · Provider · http · sqflite / sqflite_common_ffi_web · shared_preferences · intl</td></tr>
<tr><td><b>Maps & device</b></td><td>google_maps_flutter · flutter_map · latlong2 · geolocator · geocoding · image_picker · qr_flutter</td></tr>
<tr><td><b>Backend</b></td><td>Java 17 · Spring Boot 3.2 · Spring Security · JWT (jjwt) · Jakarta Bean Validation · Maven</td></tr>
<tr><td><b>Data</b></td><td>MongoDB Atlas (11 collections) · SQLite on device (14 tables)</td></tr>
<tr><td><b>External APIs</b></td><td>Google Gemini · Open-Meteo weather & geocoding</td></tr>
<tr><td><b>Quality</b></td><td>flutter_test · sqflite_common_ffi · http MockClient (31 automated tests)</td></tr>
</table>

---

## 🚦 Getting started

### Prerequisites
- Flutter SDK 3.35+ (with web support: `flutter config --enable-web`)
- Java 17+ and Maven
- A MongoDB Atlas cluster (or a local MongoDB)
- *(optional)* A Google Gemini API key — without it, built-in rules are used

### 1. Backend

```bash
cd backend
cp .env.example .env        # then fill in MONGODB_URI, JWT_SECRET, GEMINI_API_KEY

# Git Bash: load the variables, then start the API on port 8081
set -a; source <(grep -v '^#' .env | sed 's/\r$//'); set +a
mvn spring-boot:run -Dspring-boot.run.arguments="--server.port=8081"
```

Wait for the **"Demo accounts"** block in the console: the API is ready.

### 2. Mobile app

```bash
cd mobile
flutter pub get

# Web (Chrome / Edge)
flutter run -d web-server --web-port=5000 --dart-define=API_BASE_URL=http://localhost:8081/api

# Android emulator (10.0.2.2 = the host machine)
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8081/api
```

Open **http://localhost:5000** for the web version.

> 💡 On Windows, keep the project in a folder **without spaces** in its path to build for Android.

### 3. Demo accounts (seeded automatically)

| Role | Email | Password |
|---|---|---|
| Admin | `admin@hangout.com` | `admin123` |
| Owner — Le Gourmet | `owner.legourmet@hangout.com` | `owner123` |
| Owner — Sushi Paradise | `owner.sushi@hangout.com` | `owner123` |
| Client | `demo@example.com` | `123456` |
| Client | `john@example.com` | `password` |

### 4. Run the tests

```bash
cd mobile
flutter test
```

---

## 📂 Project structure

```
.
├── backend/                         # Spring Boot REST API
│   └── src/main/java/com/hangout/
│       ├── controller/              # 14 REST controllers
│       ├── service/                 # Business logic, AI pipeline, weather
│       ├── model/  repository/      # MongoDB documents & data access
│       ├── config/                  # Security, CORS, demo data seeder
│       └── scheduler/               # Scheduled jobs
│
├── mobile/                          # Flutter app
│   └── lib/
│       ├── core/
│       │   ├── api/                 # ApiClient — central HTTP + JWT
│       │   ├── database/            # Shared SQLite layer (helper, schema, DAOs)
│       │   ├── navigation/          # Named routes, role-based home
│       │   └── theme/  config/
│       ├── models/                  # Dart data models
│       ├── services/                # interfaces/ + api/ implementations
│       ├── features/                # auth · home · restaurants · reservations · events
│       │                            # hangout · loyalty · reviews · recommendations
│       │                            # profile · owner · admin  (screens, providers, data)
│       └── widgets/                 # Shared UI components
│
├── docs/assets/                     # README visuals
└── SQLITE.md                        # Offline-mode design document
```

---

## 🔒 Security

- Secrets live in `backend/.env`, which is **git-ignored**; `application.properties` only reads environment variables.
- Passwords are hashed with BCrypt; every protected endpoint validates the JWT and the user's role.
- Local data is cleared on logout so the next user never sees the previous one's data.
- The AI anti-fraud check rejects contradictory or fake reviews.

---

## 👥 Team

Developed by a team of 5 students, mentored by **Mr Khaled Guedria**.

| Member |
|---|
| **Med Iheb Bouallagui** |
| Med Malek Chourabi |
| Ines Missaoui |
| Cheima Troudi |
| Med Seddik Hafidh |

---

<div align="center">

Built as part of the mobile development course at **ESPRIT School of Engineering** 🎓

</div>

# Calendario

**Plan together, under one sky.** Calendario is an iOS app for shared calendars, a mix of
Google Calendar and Trello. Create a calendar for a team, family or trip, invite people by
email or Bluetooth, and plan events together. Each event is also a card with a status,
assignees and a checklist, so the same calendar works as a board.

Built with SwiftUI, Firebase (Auth + Cloud Firestore), Core Data and Core Bluetooth.
Requires iOS 18.5+ and Xcode 16+.

## Features

- **Shared calendars**: create calendars, pick a color, and see who's in each one.
- **Invites**: invite by email (the invite waits in their Inbox even if they sign up later), or
  invite people in the same room over **Bluetooth LE**.
- **Month view**: month grid with event dots and public holidays, plus a day agenda.
- **Board view**: To do / In progress / Done columns. Drag cards between columns.
- **Events**: time, location, notes, assignees and a checklist. A city in the location shows the
  **weather forecast** for that day.
- **Live sync**: changes appear for every member instantly through Firestore listeners.
- **Offline**: the last synced data is kept in **Core Data**, so calendars open instantly and still
  show without a connection.
- **Demo mode**: without a Firebase config file the app runs on built-in sample data, so every
  screen can be tried right away.

## Course topics

| Topic | Where it is |
|---|---|
| **iOS networking** | `Networking/HTTPClient.swift`: protocol-based `HTTPClient`, generic `Endpoint<Response>`, URLSession async/await, HTTP status handling, retries with exponential backoff. `Networking/NetworkMonitor.swift`: `NWPathMonitor` (Network framework) for online/offline state. |
| **Core Data and persistent stores** | `Persistence/Calendario.xcdatamodeld`: entities with a to-many cascade relationship, uniqueness constraints and a fetch index. `Persistence/LocalCache.swift`: upserts, stale-record cleanup, cache-first reads. `UserDefaults`/`@AppStorage` for preferences and the cached profile (`Persistence/Preferences.swift`, `Services/SessionStore.swift`). |
| **RESTful and web service APIs** | `Networking/HolidayService.swift`: Nager.Date REST API (`GET /api/v3/PublicHolidays/{year}/{country}`, `GET /api/v3/AvailableCountries`), cached in Core Data. `Networking/WeatherService.swift`: two chained Open-Meteo calls (geocoding, then forecast). Firebase Auth and Firestore are the app's web-service backend (`Services/FirebaseBackend.swift`). |
| **Bluetooth / BLE** | `Bluetooth/`: the sharing member runs a GATT peripheral (`NearbyInviteHost`) with a readable *info* characteristic and a writable *join* characteristic. The guest runs a central (`NearbyInviteScanner`) that scans, connects, reads and writes. The protocol is documented in `NearbyInviteProtocol.swift`. |
| **Git** | Feature branches, small commits each scoped to one change, `.gitignore` for Xcode and secrets. See [Git workflow](#git-workflow). |
| **UI/UX design** | The desert-night theme (`Views/Theme.swift`), reusable components, haptics, drag and drop, empty and loading states, an offline banner, VoiceOver labels on custom controls, and Dynamic Type through system text styles. |

## Architecture

```
Calendario/
├── Models/        Plain Codable structs (AppUser, SharedCalendar, CalendarEvent, Invitation, Holiday)
├── Services/      Backend protocols + Firebase and in-memory Demo implementations, SessionStore
├── Networking/    HTTP client, REST services (holidays, weather), network monitor
├── Persistence/   Core Data model, PersistenceController, LocalCache, preferences
├── Bluetooth/     BLE nearby-invite peripheral and central
├── ViewModels/    ObservableObject view models (MVVM)
└── Views/         SwiftUI screens and components
```

Views only talk to view models. View models talk to the `AuthProviding` and
`CalendarRepository` protocols (`Services/Backend.swift`), so the same UI runs on Firebase,
on the demo backend, and in unit tests.

### Firestore data model

```
users/{uid}                                 name, email, joined
calendars/{calendarId}                      name, color, ownerId, memberIds[], members{uid: {name, email, role}}
calendars/{calendarId}/events/{eventId}     title, start, end, status, assigneeIds[], checklist[], …
invitations/{calendarId}_{email}            calendarId, fromUid, toEmail, status
```

`firestore.rules` limits calendars and events to their members. Someone with a pending
invitation can add only themselves to that calendar.

## Setup

1. Open `Calendario/Calendario.xcodeproj` in Xcode and run. Without Firebase the app starts in
   **demo mode** (tap *Try the demo* on the login screen).
2. To use real accounts and sync:
   1. Create a project in the [Firebase console](https://console.firebase.google.com) and add an
      iOS app with bundle ID `com.yaroslav-petrunin.Calendario`.
   2. Download `GoogleService-Info.plist` into `Calendario/Calendario/Other/`. It is gitignored;
      each developer adds their own.
   3. In **Authentication → Sign-in method**, enable **Email/Password**.
   4. In **Firestore Database**, create a database, then paste `firestore.rules` into the
      **Rules** tab (or run `firebase deploy --only firestore:rules`).
3. **Bluetooth** needs two physical iPhones (the Simulator has no Bluetooth). On phone A open a
   calendar → member avatars → *Invite nearby*. On phone B go to Calendars → antenna button →
   *Ask to join*, then approve on phone A.

## Tests

```bash
xcodebuild test -project Calendario/Calendario.xcodeproj -scheme Calendario \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -only-testing:CalendarioTests
```

The unit tests cover the HTTP client (with a mock `URLProtocol`: decoding, retries, error
mapping), both REST services, the Core Data cache (round trips, cascade deletes, holiday cache),
calendar logic, and the invite-and-accept flow on the demo backend.

## Git workflow

- `main` holds working code; each feature is built on a `feature/…` branch and merged through a
  pull request.
- Each commit covers one change, with a short imperative subject line and a body that explains
  why.
- Never committed: `GoogleService-Info.plist`, `xcuserdata`, `DerivedData`.

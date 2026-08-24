<div align="center">

# 🧠 Second Brain

**A beautiful, local-first markdown notes + tasks + calendar app for Android.**

Tags, `[[wiki links]]`, full-text search, reminders, and two-way calendar sync —
all offline, all yours.

[![Flutter](https://img.shields.io/badge/Flutter-3.47-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.13-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![Release](https://img.shields.io/github/v/release/SamiulH25/second-brain)](https://github.com/SamiulH25/second-brain/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-purple.svg)](LICENSE)

</div>

---

## ✨ Features

### 📝 Notes
- **Plain-text markdown editing** with a formatting toolbar (bold, italic,
  code, wiki links, hashtags, checklists, headings) and live word count
- **`[[Wiki links]]`** — tap a link to jump between notes; missing targets tell
  you what to create next
- **Automatic backlinks** — every note shows which other notes reference it
- **`#hashtags`** — extracted automatically on save, browsable as filter chips
  with live usage counts
- **Full-text search** (SQLite FTS5) across every note, instantly
- **Undo delete** — deletions are snackbar-reversible for 5 seconds

### ✅ Tasks
- Overdue / Today / Upcoming / Done sections, auto-sorted
- Due dates + times, optional **exact alarms** (falls back to inexact on
  newer Android), linked notes
- Complete tasks inline from the Today and Calendar views
- Overdue count badge on the Tasks tab

### 📅 Calendar
- Month view with **day markers** for anything scheduled
- **Two-way sync with your device calendar** — events you create in the app
  appear in Google Calendar (via your account's normal device sync), and
  events from any device calendar appear in the app
- Per-calendar visibility filter, pull-to-refresh, manual re-sync
- Create / edit / delete events with all-day support

### 🏠 Today dashboard
- Time-aware greeting, day progress card ("2 of 5 done")
- Merged agenda: events + tasks for today, sorted, with time pills
- Overdue tasks surfaced in red, recent notes one tap away
- Quick-capture sheet: jot a task or open the editor in one tap

### 🎨 Appearance
- Material 3, system light/dark **or** forced theme
- Six accent colors, persisted across restarts

## 📸 Screenshots

| Today | Notes | Calendar | Tasks |
|---|---|---|---|
| ![Today](docs/screenshots/today-light.png) | ![Notes](docs/screenshots/notes.png) | ![Calendar](docs/screenshots/calendar.png) | ![Tasks](docs/screenshots/tasks.png) |

| Settings | Dark mode |
|---|---|
| ![Settings](docs/screenshots/settings.png) | ![Dark](docs/screenshots/today-dark.png) |

## 🧱 Tech stack

| Layer | Choice | Why |
|---|---|---|
| Framework | Flutter 3.47 / Dart 3.13 | Single codebase, native performance |
| State | [Riverpod](https://riverpod.dev) 2.x | Compile-safe DI + reactive streams |
| Database | [Drift](https://drift.simonbinder.eu) over SQLite | Typed, reactive SQL; **local SQLite is the source of truth** |
| Search | SQLite **FTS5** + triggers | Instant full-text search, always in sync |
| Calendar | [`device_calendar_plus`](https://pub.dev/packages/device_calendar_plus) | Reads/writes the Android system calendar provider |
| Notifications | [`flutter_local_notifications`](https://pub.dev/packages/flutter_local_notifications) | Exact alarms with graceful inexact fallback |
| Timezones | `timezone` + `flutter_timezone` | Correct reminder scheduling anywhere |

## 🏗 Architecture

```
lib/
├── main.dart                     # App entry: theme bootstrap, notification init
├── app/
│   └── home_shell.dart           # NavigationBar + IndexedStack shell
├── core/
│   ├── db/
│   │   ├── tables.dart           # Drift schema: Notes, Tags, NoteTags,
│   │   │                         #   Tasks, EventCache
│   │   ├── database.dart         # AppDatabase: FTS5 + triggers, queries
│   │   └── db_provider.dart      # Riverpod provider (override in tests)
│   ├── notifications/
│   │   └── notification_service.dart  # Exact-alarm scheduling, cancel
│   └── ui/kit.dart               # EmptyState, TimePill, SectionLabel, timeAgo
└── features/
    ├── notes/                    # wiki_links, hashtags, editor (autosave),
    │                             #   markdown viewer + backlinks, list + FTS
    ├── calendar/                 # repository (plugin seam), month view,
    │                             #   merged-agenda SQL, event editor sheet
    ├── tasks/                    # scheduling rule, sections, editor, providers
    ├── dashboard/                # Today tab: greeting, progress, quick capture
    └── settings/                 # theme mode + accent, SharedPreferences
```

**Data flow:** UI → Riverpod providers → Drift queries (`Stream`s for live
updates) → SQLite. The calendar tab never touches the calendar plugin
directly — everything goes through `CalendarRepository`, which mirrors the
system provider into the `EventCache` table so the UI stays reactive and
testable.

**Calendar sync model:** the app reads and writes the **Android system
calendar provider**. Your Google account performs the actual
Google Calendar synchronization at the OS level — no OAuth, no cloud code,
no data leaves the device except through your existing account sync.

## 🚀 Getting started

### Prerequisites
- Flutter 3.47+ (`flutter doctor` clean for Android)
- Android SDK 36, JDK 17

### Run it

```bash
git clone https://github.com/SamiulH25/second-brain.git
cd second-brain
flutter pub get
flutter run
```

### Build

```bash
flutter build apk --release     # → build/app/outputs/flutter-apk/app-release.apk
```

### Install a release

Grab the latest APK from the [Releases page](https://github.com/SamiulH25/second-brain/releases)
and sideload it. On first launch, grant **Calendar** and **Notification**
permissions when prompted (exact alarms are optional; the app degrades
gracefully without them).

## 🔐 Permissions

| Permission | Why |
|---|---|
| `READ_CALENDAR` / `WRITE_CALENDAR` | Two-way sync with your device calendars |
| `POST_NOTIFICATIONS` | Task reminder notifications |
| `SCHEDULE_EXACT_ALARM` | Reminders fire at the exact due minute |

## 🧪 Testing

```bash
flutter test        # unit + widget tests (schema, FTS, scheduling, UI flows)
flutter analyze     # static analysis
```

## 🗺 Roadmap

- [ ] Per-calendar event colors in agenda rows
- [ ] Pinned / favorite notes
- [ ] Note archiving (soft delete)
- [ ] Recurring tasks
- [ ] Search snippets with match highlighting

## 📄 License

[MIT](LICENSE) © SamiulH25

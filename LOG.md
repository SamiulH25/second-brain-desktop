# Second Brain v1 — Build Log

## v1.2 Visuals audit + polish (2026-08-24, on-device)

Audited every screen on the emulator (Pixel 6 AVD, light + dark) with real
seeded data, then fixed what the audit surfaced.

### Functional bugs the audit exposed (all verified fixed on-device)
1. **Today/dashboard agenda never showed tasks or single-day events.**
   Three stacked causes:
   - `agendaProvider` mapping did `read<String>('event_id')`, but that column
     is NULL for task rows → the whole stream errored → UI (which used
     `valueOrNull ?? []`) silently rendered "Nothing scheduled". Now
     `readNullable`.
   - The dashboard watched the family with `DateTime.now()` (microsecond
     precision) as the key — every rebuild re-keyed the family and the UI
     chased fresh `AsyncLoading` instances forever. Family keys are now
     date-only (`startOfDay`), in dashboard and calendar.
   - **Event overlap bindings were inverted**: the SQL says
     `start_ms < ? AND end_ms > ?` but the variables bound
     `[dayStart, dayEnd]`, so only multi-day events spanning the whole day
     ever matched — single-day events appeared on NO day, ever. Correct
     order `[dayEnd, dayStart, ...]` now, documented at the binding site.
2. Provisioned local calendar had NULL `calendar_access_level` → plugin
   reported it read-only → event creation failed. (Environment issue, fixed
   by setting access level 700.)

### Visual changes
- New `lib/core/ui/kit.dart`: `EmptyState` (icon-in-circle + headline + hint),
  `TimePill`, `SectionLabel`, `timeAgo()` relative timestamps.
- App-wide theme (`main.dart::_buildTheme`): flat surfaces (appBar
  transparent, elevation 0), 16px-rounded cards with hairline outlines,
  rounded buttons/chips/snackbars (floating), InkSparkle splash, tuned
  navigation bar (72dp, w600 labels), display-weight app bar titles.
- Dashboard: time-based greeting, uppercase primary section labels, day
  progress card ("X of Y done" + rounded progress bar, celebration icon when
  complete), error-tinted overdue tiles, agenda time pills, relative note
  times, and a warm full-empty state ("A quiet day").
- Notes list: relative timestamps, cleaner chips.
- Calendar: agenda rows use time pills; empty agenda is an illustrated
  EmptyState.
- Tasks: extended "New task" FAB (consistent with other tabs).

Verification: `flutter analyze` clean · `flutter test` 20/20 · debug APK
rebuilt and installed on the emulator; Today/Notes/Calendar/Settings and dark
mode screenshot-verified with seeded data.

---

## v1.1 UI & functionality update (2026-08-24, later session)

Scope: tag browsing/filtering, calendar day markers, inline task completion,
overdue badge, undo-delete for notes, appearance settings (theme mode +
accent color), markdown toolbar in the note editor.

- **Tags everywhere** (`lib/features/notes/notes_screen.dart`): `notesListProvider`
  now aggregates each note's tag names via `GROUP_CONCAT` in one watch query;
  a horizontal ChoiceChip row lists all tags in use (`tagsOverviewProvider`,
  most-used first) and filters the list; tiles render up to 3 mini-tags + "+n".
- **Undo delete**: long-press delete no longer asks for confirmation; a 5 s
  snackbar UNDO restores the note row and its tag links (FTS triggers reindex).
- **Calendar markers** (`agenda.dart` `agendaCountProvider`): per-day counts of
  events + open tasks for the visible month feed a TableCalendar markerBuilder
  (up to 3 dots, faded third dot when >3).
- **Inline completion**: agenda rows for tasks (Calendar + Today tabs) show a
  checkbox wired through shared `completeAgendaTask`, which keeps reminder
  cancel/schedule bookkeeping consistent via `setTaskCompleted`.
- **Overdue badge**: Tasks tab destination shows a Badge with the open overdue
  task count.
- **Settings** (`lib/features/settings/`): theme mode (system/light/dark) and
  six accent seeds, persisted in SharedPreferences; loaded in `main()` before
  runApp so there is no theme flash. Entry point: gear icon on Today tab.
  New dependency: `shared_preferences ^2.5.5`. MaterialApp is now a
  ConsumerWidget reading both providers; overrides seeded from disk.
- **Editor toolbar** (`_MarkdownToolbar`): bold/italic/code/wikilink/hashtag/
  checklist/heading inserts that respect the current selection and restore the
  cursor; live word count on the right.

Bugs fixed while building v1.1:
- Raw SQL must use drift's generated **snake_case table names** (`note_tags`,
  not `NoteTags`) — SQLite's case-insensitivity does not cover missing
  underscores. Same class as the earlier `updated_at` lesson, now also true
  for table identifiers.

Verification: `flutter analyze` clean · `flutter test` 20/20 · debug APK
rebuilt (exit 0). On-device smoke still pending (see Phase 7 notes below).

Date: 2026-08-24 · Machine: CachyOS Linux, Ryzen 7 3700X (KVM available)
Project: `/home/bob2142/Dev/movile/mobileproductivityapp` (package `mobile_productivity_app`, org `dev.bob2142`)

## Result

Flutter productivity app completed through Phase 6 plus automated verification.
Final state: **`flutter analyze` clean, 20/20 unit+widget tests pass, debug APK built.**

- APK: `build/app/outputs/flutter-apk/app-debug.apk` (~164 MB debug, all ABIs)
- Run on device: `flutter run` (or sideload the APK), then grant Calendar + Notification permissions on first launch.

## Toolchain installed (Phase 1)

| Component | Version / location |
|---|---|
| JDK | 17 (`jdk17-openjdk` was already installed; Flutter pinned via `flutter config --jdk-dir /usr/lib/jvm/java-17-openjdk`) |
| Android SDK | cmdline-tools 15859902 → `~/Android/Sdk`; platform-tools, platforms;android-36, build-tools;36.0.0, all licenses accepted |
| Flutter | 3.47.1 stable, shallow clone at `~/development/flutter` |

### Deviation from plan: shell env persistence
Plan said `~/.bashrc`, but that file is **root-owned** on this machine and there is no passwordless sudo. Default login shell is **fish**, so env was persisted where it is actually sourced:
- `~/.config/fish/config.fish`: `set -x ANDROID_HOME "$HOME/Android/Sdk"` + `fish_add_path`
- `~/.profile`: POSIX exports for bash login shells

## Phases

### Phase 2 — Scaffold & data layer
- Drift schema in `lib/core/db/tables.dart`: Notes, Tags (name UNIQUE COLLATE NOCASE), NoteTags (cascade PK), Tasks (noteId SET NULL, notificationId), EventCache (PK = device instance id).
- `lib/core/db/database.dart`: FTS5 virtual table `NotesFts(body)` + INSERT/UPDATE/DELETE triggers created in migration; `PRAGMA foreign_keys = ON` in beforeOpen; helpers `searchNoteIds`, `replaceNoteTags`, `tagsForNote`, `noteByTitle`, `watchNotesLinkingTo`, `noteFromRow`.
- Gate passed: build_runner generated `database.g.dart`, analyze clean.

### Phase 3 — Notes
- `wiki_links.dart` (render/extract/decode), `hashtags.dart`, `note_edit_screen.dart` (500 ms debounced autosave, flush-on-exit, live tag chips), `markdown_viewer.dart` (`wikilink://` interception), `note_view_screen.dart` (read-only view + live Backlinks), `notes_screen.dart` (FTS search, delete confirm).
- Extra file beyond plan enumeration: `note_view_screen.dart` — avoids a circular import viewer ↔ list and makes the viewer reusable from the dashboard.
- Gate passed: analyze clean; `test/wiki_links_test.dart` 7/7.

### Phase 4 — Calendar
- `calendar_repository.dart`: single seam over `device_calendar_plus` 0.8.0; permission gate; full-window sync (-90 d … +365 d) rebuilding EventCache in one transaction; mutations converge cache via sync; `syncOncePerLaunch()` guard fired from HomeShell.
- `agenda.dart`: shared merged-agenda SQL (events ∩ day UNION open tasks due that day) consumed by both Calendar and Dashboard tabs; calendar visibility filter is in-memory (`selectedCalendarIdsProvider`).
- `calendar_screen.dart` (TableCalendar, Monday start, pull-to-refresh, filter sheet, long-press edit/delete) + `event_edit_sheet.dart`.
- Manifest: READ_CALENDAR, WRITE_CALENDAR.

### Phase 5 — Tasks & reminders (built by subagent "TasksBuilder")
- `notification_service.dart` (idempotent init, timezone from flutter_timezone, channel `reminders`, exact→inexact fallback, deterministic notification id = taskId % 0x7fffffff), `scheduling.dart` (pure `nextReminderDate`), tasks list with Overdue/Today/Upcoming/Done(collapsed), task editor (due pickers, remind switch gated on due date, searchable note-link picker), reminder arm/cancel kept consistent by shared `setTaskCompleted` (extracted into tasks_providers so Dashboard reuses it).
- Manifest: POST_NOTIFICATIONS, SCHEDULE_EXACT_ALARM (plain declaration per fln README — the plan's maxSdkVersion=32 phrasing did not match current guidance).
- Tests: scheduling rule 7/7.

### Phase 6 — Dashboard & navigation
- `lib/app/home_shell.dart`: NavigationBar (Today/Calendar/Tasks/Notes) over IndexedStack; app-start calendar pull.
- `dashboard_screen.dart`: date header, Overdue, Today agenda (shared agenda query), 5 recent notes, quick-capture sheet (quick note / inline quick task due end-of-day).
- `main.dart`: ProviderScope, notification service init before runApp, Material 3 seed-color theme, system light/dark.

### Phase 7 — Verification
- `flutter analyze` → **No issues found**
- `flutter test` → **All 20 tests passed**
  - db_test (4): CRUD, case-insensitive tag save/replace, FTS trigger sync incl. delete, cascade + SET NULL
  - wiki_links_test (7)
  - task_scheduling_test (7)
  - widget_notes_test (2): editor→list flow (guards against double-save), FTS search box
- `flutter build apk --debug` → exit 0

## Notable bugs found & fixed during development

1. **FTS5 triggers**: modern SQLite (3.53) rejects the `'delete'` special-insert on *regular* FTS5 tables ("SQL logic error"). Triggers now use plain `DELETE FROM NotesFts WHERE rowid = old.id`. Verified against sqlite3 CLI first.
2. **drift 2.34 `join()` API**: returns a NEW `JoinedSelectStatement`; used as a cascade (`..join(...)`) it is silently discarded (generated SQL had no JOIN). Must chain `.join(...)`; joined statements also take value-form `where`/`orderBy`.
3. **Raw-SQL column naming**: drift columns are snake_case in SQLite — `ORDER BY N.updatedAt` threw at prepare time and silently degraded search to an error stream; corrected to `N.updated_at`.
4. **Double-save race in editor**: debounce-flush on pop and dispose could both pass `_noteId == null` before the first insert resolved → duplicate notes. Saves are now deduplicated through a single in-flight future.
5. **markdown_widget 2.3.x**: no `onTapLink`; links go through `MarkdownConfig(configs:[LinkConfig(onTap:)])`; import the package barrel.
6. **Gradle**: flutter_local_notifications requires core library desugaring — `isCoreLibraryDesugaringEnabled = true` + `coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")` in `android/app/build.gradle.kts`. Watch the group id: wrong group resolves nothing.
7. sdkmanager listed `platforms;android-37` but install rejected it (channel); fell back to android-36 as planned.

## Device smoke status (per plan Phase 7)

No physical phone was attached during the session. The plan's emulator contingency was started (emulator + android-36 google_apis image installed, AVD `sb`, app installed and launch-permissions pre-granted, local system calendar provisioned), but **on-device testing was cancelled mid-way by user instruction** — integration test scaffolding was removed again and the tree restored to the verified-green state above.

Consequently these plan gates remain **unverified on hardware**:
- Two-way sync against a signed-in Google account (calendar.google.com round trip)
- Exact-alarm notification actually firing on-device (~2 min check)
- Wiki-link tap navigation on real hardware (covered logically by widget/unit tests instead)

The emulator tooling remains installed (`AVD sb`); to smoke-test later:
```
adb install build/app/outputs/flutter-apk/app-debug.apk
adb shell pm grant dev.bob2142.mobile_productivity_app android.permission.READ_CALENDAR
adb shell pm grant dev.bob2142.mobile_productivity_app android.permission.WRITE_CALENDAR
adb shell pm grant dev.bob2142.mobile_productivity_app android.permission.POST_NOTIFICATIONS
adb shell appops set dev.bob2142.mobile_productivity_app SCHEDULE_EXACT_ALARM allow
```

## Assumption in effect (locked pre-build)

"Google sync" = the app reads/writes the phone's system calendar provider via device_calendar_plus; the OS-level Google account performs actual Google Calendar sync. No GCP/OAuth code exists in v1.

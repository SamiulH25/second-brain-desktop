# Second Brain — Future Features Audit & Plan (2026-08-31)

> Snapshot at `9ae2307` (system overview + mermaid). Re-audited against ARCHITECTURE v0.2 + IMPLEMENTATION_PLAN phases 0–5. Previous snapshot `f649f0e` kept for history; this is the delta since `e8f468c` + `f51998c`.

---

## 1. Where we are (honest) — delta since f649f0e

| Plan phase | Before (`f649f0e`) | Now (`9ae2307`) | Evidence now |
|---|---|---|---|
| **P0 Skeleton** | ~70% drift unused | **~85%** drift *scaffolded* not wired | `core/db/app_db.dart:10` tables `notes/assets/edges/handwritings/sync_log/fts_notes` + `app_db.g.dart` generated, `VaultIndexer` `core/db/vault_indexer.dart:11` with `syncFromVault()` + `providers.dart:19` Riverpod providers exist — but `features/notes/notes_page.dart:280` `filtered` still linear `Directory.list` scan + `watchNotes()` polling, not `db.watchAllNotes()`. `VaultConfig` `core/config/vault_config.dart:23` correctly seeds `~/SecondBrain`. `blake.dart:7` still `sha256.substring(0,16)` stub. |
| **P1 Links/Graph/Files** | ~80% no edges table | **~86%** edges DB exists + graph co-occurrence | `vault_indexer.dart:40` writes `wikilink`+`tag` edges, `app_db.dart:167` `replaceEdges`/`edgesFor`/`backlinksFor`, `graph_page.dart:112` tag co-occurrence added, `scanAssets`+`findOrphans` used. **Still missing**: UI reads `vault.dart` live scan not `edges` table, no FTS, `GroupedList` `features/notes/widgets/grouped_list.dart:1` is path-group not date/tag. |
| **P2 Handwriting v0** | ~75% Noop on Android | **~82%** capture+queue+ink partial | `ocr.dart:124` `TesseractOcr` isolate ok, `ocr_queue.dart:14` dedupe+`recoverPending`+`onQueueDrained`, `OcrSidecar` sidecar `.ocr.json` + `vault.dart:255` sidecar I/O, `capture_service.dart:13` now `image_picker`+`image_cropper`+`permission_handler` with crop to 2048w, `pickMultipleImages` fallback to `file_picker`. **Still missing**: `MlkitOcr` `ocr.dart:180` stub returns null (no `google_mlkit_text_recognition` wiring), no `LANG`/`--oem 1 --psm 6` tuning, no `handwriting` table populate for FTS, PDF still `![[asset]]` only. |
| **P3 Sync hardening** | ~15% no client | **~55%** client exists, server conflict | `core/sync/sync_service.dart:14` `SyncService` with `dio` pull/push, `flutter_secure_storage` url/token, `lastSeq` in `SharedPreferences`, `pair()`/`testConnection()`/`pull()`/`push()` batch 50 `sync_service.dart:122`, 409→conflict file `sync_service.dart:132`, WS `/sync/stream` `sync_service.dart:153`, 30s poll `sync_service.dart:177`. Server `server/src/main.rs:58` push now saves `notes_history`, conflict detection + writes `*.conflict-*` `main.rs:86`, atomic `tmp` rename `main.rs:92`, `vault.rs:4` watcher debounced 200ms. **Still missing**: chunked `PUT /vault/file` streaming (OOM >50MB), ETag, rate-limit, outbox retry not wired to UI, `sync_log` outbox inserted but never drained on retry, WS auth via header not subprotocol. |
| **P4 Polish** | ~40% | **~52%** split started, analyze clean | `shared/theme.dart` + `responsive.dart` (<600 bottom nav), `features/notes/widgets/` extracted `grouped_list.dart`/`note_list.dart`/`search_bar.dart` (monolith down from 3561→3677 lines but still monolith), `window_manager` guarded `main.dart:13`, `flutter analyze` 84 issues (0 errors, 2 warnings on `app_db.dart:79` FTS `isVirtual`), `cargo test` 0 tests (server has no tests). **Still missing**: monolith split `<600` lines, LaTeX gating, orphan quick-fix, `linux/CMakeLists.txt` deb, Android manifest perms, CI. |
| **P5 S-Pen / Vector Ink** | 0% | **~35%** canvas+doc done, not integrated | `features/ink/ink_canvas.dart:72` `InkCanvas` with `perfect_freehand` dep, `InkStroke`/`InkDocument` JSON `assets/*.ink.json`, pressure, S-Pen button → eraser, palm rejection, `RepaintBoundary` + coalesce `ink_canvas.dart:174`, `exportInkPng()` `ink_canvas.dart:293`, `handwritten_note_page.dart:13` tablet page with debounced 800ms save, `vault.copyAsset` for png+ink.json. **Still missing**: wiring into main `notes_page` capture FAB (only `_createHandwritten` sheet), no `.ink.json` asset indexing for sync (treated as generic asset), no tilt, no pressure curve tuning. |

**Overall MVP usable daily?** Yes for single-device typed + photo notes + S-Pen ink + OCR (Linux). Two-device sync now *possible* but not safe for >50 notes or large PDFs (no chunked upload, outbox not drained). Android-primary still limited by `MlkitOcr` stub.

`flutter analyze` `9ae2307`: 84 infos, 2 warnings (FTS `override_on_non_overriding_member`), 0 errors. `cargo test`: 0 passed. `app/test/` has `db_test.dart` (FTS+edges) + `vault_test.dart` (frontmatter quotes) + `widget_test.dart` (smoke) — not run in CI.

---

## 2. Deficit inventory (by arch contract) — current

### 2.1 Vault is truth — DB scaffolded but not authoritative
- **DB not wired**: `VaultIndexer`/`appDbProvider` never used in `notes_page.dart:197` (`watchNotes()` is `vault.watchNotes()` not `db.watchAllNotes()`). App still scans disk per filter; `filtered` `notes_page.dart:280` recomputes `ocrTextCache` per note. Works for ~500 notes but no reactive FTS ranking.
- **frontmatter**: `vault.dart:320` `_buildContent` manual YAML dump still not using `yaml` writer; quoting handles `:`/`#`/`[` but not multiline `|` or `'` edge. `vault_test.dart` now covers `Meeting: 10:00 #todo` — good, but not multiline.
- **hash**: `blake.dart:7` `sha256.substring(0,16)` still mismatched with server `blake3::hash` `main.rs:80`; rename detection will diverge. Needs `crypto`→`blake3` or documented as intentional stub with migration.
- **git**: `core/vault/git.dart:12` `VaultGit` class exists (init + debounced 2s commit) but never instantiated — no `ensureInit()` on vault create, no `scheduleCommit()` on `_save()` `notes_page.dart:316`.

### 2.2 Capture
- `capture_service.dart:13` now handles `image_picker`+`crop`+`permission_handler` + fallback — good. But `notes_page.dart:400` `_pickPhoto()` still uses raw `FilePicker` multi-pick (bypasses `CaptureService` for handwriting). `pickAndCropPhoto(maxWidth:2048)` ok but no EXIF rotation fix, no thumbnail, no `width/height` into `assets` DB (`vault_indexer.dart:63` leaves hash empty, no dimensions).
- Assets `assets/YYYY/MM/DD/<ulid>.ext` good, but `vault_indexer.dart:63` `hash=''` — no content hash, so sync rename dedup fails for assets.

### 2.3 Handwriting
- Tesseract proven but brittle: `ocr.dart:159` runs `tesseract input outBase -c tessedit_create_hocr=0` with no `--oem 1 --psm 6` or `LANG`, temp file `${imagePath}.ocr.<us>.txt` not cleaned on failure. Isolate `Isolate.run` ok but `check` in isolate repeats.
- Android: `MlkitOcr` `ocr.dart:217` `_createRecognizer()` always returns null — TODO stub. `createOcr()` `ocr.dart:232` returns `MlkitOcr` on Android but it is Noop. Need conditional import `google_mlkit_text_recognition` or remove dep.
- No `handwriting` table write: `OcrQueue` writes sidecar `.ocr.json` but never `db.upsertHandwriting`. FTS `rebuildFts` expects `ocrByPath` map from sidecars, but `VaultIndexer.syncFromVault()` default `{}` so FTS never includes OCR text.
- Sidecar cache `ocrTextCache` `notes_page.dart:60` refreshed on watcher but rescanned per `filtered` call.

### 2.4 Graph
- Force sim `graph_page.dart:155` still O(n²) repulsion every tick, `AnimationController` 16s repeat. No cap/virtualization beyond filtered list; janky >80 nodes. No `Isolate` layout, no PageRank sizing (node `r` is `links.length` only). No manual edge creation, no path highlight.
- Filters `graph_page.dart:135` still `all/handwritten/physics` hard-coded; spec wants dynamic tags + `source:` + path chips from actual `notes.tags`. Tag co-occurrence now added but not toggleable.

### 2.5 Sync — largest remaining gap (but narrowed)
- **App**: `SyncService` exists but `notes_page.dart:147` `_initSync` only `pull()` on start; no `startPolling()`/`connectWs` called, no `lastSeq` UI, no offline queue drain, `push()` called nowhere except manual `Sync now` in settings `notes_page.dart:998`. `outboxCount()` exists but not shown. `deviceId` ulid not sent as `device_id` vs `deviceId` mismatch (`sync_service.dart:126` sends `device_id`, server expects `device_id` optional `main.rs:57` — ok but inconsistent).
- **Server**: still no `assets`/`edges` tables in `db.rs:3` (only `sync_log`+`notes_history`), no chunked/streaming `PUT /vault/file` (`main.rs:107` `read()` loads whole file), no per-device token, no rate-limit, `pull_since LIMIT 200` no pagination cursor, `insert_change` ignores `_seq` param.
- **Pairing**: `pairing_page.dart:6` QR via `mobile_scanner` + `secondbrain://` parsing `pairing_page.dart:56` works, but no `qr_flutter` generation on server, no deeplink `AndroidManifest` `secondbrain://`.

### 2.6 Search
- `filtered` `notes_page.dart:280` still linear `hay.contains(q)` with `ocrTextCache` join; `db.searchFts` `app_db.dart:118` exists but unused, `VaultIndexer.search` never called. No diacritics folding, no incremental index (rebuildFts deletes all).

### 2.7 Editor
- `notes_page.dart` still 3677 lines monolith (was 3561 at `f649f0e`). `ResponsiveBuilder` not extracted — `build` `notes_page.dart:1106` has `if (isPhone) return _buildPhoneScaffold`. Widgets `note_list.dart`/`grouped_list.dart`/`search_bar.dart` extracted but editor body still inline. `KeyboardListener` + `CompositedTransformFollower` for autocomplete `notes_page.dart:539` still desktop-only; Android IME not tested.
- Math: `flutter_math_fork` preview exists but no gating (`math` tag or `$` heuristic) and no error boundary for bad LaTeX — will throw.

### 2.8 Packaging & QA
- No `linux/CMakeLists.txt` tweaks, no `app/build/linux` deb, no `android/app/src/main/AndroidManifest.xml` scoped storage perms, no CI (`flutter build apk` / `cargo build --release`), `drift_dev` `build_runner` generated `app_db.g.dart` checked in but not CI-verified, tests exist but not run (0 server tests, 3 app tests).

---

## 3. Proposed ordering — what to build next (value × risk) — updated

### Now (next 1–2 weeks) — make single-device rock solid before two-device

1. **Wire Drift+FTS (WS-A) — 1–2d** — *highest leverage*
   - In `notes_page.dart`, replace `vault.watchNotes()` with `ref.watch(vaultIndexerProvider)` + `db.watchAllNotes()` stream; `filtered` → `db.searchFts(query)` when `query.isNotEmpty`. Pass `ocrByPath` from `readOcrSidecars` into `indexer.syncFromVault()`.
   - Fix `blake.dart:7` to document stub or add `blake3` Dart package; ensure server/client hash parity.
   - Wire `VaultGit`: `ensureInit()` in `VaultConfig.resolve()` first-run, `scheduleCommit()` on `_save()`/`_pickPhoto()`/`_save` handwritten.
   - Acceptance: `~/flutter/bin/flutter test` passes, search finds OCR text via FTS, `git log --oneline vault` shows auto-commits.

2. **Split the monolith (tech debt) — 1d**
   - Extract `features/notes/widgets/note_editor.dart` (desktop paper + inspector), `phone_editor.dart`, `inspector.dart`, `connections_footer.dart`. `notes_page.dart` → <700 line orchestrator with `ResponsiveBuilder`. Keeps adaptive from regressing.
   - Add widget test: pump at 1280 and 390, assert rail vs bottom nav.

3. **Android OCR + capture polish (WS-C) — 1–2d**
   - Implement real `MlkitOcr` via conditional import (`if (dart.library.io)` + `google_mlkit_text_recognition`) or drop dep and use `NoopOcr` with docs. Branch `createOcr()` only when `Platform.isAndroid`.
   - Route `_pickPhoto` through `CaptureService.pickMultipleImages`/`pickAndCropPhoto` consistently; add EXIF rotation via `image` package; write `width/height` into `Assets` table in `vault_indexer.dart:63`.
   - Tune Tesseract: `tesseract input outBase --oem 1 --psm 6 -l eng` + clean `%outBase.txt`.

4. **Server + Sync hardening (WS-D) — 3–4d**
   - Client: call `startPolling()` after `isPaired()`, wire `push()` on debounced vault change (200ms) + on resume, drain `syncLogs` outbox on reconnect.
   - Server: add `assets`/`edges` tables to `db.rs:3`, chunked streaming for `GET /vault/file` (range + ETag), pagination for `pull_since`, per-device token table. Fix `blake3` parity.
   - Pairing: document `secondbrain://` QR generation (`qr_flutter` on app shows current pairing), add `AndroidManifest` intent-filter.

### Next (weeks 3–4) — polish before S-Pen v1

5. **Packaging — 1d**
   - Linux: `flutter build linux --release` + `fpm -s dir -t deb` + `.desktop`, server `systemd` unit + `docker-compose.yml`. Android: `flutter build apk --release` test on S6 Lite for scoped storage `getExternalStorageDirectory`.

6. **Graph v2 — 1–2d**
   - Cap sim to 200 nodes, `Isolate.run` for layout, PageRank sizing, dynamic filter chips from `notes.tags` set, manual edge drag-to-link, tag co-occurrence toggle.

7. **Vector ink v1 (P5) — 2–3d**
   - Wire FAB → `HandwrittenNotePage` as default on tablet, treat `.ink.json` as asset with `mime=application/json` in indexer, sync as generic asset (no protocol change). Pressure curve tuning for S6 Lite 4096 levels.

### Later (after sync stable)

8. **Server TrOCR/Marker (optional) — 3d** Python sidecar `marker` → `PUT /handwriting` → WS push, gated by `OCR privacy` toggle.

---

## 4. Small but high-leverage fixes (do with drift PR, 1–2h)

- [ ] `vault.dart:320` replace manual `_buildContent` with `yaml` writer or add test for multiline `|` values.
- [ ] `blake.dart:7` swap `sha256.substring(0,16)` → real `blake3` or document mismatch in `ARCHITECTURE.md` §3.
- [ ] `vault_indexer.dart:63` compute asset hash via `blake3FileAsync` (stream 1MB chunks) not empty.
- [ ] `ocr.dart:159` add `--oem 1 --psm 6 -l eng` + delete temp on both success/failure.
- [ ] `mlkit` stub `ocr.dart:217` either implement conditional import or remove `google_mlkit_text_recognition` from `pubspec.yaml:29`.
- [ ] `VaultConfig.resolve()` seed `~/SecondBrain` from repo `vault/` *once* (copy sample notes if empty) — currently creates empty README.
- [ ] `app_db.dart:79` FTS `isVirtual` warnings — add `// ignore: override_on_non_overriding_member` or upgrade `drift`.
- [ ] `notes_page.dart:280` switch `filtered` to `ValueNotifier` + `db.searchFts` after drift wired.

---

## 5. Decisions to lock (5 min, then unblocked)

| # | Question | Recommendation + status |
|---|----------|-------------------------|
| 1 | Vault location | `~/SecondBrain` (home) — done `vault_config.dart:13`. Seed from repo `vault/` on first run if empty — TODO. |
| 2 | Server host | `bobtop` Linux canonical for dev; document Pi/NAS `docker-compose.yml` — TODO docs. |
| 3 | OCR privacy | On-device by default (Tesseract/MLKit), server TrOCR opt-in — `OcrQueue` already on-device only, server sidecar not started. |
| 4 | Auth | Token + Tailscale (LAN) — `SYNC_TOKEN` env `main.rs:25` ok. Per-device token table TODO. |
| 5 | Git | Yes — `VaultGit` exists but not wired; toggle in Settings TODO. |
| 6 | Math | Lazy-gate: render LaTeX only if body contains `$` or tag `math` + error fallback — TODO `flutter_math_fork` guard. |

---

## 6. Effort map (rough, single dev) — updated

| Bucket | Days | Depends | Done? |
|---|---:|---|---|
| Drift+FTS+blake3 wiring | 1–2 | none | scaffold done, wiring todo |
| Monolith split | 1 | drift wiring | 10% (3 widgets) |
| Android OCR/crop | 1–2 | drift optional | 60% (service done, Mlkit stub) |
| Vault git wiring | 0.5 | none | 0% (class done) |
| Sync client+server hardening | 3–4 | drift | 55% (client+conflict done) |
| Packaging (linux deb + apk) | 1 | sync optional | 0% |
| Graph v2 | 1–2 | edges table | 30% (co-occurrence done) |
| Vector ink wiring | 1–2 | capture | 35% (canvas done) |
| TrOCR sidecar | 3 | sync | 0% |

Critical path to “two-device safe”: **wire drift+FTS → fix hash+git → call `startPolling()`+outbox drain → packaging** ≈ 5–7 days (down from 10–12).

---

## 7. What prototype validated vs. what to ignore (reaffirmed)

Keep: single paper, sheets for Map/Files, inline HandwrittenCard `notes_page.dart:400` embeds `![[assets/...]]`, Connections footer, search+pills, dark Yaru palette via `AppColors`. Ignore: HTML window chrome, Tailwind tokens — Flutter Material 3 is source.

---

## 8. Next command

```bash
~/flutter/bin/flutter test               # vault + fts + widget
~/flutter/bin/flutter analyze
cargo test --manifest-path server/Cargo.toml
~/flutter/bin/flutter build linux --release && ./app/build/linux/x64/release/bundle/second_brain
cargo run --manifest-path server/Cargo.toml -- --vault ~/SecondBrain --port 2718
```

Then start with bucket 1: wire `VaultIndexer` into `NotesPage` (replace `vault.watchNotes()` with `db.watchAllNotes()` + `searchFts`), fix `git.dart` wiring.

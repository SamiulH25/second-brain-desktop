# Second Brain — Future Features Audit & Plan (2026-08-30)

> Snapshot at `f649f0e` (phone adaptive). Audited against ARCHITECTURE v0.2 + IMPLEMENTATION_PLAN phases 0–5.

---

## 1. Where we are (honest)

| Plan phase | Status | Evidence |
|---|---|---|
| **P0 Skeleton** | **~70%** | `flutter create` done, vault file I/O + frontmatter round-trip works, watcher via `watcher`, config via `VaultConfig` (~/SecondBrain → dev fallback). **Missing**: drift not yet used (DB is `.secondbrain/db.sqlite` empty), no FTS, no Riverpod providers, editor is raw TextFields not drift-backed. |
| **P1 Links/Graph/Files** | **~80%** | Wikilink `[[ ]]` + `#tag` parsing in `vault.dart`, autocomplete (wiki+tag via Overlay), `GraphPage` CustomPainter with force sim + filters + pan/zoom/drag, `scanAssets` + `findOrphans`, files tab. **Missing**: `edges` table, backlinks are live scan not indexed, no tag co-occurrence edges, no FTS, GroupedList is file-path grouping only (not date/tag groups). |
| **P2 Handwriting v0** | **~75%** | `OcrSidecar`/`OcrStatus` + `.ocr.json` sidecar, `TesseractOcr` isolate + `NoopOcr` fallback, `OcrQueue` dedupe/recoverPending, `_HandwrittenCard` real sidecar + Copy/Re-run/Accept/Edit, search includes `ocrTextCache`. **Missing**: `MlKitOcr` Android impl, image crop, multi-page stitching, `handwriting` drift table, server TrOCR queue, PDF text extraction (currently just creates note with `![[asset]]`). |
| **P3 Sync hardening** | **~15%** | Rust server exists: Axum `GET /health`, `/sync/pull?since`, `/sync/push`, `/vault/file`, `WS /sync/stream`, Bearer auth (dev-token bypass), `notify-debouncer-mini` watcher, `sync_log` + `notes_history` sqlite tables. App has `dio`+`web_socket_channel` deps but **no sync client** (`core/sync/` empty), no `syncEnabled` wiring beyond toggle, no pairing QR, no conflict UI, no outbox. |
| **P4 Polish** | **~40%** | Desktop rail+list+center paper+inspector + resizable sidebar + window_manager, phone adaptive (`responsive.dart` <600 bottom nav + FAB, Edit/Preview tabs, inspector sheet), `flutter_math_fork` preview, theme tokens (`AppColors`), `flutter_analyze` clean (46 infos), `build linux` ok. **Missing**: split preview toggle polish, orphan quick-fix, bulk import, LaTeX gating, Linux deb/Flatpak, Android APK CI, real tests (only default widget_test). |
| **P5 S-Pen / Vector Ink** | **0%** | Not started. No `perfect_freehand`, no `.ink.json`, no pressure/tilt handling. |

**Overall MVP usable daily?** Yes for single-device typed + photo notes with OCR search on Linux. Not yet safe for two-device or Android-primary.

---

## 2. Deficit inventory (by arch contract)

### 2.1 Vault is truth — still filesystem-direct
- **drift unused**: `core/db/` empty. All queries are `Directory.list` scans + in-memory filter. Works for ~500 notes but no FTS, no reactive streams, no migrations.
- **frontmatter**: `_buildContent` manual YAML dump (not using `yaml` writer); round-trip not tested with quotes/colons.
- **hash**: `sha256.substring(0,16)` not `blake3` as spec. Rename detection will misfire.
- **git**: no `git init` + auto-commit on save (open question 6).

### 2.2 Capture
- `file_picker` only; no `image_picker`/`camera`, no `crop_your_image`, no `pdf_text` extraction, no EXIF rotation, no permission handling (Android 13+ scoped storage).
- Assets stored `assets/YYYY/MM/DD/<ulid>.ext` ok, but no thumbnail, no width/height, no `assets` DB row.

### 2.3 Handwriting
- Linux Tesseract proven but brittle (relies on `tesseract` binary on PATH, no `LANG` config, no `--oem 1 --psm 6` tuning).
- Android: import `ocr.dart` will use `NoopOcr` (always empty) — need `google_mlkit_text_recognition` wiring + `createOcr()` branching on `Platform.isAndroid`.
- No `handwriting` table, no `ocrBoxes` overlay in editor (boxes fetched but only shown as chips).
- Sidecar is `.ocr.json` next to asset — good, but spec also wants `handwriting` DB for FTS.

### 2.4 Graph
- Force sim is CPU-bound (`_tick` every frame, O(n²) repulsion, caps at 200 nodes but still janky >80). No virtualization, no PageRank sizing, no tag-co-occurrence edges, no manual edge creation, no path highlighting.
- Filters limited to `all/handwritten/physics`; spec wants dynamic tag/path filters + `source:` filter.

### 2.5 Sync — largest gap
- **App**: `core/sync/` empty, no `SyncService`, no `dio` pull/push, no WS listener, no `lastSeq` in `SharedPreferences`, no `flutter_secure_storage` for `serverUrl+token`, no background retry, no `outbox` drift table.
- **Server**: CORS permissive ok for LAN, but no rate limit, no chunked asset upload (`PUT /vault/file` would OOM on >50MB PDFs), no `GET /vault/file?path` streaming + ETag, no `notes_history` write in `push` handler, no conflict detection (only blind upsert), no `migrate` for `assets`/`edges` tables.
- **Pairing**: no QR (`mobile_scanner` + `qr_flutter`), no `secondbrain://` deeplink.

### 2.6 Search
- `filtered` is linear scan + string contains; spec wants FTS5 (`fts_notes`) including `ocr_text`. No ranking, no diacritics folding, no incremental index.

### 2.7 Editor
- `notes_page.dart` is 3561 lines monolith (violates “bore” and maintainability). Desktop + phone share same State with `if (isPhone) return …` branching — will rot.
- `KeyboardListener` + `CompositedTransformFollower` for autocomplete works on desktop but not tested with Android IME; no debounced save conflict with autocomplete.
- Math: `_MathPreview` renders via `flutter_math_fork` + `flutter_markdown` but no gating (`math` tag heuristic) and no error boundary for bad LaTeX.

### 2.8 Packaging & QA
- No `linux/CMakeLists.txt` tweaks for AppImage/deb, no `android/app/src/main/AndroidManifest.xml` vault permission, no CI (`flutter build apk` / `cargo build --release`), no `drift_dev` build_runner generated files, no unit/widget/integration tests (single `widget_test.dart` is smoke).

---

## 3. Proposed ordering — what to build next (value × risk)

### Now (next 2–3 weeks) — make single-device rock solid before sync
1. **Drift + FTS5 foundation** (WS-A) — 2–3d
   - Create `core/db/app_db.dart` (drift 2.23): `notes`, `assets`, `edges`, `handwriting`, `sync_log`, `fts_notes` (FTS5 + triggers). Generate via `build_runner`. Vault watcher writes to DB, `filtered` reads from `watchNotes()` stream. Deletes soft? Keeps `vault` canonical, DB is derived but app reads DB for speed.
   - Add `blake3` (`crypto` → `blake3` via `cryptography` or pure dart) for note/asset hash; store in DB for sync rename detection.
   - Acceptance: `flutter analyze` + `flutter test` (frontmatter round-trip, hash, FTS).

2. **Split the monolith** (tech debt) — 1d
   - Extract `features/notes/widgets/` : `note_editor.dart` (desktop), `phone_editor.dart`, `phone_list.dart`, `inspector.dart`, `search_bar.dart`. `notes_page.dart` becomes thin orchestrator (<600 lines) with `ResponsiveBuilder`. Keeps adaptive from regressing.

3. **Android OCR + capture polish** (WS-C) — 2d
   - Add `google_mlkit_text_recognition` + `image_picker` + `crop_your_image` + `permission_handler`. Implement `MlKitOcr`, branch `createOcr()` on `Platform.isAndroid`. Request `CAMERA`/`PHOTOS` at capture, crop to 1600w, fix EXIF rotation, wire `file_picker` fallback. Test on real Android (photo → pending → transcribed).

4. **Tests + vault git** — 1d
   - `dart test` for `vault.dart` (scan/create/update, frontmatter quoting edge cases), `ocr.dart` (empty image), `graph` (edge dedupe). Add `git init` + auto-commit on `_save` (libgit2 via `process: git` first, later `git2dart`); toggle in Settings. Widget test: pump `NotesPage` at 1280 and 390 widths, assert bottom nav vs rail.

### Next (weeks 4–6) — enable safe two-device when user opts in
5. **Sync client v0** (WS-D)
   - `core/sync/sync_service.dart`: `pair(url, token)` → `flutter_secure_storage`, `pull(since)` → apply to vault (write files), `push(dirty)` → `dio POST /sync/push` with `blake3` + `deviceId` (ulid), `watchNotes` → debounce 200ms → queue. Persist `lastSeq`. Offline: write to `sync_log` outbox, retry on resume + 30s + WS push.
   - Server hardening: chunked `PUT /vault/file` (stream → temp → atomic mv), ETag, `notes_history` insert on push, conflict detection: if incoming `hash` != current server hash and `updated` < server `updated` → return `409` + server body; client writes `*.conflict-*.md` + banner.
   - Pairing UI: `features/sync/pairing_page.dart` with QR scanner (`mobile_scanner`) + manual token entry + “Test connection”.

6. **Packaging**
   - Linux: `flutter build linux --release`, deb via `fpm`, `.desktop` + icon, systemd unit for server. Android: `flutter build apk --release`, sign, test on Samsung S-device for file access.

### Later (after sync stable) — differentiators
7. **Graph v2 + manual edges**: tag co-occurrence edges, drag-to-link, path highlight, filter chips from actual tags (not hard-coded `physics`), cap sim + use `Isolate` for layout.
8. **Vector ink (P5)**: `perfect_freehand` canvas, `.ink.json` asset, S-Pen pressure/button → eraser, export PNG for OCR sidecar. No sync protocol change.
9. **Server TrOCR / Marker** (optional): Python sidecar `marker` → `PUT /handwriting` → WS push; gated by `OCR privacy` setting (on-device only by default).

---

## 4. Small but high-leverage fixes (do with drift PR)
- Replace manual `_buildContent` yaml dump with `package:yaml` writer or test quoted strings (`title: "Meeting: 10:00 #todo"` currently may break).
- Swap `sha256.substring(0,16)` → `blake3` hex (add `blake3` dart dep or keep `crypto` but document mismatch).
- Make `VaultConfig.resolve()` seed `~/SecondBrain` from repo vault *once* (copy, not alias) — current alias to `/home/bob2142/dev/second-brain/vault` will surprise users after install.
- `window_manager` import is still non-`kIsWeb` safe — guard with `if (!kIsWeb && (Platform.isLinux…))` and `analysis_options` ignore.
- `watchNotes()` currently adds every 250ms scan — switch to DB stream after drift.
- `filtered` currently rescans `ocrTextCache` per note — after FTS, keep cache for inline highlight but not search.

---

## 5. Decisions to lock (5 min, then unblocked)
| # | Question | Recommendation |
|---|----------|----------------|
| 1 | Vault location | `~/SecondBrain` (home) — git-friendly, single sync root. Keep repo `vault/` as seeded example copied on first run if `~/SecondBrain` empty. |
| 2 | Server host | This Linux (`bobtop`) as canonical for dev; document Pi/NAS as `docker-compose.yml` alternative. |
| 3 | OCR privacy | On-device by default (Tesseract/MLKit), server TrOCR opt-in with explicit toggle + model download progress. |
| 4 | Auth | Token + Tailscale (token for LAN, Tailscale avoids port forward). `SYNC_TOKEN` in `.env` + QR. |
| 5 | Git | Yes — `git init` on vault create + auto-commit on save (debounced 2s), `.gitignore` already ignores `.secondbrain/db.sqlite`. Add Settings toggle. |
| 6 | Math | Lazy-gate: render LaTeX only if body contains `$` or tag `math` — already mostly there; keep `flutter_math_fork` but add error fallback (show raw). |

---

## 6. Effort map (rough, single dev)

| Bucket | Days | Depends |
|---|---:|---|
| Drift+FTS+blake3 | 2–3 | none |
| Monolith split | 1 | none |
| Android OCR/crop | 2 | drift optional |
| Tests+git | 1 | none |
| Sync client+server hardening+pairing | 5–7 | drift |
| Packaging (linux deb + apk) | 1–2 | sync optional |
| Graph v2 | 2 | edges table |
| Vector ink | 4–6 | capture |
| TrOCR sidecar | 3 | sync |

Critical path to “two-device safe”: drift → sync → packaging ≈ 10–12 days.

---

## 7. What prototype validated vs. what to ignore (reaffirmed)
Keep: single paper, sheets for Map/Files, inline HandwrittenCard, Connections footer, search+pills, dark Yaru palette via `AppColors`. Ignore: HTML window chrome, Tailwind tokens — Flutter Material 3 is source (already aligned).

---

## 8. Next command

```bash
flutter pub add blake3 drift_dev --dev  # if not present
dart run build_runner build --delete-conflicting-outputs
flutter analyze && flutter test
cargo run -p second-brain-server -- --vault ~/SecondBrain --port 2718
```

Then start drift PR — it unblocks everything downstream.

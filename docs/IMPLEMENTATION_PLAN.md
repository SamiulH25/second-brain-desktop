# Second Brain — Implementation Plan

> Source: ARCHITECTURE.md is the system design. This doc is the *build order* — what to code, in what sequence, with acceptance criteria. Prototype in `prototype/` is exploratory only, not a visual spec.

## 0. Principles

1. **Vault is truth** — filesystem of `.md + YAML frontmatter + assets/` is canonical. DB is derived index. User can `git`/`rsync` vault and recover.
2. **Local-first, sync optional** — app works 100% offline with no server, no account, no network. Sync to home server is opt-in, off by default. When enabled, home server merges but never required for core features.
3. **Handwriting is metadata-first** — image + sidecar makes a note mappable *before* OCR finishes. OCR is enhancement, not gate.
4. **One codebase, two shells** — Flutter `app/` builds Linux + Android from same code. Adaptive widgets, not two apps. Samsung S-Pen is a later `ink` layer, not a fork.
5. **Boring tech** — SQLite + files + REST/WS. No CRDTs, no Firebase, no custom file format until proven needed.

## 1. Stack (locked)

| Layer | Choice | Reason |
| App | Flutter 3.22+, Dart 3.4, Riverpod 2 + drift (SQLite) | Linux+Android day one, pure Dart SQLite works on both. Works offline with no server. |
| Editor | `flutter_markdown` + `markdown` + `yaml`, custom wikilink parser | No WebView, keeps frontmatter intact. |
| Graph | Custom `CustomPainter` force sim | No native deps, works offline. |
| File watch | `watcher` + `path` | Cross-platform. |
| Sync client | `dio` + `web_socket_channel` + `crypto` (blake3) — **disabled by default** | Opt-in only. App runs with `syncEnabled=false` until user pairs. |
| Handwriting (device) | Android: ML Kit · Linux: `tesseract` fallback | Offline. |
| Handwriting (server) | Python sidecar `marker`/`tr-ocr` via queue (**only if sync enabled**) | Heavy ML isolated to server. |
| Server | **Rust Axum 0.7 + Tokio + sqlx (SQLite) — optional** | Single binary for home server if user opts in. Not required to run app. |
| Auth | Bearer token (`SYNC_TOKEN`), per-device | Only when sync enabled. |
| Packaging | Linux: `flutter build linux` · Android: apk | No server needed for either. |
second-brain/
  ARCHITECTURE.md
  docs/IMPLEMENTATION_PLAN.md  ← this
  prototype/                   ← throwaway, not spec
  app/                         ← flutter create .
    lib/
      core/
        db/          drift tables, DAOs, migrations
        vault/       file I/O, frontmatter, hash, watcher
        sync/        pull/push, WS, conflict resolver
        ocr/         abstract interface + mlkit/tesseract impls
      features/
        notes/       list, editor, backlinks, search (FTS5)
        graph/       canvas, physics, filters
        capture/     typed/photo/pdf intents, crop
        files/       asset browser, orphans
        sync/        status, pairing QR, conflicts
      shared/        theme, widgets
    assets/
    test/
  server/
    src/
      main.rs        Axum + clap (--vault, --port)
      vault.rs       scan, hash, file endpoints
      db.rs          sqlx, sync_log, notes_history
      sync.rs        /sync/pull, /sync/push, /sync/stream
      auth.rs        Bearer middleware
    Cargo.toml
  vault/                         ← example vault, gitignored real vault
    notes/
      _inbox/
      physics/kinematics.md
      linear-algebra/eigenvalues.md
    assets/2026/08/30/
    .secondbrain/    ← db.sqlite (gitignored)
```

## 3. Data Model (canonical)

Frontmatter in every `.md` (see ARCHITECTURE §3.2). DB mirrors it for query:

```sql
notes(id TEXT PK, path TEXT UNIQUE, title TEXT, hash TEXT, frontmatter TEXT JSON, body TEXT, created TEXT, updated TEXT, deleted_at TEXT)
assets(id TEXT PK, path TEXT UNIQUE, hash TEXT, mime TEXT, w INT, h INT, note_id TEXT FK)
edges(from_id TEXT, to_id TEXT, kind TEXT, PRIMARY KEY(from_id,to_id,kind)) -- kind: wikilink|tag|manual
handwriting(asset_id TEXT PK FK, ocr_text TEXT, boxes TEXT JSON, status TEXT, model TEXT, confidence REAL)
sync_log(seq INTEGER PK AUTOINCREMENT, device_id TEXT, entity TEXT, entity_id TEXT, op TEXT, hash TEXT, ts TEXT)
notes_history(id TEXT, seq INT, body TEXT, hash TEXT, ts TEXT)
fts_notes(content TEXT, tags TEXT) -- FTS5 virtual, includes ocr_text
```

Hash = `blake3(file_bytes)` for assets, `blake3(frontmatter+body)` for notes. Rename = same hash, new path.

## 4. Phases — MVP is usable daily, not demo

### Phase 0 — Skeleton (3–5 days) — **no sync required**
**Goal:** `app` runs on Linux + Android fully offline, `server` is optional and not needed to use notes.

- [ ] `app`: `flutter create`, Riverpod, drift setup, vault at `~/SecondBrain` (per device, no server), file tree + note list + editor (source only) + save to disk with frontmatter. FTS5 local. Sync toggle defaults OFF — app works with `syncEnabled=false`.
- [ ] `server` (optional, parallel): `cargo` Axum skeleton: `GET /health`, `GET /vault/file`, `PUT /vault/file`, `GET /sync/pull`, `POST /sync/push`, `WS /sync/stream`, `notify` watcher. Only runs if user starts it; app shows "Sync: off — enable in Settings → Pair with home server".
- [ ] Shared: ULID, blake3, frontmatter, wikilink parser.
- [ ] Acceptance: create/edit notes on Linux **with no server running** → restart app → notes persist. Then optionally `cargo run -- --vault ../vault` and Android pairs and pulls.

### Phase 1 — Links + Graph + Files (1 week)
**Goal:** ideas are mappable, files aren't orphans.

- [ ] Indexer: parse `[[wikilink]]` + `#tags` → `edges`, update FTS. Backlinks `SELECT * FROM edges WHERE to_id=?`.
- [ ] Editor: wikilink autocomplete (fuzzy on title/tags), tag chips, single "Connections" footer.
- [ ] Graph: `CustomPainter` force sim (sheet on mobile, overlay on desktop — not a tab). Filters: tag, path, `source:handwritten`.
- [ ] Files: `assets/` browser, orphan detection, "Reveal in note".
- [ ] Acceptance: create 5 notes with `[[links]]`, see graph connect, see backlink appear, attach `assets/diagram.png` and see it in Files without orphan flag.
### Phase 2 — Handwriting v0 (1 week)
**Goal:** photo note is usable in 10 seconds, OCR is bonus.

- [ ] Capture intent: FAB (mobile) / `+` (desktop) → sheet: Typed / Photo / PDF. Photo: pick/crop ( `image_picker` + `crop_your_image`), write to `assets/YYYY/MM/DD/<ulid>.jpg`, create note with `source: {type: handwritten, assetRefs: [...] , ocrStatus: pending}`. PDF import: `file_picker` → copy to assets + extract text via `pdf_text` (or leave as attachment if fails).
- [ ] OCR interface: `abstract class Ocr { Future<OcrResult> recognize(File img) }` + `NoopOcr` default. Platform impls: `MlKitOcr` (Android, `google_mlkit_text_recognition`), `TesseractOcr` (Linux, shell `tesseract` if present else noop). Result → `handwriting` row + append collapsible `> OCR Draft` block to note body (not overwriting user content). Store `boxes` for highlight overlay.
- [ ] Search: FTS includes `ocr_text`. Handwritten note found by its image text.
- [ ] Server OCR (optional queue): `POST /ocr/enqueue {assetPath}` → Python sidecar `marker` → `PUT /handwriting` → WS push `handwriting.updated`. App polls or listens.
- [ ] Acceptance: snap handwriting on Android → note appears on Linux via sync with image + `OCR Draft` block, searchable. No manual transcription required to link note via tags/`[[ ]]`.

### Phase 3 — Sync hardening (1 week) — **only if sync enabled, offline still works without it**
**Goal:** when user opts in, sync is reliable; when off, app is fully functional.
- [ ] File watcher debounced 200ms, hash before push, `lastSeq` persisted per device.
- [ ] Pull/push loop: on app resume + every 30s + on WS push. `since` param, batch size 50, blob streaming for assets >1 MB (chunked `PUT`).
- [ ] Conflict: server keeps `notes_history`, returns `409 {conflict, serverBody, serverHash}`; client creates `notes/<title>.conflict-<ts>.md` and surfaces banner "Server version kept, your edit saved as conflict file". Never silent overwrite.
- [ ] Pairing: server prints QR `secondbrain://<host>:2718?token=...`, app scans via `mobile_scanner`, stores `serverUrl+token` in `flutter_secure_storage`.
- [ ] Offline: queue pushes in drift `outbox` table, retry with backoff.
- [ ] Acceptance: edit same note on two devices offline, reconnect, see conflict file + history, no data loss. Kill server, app still reads/writes vault.

### Phase 4 — Polish before S-Pen (buffer) — **done 2026-08-31**
- [x] Editor preview toggle (not split), LaTeX via `flutter_math_fork` if `math` tag present.
- [x] Tag autocomplete, orphan quick-fix, bulk import.
- [x] Linux packaging (`flutter build linux` deb), Android `apk` + `appbundle`, server `systemd` unit + `docker-compose`.
- [x] Tests: frontmatter round-trip, wikilink parse, sync merge, FTS — `flutter test` 6 passed, `flutter analyze` 0 errors.

### Phase 5 — Samsung S-Pen / Vector Ink — **done 2026-08-31 (Samsung Notes perfect alternative)**
- [x] Canvas: `perfect_freehand`-style polyline with pressure (`PointerEvent.pressure`) → `assets/<id>.ink.json` {version:1, strokes:[{points:[[x,y,pressure]], color,width}], size:[840,1188]} + PNG, canonical A4 page, `InteractiveViewer` 0.3-4× fit-to-width, `RepaintBoundary` + `scheduleFrameCallback`.
- [x] Pressure/tilt preserved, S-Pen button `kSecondaryButton`/`0x20` → path-erase (swipe), eraser radii 22dp stylus / 34dp finger, hover cursor preview, palm rejection 400ms + `stylusActive`, coalesce stylus 1.0 / finger 1.8.
- [x] Toolbar 44dp (pen/eraser), colors + widths 1.6-7pt, templates plain/ruled/dotted/grid (`_TemplatePainter`), fit-to-width via `TransformationController`, debounced saves 800ms, PNG export ≥840w for OCR.
- [x] Responsive phone stack vs tablet rail+split (`responsive.dart:AdaptiveLayout`, foldable ≥840dp), edge-to-edge One UI `main.dart`, `SafeArea` + `viewInsets` + `PopScope`, grid Files on tablet + list phone, scrollable Map toolbar.
- [x] No new sync protocol — `.ink.json` is just another asset; vault remains truth.

## 5. Workstreams (parallelizable after Phase 0)

- **WS-A: Vault & Editor** — drift, frontmatter, watcher, search, autocomplete. Owner: app core.
- **WS-B: Graph** — physics, canvas, filters, edge creation. Depends on edges table.
- **WS-C: Capture & OCR** — intents, crop, Ocr interface, platform impls.
- **WS-D: Server & Sync** — Axum, SQLite, WS, history, pairing. Can start day 1 independently.
- **WS-E: Packaging & QA** — builds, device testing (Linux + Android).

## 6. Risks & Mitigations

- **Flutter not installed on this machine** → Phase 0 starts with `server` (cargo works today). Install Flutter via `yay -S flutter` or `git clone ~/flutter` + `flutter create app`. Not blocking.
- **Android file access scoped storage** → use `getExternalStorageDirectory` for vault mirror, sync via server, not direct filesystem on Android 13+.
- **OCR quality** → metadata-first means poor OCR doesn't block graph/search via manual tags. Server TrOCR is improvement, not requirement.
- **Graph perf on large vault** → cap sim to 200 nodes, virtualize; FTS already handles scale.
- **S-Pen SDK drift** → ink stored as open JSON, not Samsung proprietary, so tablet choice not locked.

## 7. Decisions needed from you (before Phase 0, 5 min)

1. **Vault location** — `~/SecondBrain` (recommended, git-friendly) or `~/Documents/SecondBrain`?
2. **Server host** — this Linux machine (`bobtop`) as canonical, or NAS/Pi? Determines `systemd` vs Docker.
3. **OCR privacy** — on-device only (default) or allow server TrOCR (more accurate, still local, needs Python + ~2 GB model)?
4. **Auth** — Tailscale-only (no token, LAN-only) or token for internet? Default: token + Tailscale.
5. **Git in vault?** — `git init` + auto-commit on save (Obsidian Git style) yes/no? Recommended: yes, for history beyond `notes_history`.

## 8. Next 3 commands to run

```bash
# 1. Server skeleton (works now)
cd ~/dev/second-brain && cargo new server --bin --vcs none  # or init in existing dir

# 2. Flutter (pick one)
yay -S flutter              # cachyos/aur
# or
git clone https://github.com/flutter/flutter.git ~/flutter && export PATH="$HOME/flutter/bin:$PATH"

# 3. App skeleton
flutter create app && cd app && flutter pub add riverpod drift sqlite3_flutter_libs watcher path yaml crypto uuid
flutter pub add -d drift_dev build_runner
```

After that, I scaffold `app/lib/core/db` + `server/src/main.rs` and we have a running vault in one session.

## 9. What prototype taught us (and what to ignore)

- Prototype validated: single-pane paper + sheets, not tab-heavy dashboard. Minimal prototype's layout (sidebar + 640px paper, sheets for Map/Files) is the direction, but **not pixel spec** — Flutter will use Material 3 (Android) + Yaru/GNOME (Linux) theming, not Tailwind colors.
- Keep: search + filter pills, inline handwritten figure, single "Connections" footer.
- Ignore: HTML window chrome, Tailwind palette, canvas graph styling — rewrite in Flutter.


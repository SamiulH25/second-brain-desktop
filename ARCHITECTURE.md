# Second Brain — Architecture v0.2

> Multi-OS Flutter app (Android + Linux day-one, Samsung S-Pen later) for school notes.
> **Local-first, sync optional** — works fully offline. Home server / main machine is an *opt-in* sync hub, not required.

## 1. Goals / Non-Goals

**Goals**
- Capture everything: typed markdown, PDFs, images, handwritten pages (photo/scan)
- Link ideas: wikilinks + explicit edges + tags → interactive graph
- File↔Note binding: every attachment is addressable, backlinkable, searchable
- Handwriting usable: OCR → markdown draft + preserved image + metadata (so graph works even before transcription)
- Sync *optional*: works offline; when enabled, home server merges via blake3 WS sync, LAN + Tailscale friendly
- Linux + Android parity on day one

**Non-Goals v0**
- Real-time multiplayer cursors (single-user + maybe 1-2 devices)
- Cloud vendor lock-in (no Firebase dependency)
- Perfect handwriting OCR (human-in-the-loop)

---

## 2. High-Level Architecture

```
┌─────────────────────┐        ┌──────────────────────┐        ┌─────────────────────┐
│  Flutter App        │  opt   │  Home Server         │        │  Other Device       │
│  (Linux / Android)  │◄─WS/REST─►  (Rust Axum)       │◄──────►│  (same app)         │
│  standalone         │  sync  │  (optional hub)      │        │                     │
│  • Vault (files)    │        │  • Vault (mirror)    │        │                     │
│  • SQLite (drift)   │        │  • SQLite (mirror)   │        │                     │
│  • Sync engine (off │        │  • Sync engine       │        │                     │
│    by default)      │        │  • OCR worker        │        │                     │
└─────────────────────┘        └──────────────────────┘        └─────────────────────┘
         ▲                              ▲
         │ file watcher                 │ REST for bulk import
         ▼                              ▼
   ~/SecondBrain/vault           ~/SecondBrain/vault (on server, if enabled)
```

**Principle: Vault is the truth, per device.** Each device has its own vault (`~/SecondBrain`). No server required. When sync is enabled, home server mirrors vault and merges via `sync_log`. Git-friendly, Syncthing-compatible, human browsable.

### Why optional home server (not required, not pure P2P)?
- Local-first: notes, graph, files, handwriting all work with zero network.
- When enabled: simpler conflict resolution than P2P, always-on if you run it, handles heavy OCR without draining phone.
- No NAT traversal needed when sync off.

Future: add P2P fallback via `iroh`/`libp2p` if server unreachable.

---

## 3. Data Model

### 3.1 Vault Layout
```
vault/
  notes/
    2026-08-30-physics-kinematics.md
    linear-algebra/
      eigenvalues.md
  assets/
    2026/08/30/
      kinematics-p1.jpg      # handwritten scan
      kinematics-p1.ink.json # vector ink (future S-Pen)
  .secondbrain/
    db.sqlite                # derived index, gitignored
    sync-state.json
```

### 3.2 Markdown Frontmatter (canonical metadata)
Every `.md` has YAML frontmatter — survives even if DB corrupts:

```yaml
---
id: 01J8X... # ULID
title: Kinematics - Motion in 1D
tags: [physics, kinematics, exam-2026]
created: 2026-08-30T08:00:00Z
updated: 2026-08-30T08:12:00Z
source:
  type: handwritten # typed | handwritten | import
  assetRefs: [assets/2026/08/30/kinematics-p1.jpg]
  ocrStatus: transcribed # pending | transcribed | verified
  ocrModel: tesseract@5.3
links: [[eigenvalues, 01J8Y...]] # explicit cache, derived from [[wikilinks]] in body
attachments: [assets/2026/08/30/diagram.png]
---
```

Body uses `[[wikilink]]` and `![[embed]]` + standard markdown. Links resolved to `id` at index time.

### 3.3 SQLite Index (drift)
Derived from files, for fast query/graph. Tables:
- `notes(id PK, path UNIQUE, title, content_hash, frontmatter_json, created, updated, deletedAt)`
- `assets(id PK, path UNIQUE, hash, mime, width, height, noteId FK)`
- `edges(fromId FK, toId FK, type ENUM[wikilink, tag, manual], label, PRIMARY KEY(fromId,toId,type))`
- `handwriting(assetId FK, ocrText, ocrBoxesJson, transcribedMd, confidence, status)`
- `sync_log(seq PK, entityType, entityId, op, hash, timestamp, deviceId)`

### 3.4 Idea Graph
Not stored as source — computed from `edges`. UI renders force-directed graph (Flutter `graphview` or custom `CustomPainter`). Node = note, edge = link/tag co-occurrence/manual. Size = degree or PageRank.

### 3.5 File↔Note Binding
- File never orphaned: every `assets/*` row points to at least one `noteId` via `attachments` or `source.assetRefs`
- Note can embed file: `![[assets/...]]` → rendered inline
- Backlinks panel shows "where is this file used?"

---

## 4. Sync Protocol (v0 - Simple & Robust)

**Constraints:** offline-first, single user, server wins.

### Approach: Hash + Vector Clock + WS

1. Each device has `deviceId` (ULID) + `lastSeq` (server seq it has seen).
2. File content addressed by `blake3` hash. Rename = same hash, different path.
3. Sync = REST + WebSocket push.

Endpoints (server):
- `GET /sync/pull?since=123` → `{changes: [...], seq: 456}`
- `POST /sync/push` → `{changes: [...]}` → returns conflicts + new seq
- `GET /vault/file?path=...` / `PUT /vault/file` (chunked, for assets)
- `WS /sync/stream` → push `{seq, change}` live

**Change envelope:**
```json
{ "op": "upsert|delete", "entity": "note|asset", "path": "notes/...md", "hash": "blake3...", "content": "...", "timestamp": "...", "deviceId": "..." }
```

**Conflict rule:** last-write-wins by `updated` timestamp, but server keeps version history (`notes_history` table) + surfaces conflict as `[[conflict-...]]` note for manual merge. Never silent overwrite.

**File watcher:** `notify` (Rust) / `watcher` (Dart) debounces 200ms, hashes, queues push.

**Initial sync:** device does `pull(since=0)` then bulk download missing blobs.

Tailscale/Wireguard: server binds `0.0.0.0:2718`, mDNS `secondbrain.local`. Discovery via QR (server URL + token).

Auth v0: single `SYNC_TOKEN` env (Bearer). v1: per-device token.

---

## 5. Handwriting Pipeline

### v0 (ship today): Photo → Metadata → Searchable
1. App: capture/crop handwritten page → `assets/...jpg` + create note with `source.type=handwritten, ocrStatus=pending`
2. Queue OCR:
   - On-device (fast, offline): ML Kit Text Recognition (Android) / Tesseract (Linux via `tesseract` binary)
   - Server (better quality): async job running TrOCR / `marker` / Google Vision if user opts in
3. Result stored in `handwriting` table + injected as `> OCR Draft` block at bottom of note (collapsible), with `ocrBoxes` for highlight overlay
4. Note is *already* mappable via manual tags/links before OCR finishes — OCR just makes it searchable

### v1: Vector Ink (S-Pen / Samsung Tablet)
- Flutter canvas: `perfect_freehand` + `flutter_drawing_board` style, store strokes as `assets/...ink.json`:
  ```json
  { "version": 1, "strokes": [{"points": [[x,y,pressure]], "color": "#000", "width": 2.1}], "size": [1600, 2560] }
  ```
- Render as SVG overlay, export to image for OCR, keep vector for infinite zoom + eraser
- Pressure/tilt preserved; S-Pen button → eraser

### v2: Structure extraction
- Server runs `Nougat`/`Marker` to extract headings, math (LaTeX), tables → pre-fill markdown structure

**Key design:** handwritten note = image + metadata sidecar. Never require perfect transcription to be useful in graph.

---

## 6. Tech Stack

| Layer | Choice | Why |
|-------|--------|-----|
| App | **Flutter 3.22+** (Dart) | Single codebase Linux+Android, S-Pen SDK available |
| Local DB | **drift** (SQLite) | Offline-first, reactive streams, migrations |
| State | **Riverpod 2** | Scoped, testable, Codegen |
| Markdown | `flutter_markdown` + `markdown` pkg, frontmatter via `yaml` | Render + edit |
| Graph | `graphview` or custom `CustomPainter` + `force_directed_graphview` | Interactive, no WebView |
| Sync | `dio` + `web_socket_channel` | REST + WS |
| File watch | `watcher` | Cross-platform |
| OCR on-device | ML Kit (Android), `tesseract` CLI (Linux) | Offline |
| Server | **Rust Axum 0.7 + Tokio + SQLite (sqlx)** | Single binary, low RAM for home server/Pi, fast file handling |
| Server DB | SQLite + `sqlx` | Same schema as client, easy backup |
| OCR server | Python sidecar (`marker`, `tr-ocr`) called via queue | Heavy ML isolated |
| Auth | Bearer token + `argon2` | Simple |
| Packaging | Linux: `.deb` / Flatpak / AppImage; Android: APK/AAB | Day-one targets |

**Workspace:**
```
second-brain/
  app/                 # Flutter
  server/              # Rust Axum
  vault/               # example vault (gitignored real vault)
  docs/
  ARCHITECTURE.md
  README.md
```

---

## 7. App UX (Post-prototype — minimal, not dashboard)

**Principle after prototype iterations:** one window, not tabs. Sidebar + centered paper. Map/Files/Capture are sheets/overlays, not top-level tabs.

**Desktop (Linux):** sidebar (search + filter pills + notes grouped by date) + 640px paper column. Header is breadcrumb + Preview toggle + save dot. Handwritten figure inline. Single "Connections" footer (outgoing + backlinks merged). `⌘K` palette for nav. Graph via `⌘G` overlay, Files via sidebar link.

**Mobile (Android — Samsung Notes perfection):**

- **Breakpoints:** phone `<600dp` → stack (list→detail) + bottom `NavigationBar` (64dp) + FAB `Create`; tablet `600-900dp` landscape → rail `72dp` + `360dp` list + paper; portrait tablet falls back to phone stack; foldable inner `≥840dp` as tablet. Implemented in `lib/shared/responsive.dart:6` (`AdaptiveLayout.phone/tabletPortrait/tabletLandscape/desktop`, `isFoldableInner`, `bottomInset`).
- **Edge-to-edge:** `SystemChrome.edgeToEdge` + transparent `systemNavigationBar`/`statusBar` in `app/lib/main.dart:13` for One UI gesture nav; all scaffolds use `SafeArea(top:false)` + `viewInsets` keyboard handling, `PopScope` back dismisses detail not app.
- **Notes:** `GroupedList` 72dp min on phone, `BouncingScrollPhysics`, pull-to-refresh, `FTS5` search + filter pills scrollable with haptics, `Edit|Preview` full-width `SegmentedButton`, dirty `Unsaved · Autosaving…` bar 32dp.
- **Files:** `FilesPage` grid on tablet (3-col <900, 4-col ≥900) vs list on phone, 44dp thumbs, orphan amber border, `Reveal in note`. In `NotesPage._buildFilesTab` same responsive `GridView.builder` + `RefreshIndicator`.
- **Map:** `GraphPage` top toolbar is `SingleChildScrollView` horizontal (no overflow on 360dp), larger `14dp` base nodes on phone, hit pad `+14dp`, `36dp` zoom buttons.
- **Capture FAB:** `FloatingActionButton.extended` `Create` → sheet Typed/Photo/PDF/**S Pen** (haptics), not just photo.
- **Handwritten (S Pen):** canonical `840×1188` A4 vector `assets/*.ink.json`, display scale `fit = (avail/840).clamp(0.45,1)` via `InteractiveViewer` `0.3-4×` + `TransformationController` fit-to-width on open. Tools `44dp` (pen/eraser), colors `black/blue/red/green/purple`, thickness `1.6-7pt`, templates `plain/ruled/dotted/grid` (`_TemplatePainter`), stroke coalesce `1.0 stylus/1.8 finger`, path-erase (swipe), palm rejection `400ms` window + `stylusActive`, pressure `0.08-1.0` with fallback, hover cursor preview, `RepaintBoundary` + `scheduleFrameCallback`, PNG export ≥840w for OCR (`scale = 840/w` if needed), `800ms` debounced vault writes, undo/redo `40` history.

**Prototype note:** `prototype/` is exploratory, not spec. Flutter will use Material 3 / Yaru theming, not Tailwind. See `docs/IMPLEMENTATION_PLAN.md` for build order.

---

## 8. Roadmap → see docs/IMPLEMENTATION_PLAN.md

Phases 0–5 defined there (Skeleton → Links/Graph/Files → Handwriting v0 → Sync hardening → Polish → S-Pen). Single source of truth for build order.

---

## 9. Open Questions for You

1. **Vault location?** `~/SecondBrain` (recommended) vs `~/Documents/SecondBrain`?
2. **Server host?** This Linux machine (`bobtop`) as canonical, or NAS/Pi?
3. **OCR privacy?** On-device only or allow server TrOCR (more accurate, still local)?
4. **Auth?** Tailscale-only or token for internet? Default: token + Tailscale.
5. **Math notes?** Need LaTeX rendering day one?
6. **Git in vault?** Auto-commit on save yes/no? Recommended: yes.

---

## 10. Next Steps (Immediate)

```bash
# Server skeleton (works now, no Flutter needed)
cargo new server --bin
# Flutter (pick one)
yay -S flutter  # or git clone https://github.com/flutter/flutter.git ~/flutter
flutter create app
# See docs/IMPLEMENTATION_PLAN.md §8 for full sequence
```


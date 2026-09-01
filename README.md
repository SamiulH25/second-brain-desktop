# Second Brain

Local-first notes for school. Type, handwrite (S Pen), link, search. Works offline. Sync is optional.

> **Vault = truth.** Plain `.md + YAML` + `assets/` on disk. DB is derived. `git`/`rsync` your vault and you keep everything.

---

## Visuals

### Desktop (Linux — 640px paper, sheets for Map/Files)

```
┌ sidebar (300px, resizable) │ paper ──────────────────────┐
│ [Search notes, tags, OCR…] │  breadcrumbs > Preview • ○  │
│  All  Images  PDFs  Orphans │  ───────────────────────────│
│  ── Today ──               │  # Kinematics — Motion in 1D│
│  • physics/kinematics.md   │  > OCR draft (collapsible)  │
│  • handwritten 2026-08-30  │  ![ [assets/…jpg] ]         │
│  ── Files ──               │  [[eigenvalues]]  #physics │
│  assets/ 12 files • 3 orphans│ ─ Connections ─            │
│  [Graph (Map)]  [Files]    │  outgoing · backlinks · tags│
└────────────────────────────┴─────────────────────────────┘
Hotkeys: Ctrl+K palette, Ctrl+G Map, Ctrl+S save, Ctrl+B preview
```

### Mobile (Android — Samsung Notes-grade, phone + tablet)

```
Phone (<600dp): bottom nav [Notes | Map | Files] + FAB Create (edge-to-edge gesture nav)
  List → Detail stack, pull-to-refresh, Edit | Preview full-width, keyboard insets handled
Tablet (600-900dp): rail [◈ Notes | Map | Files | S Pen] + 360dp list + paper (landscape)
  Portrait falls back to phone stack; foldable inner display (840dp) treated as tablet
Editor: title + path chip + Save dot, handwritten card inline, Connections + backlinks merged
```

### Handwritten (S Pen — Galaxy Tab S6 Lite / S8 perfect alternative)

Canvas: canonical `840×1188` (A4) vector Ink `assets/*.ink.json` + PNG `assets/YYYY/MM/*.png`, `RepaintBoundary` at 60/120 Hz, debounced saves (800ms), side-button eraser (stroke-path erase), palm rejection (400 ms window + stylus-active), pressure/tilt, hover cursor preview, `InteractiveViewer` pinch-zoom 0.3-4×, fit-to-width on open, templates `plain/ruled/dotted/grid`, coalesced points (~30% reduction), export PNG ≥840w for OCR, 44dp toolbar targets (Material 3).

### Key screens

- **Notes** — FTS5 search (title/body/tags/OCR), filter pills, grouped list (`GroupedList` 72dp on phone), autosave 1.4s + `Saved` dot, wikilink `[[ ]]` + `#tag` autocomplete, pull-to-refresh, haptics.
- **Files** — `assets/` browser grid on tablet (3-4 col) / list on phone, 44dp thumbs, `Reveal in note`, orphan filter, refresh.
- **Map** — force graph from `edges` (wikilink/tag/manual), scrollable toolbar + zoom/pan/recenter, larger touch nodes on phone (14dp).
- **Capture** — Typed/Photo/PDF/S Pen sheet (FAB Create). Photo crops → `assets/YYYY/MM/DD/<ulid>.jpg`, PDF import, handwritten → `source: {type: handwritten, ocrStatus: pending}` + `OcrSidecar .ocr.json`, templates plain/ruled/dotted/grid.

> Screenshots: run locally and `flutter screenshot` or see `docs/` for ASCII renders above. Bundle preview at `app/build/linux/x64/release/bundle/`.

---

## System — simple

```mermaid
flowchart LR
    subgraph Device[Flutter App — Linux / Android]
        Vault[~/SecondBrain/vault<br/>notes/*.md + assets/*]
        DB[(SQLite drift<br/>notes/assets/edges/handwriting<br/>FTS5 + sync_log)]
        Ink[Ink — perfect_freehand]
        OCR[OCR — ML Kit / Tesseract]
    end
    subgraph Hub[Home Server — optional]
        RS[Axum + Tokio<br/>/sync/pull /push /stream<br/>blake3 + history]
        MDB[(SQLite mirror)]
    end
    Vault <-->|watcher 350ms| DB
    Ink -->|export PNG| OCR --> DB
    DB <-->|opt-in WS + pull/push| RS
    RS <--> MDB
```

- **Local-first, sync optional.** `syncEnabled=false` by default. Pair via `secondbrain://host:2718?token=…` QR (Settings → Pair home server) or manual `http://host:2718` + `SYNC_TOKEN`.
- **Vault layout:** `vault/notes/**.md` (YAML frontmatter), `vault/assets/YYYY/MM/DD/*.jpg|pdf|ink.json`, `vault/.secondbrain/db.sqlite` + `*.ocr.json` sidecars.
- **DB truth:** Vault scan → drift tables (`notes, assets, edges, handwritings, sync_log, fts_notes`). Never overwrite user content with OCR.

---

## Stack

| Layer | Choice |
|-------|--------|
| App | Flutter 3.48, Riverpod, drift, `window_manager`, `flutter_markdown`, `flutter_math_fork` — edge-to-edge One UI, `PopScope` back, `SafeArea` insets |
| OCR | `google_mlkit_text_recognition` (Android) / `tesseract` CLI (Linux) + `OcrQueue` — PNG ≥840w for quality |
| Ink | `perfect_freehand` → `assets/*.ink.json` (canonical 840×1188, pressure/tilt, button eraser 22/34dp, InteractiveViewer 0.3-4×) |
| Responsive | `lib/shared/responsive.dart` — phone<600 / tablet 600-900 / desktop/foldable≥840, portrait/landscape, gesture nav |
| Server | Rust Axum 0.7 + Tokio + sqlx (SQLite) — single binary, LAN/Tailscale |
| Vault | `ulid` IDs, `blake3` hashes, watcher `DirectoryWatcher` (debounced 350ms) |
| Packaging | `flutter build linux`, `flutter build apk --release`, `cargo build --release` |

Full spec: [`ARCHITECTURE.md`](ARCHITECTURE.md) · Build order: [`docs/IMPLEMENTATION_PLAN.md`](docs/IMPLEMENTATION_PLAN.md) · Packaging: [`docs/PACKAGING.md`](docs/PACKAGING.md)

---

## Run

```bash
# app — Linux (tested on cachyos — bobtop)
cd app
~/flutter/bin/flutter pub get
~/flutter/bin/flutter run -d linux                 # dev
~/flutter/bin/flutter analyze && flutter test     # 84 infos, 6 passed
~/flutter/bin/flutter build linux --release       # bundle → build/linux/x64/release/bundle/ (32M, binary ~24K)
./build/linux/x64/release/bundle/second_brain     # runs from ~/SecondBrain or Settings → Vault path

# server — optional hub
cd server
cargo run -- --vault ~/SecondBrain --port 2718    # health at /health
# or release
cargo build --release && ./target/release/second-brain-server --vault ~/SecondBrain --port 2718
SYNC_TOKEN=change-me cargo run -- --vault ~/SecondBrain
```

Vault defaults to `~/SecondBrain`; override in Settings → Vault path. The app works 100% offline.

---

## Build artifacts

- **App (Linux):** `app/build/linux/x64/release/bundle/` — `second_brain` ELF + `lib/` + `data/` (run directly, or `fpm -s dir -t deb`)
- **App (Android):** `flutter build apk --release` → `build/app/outputs/flutter-apk/app-release.apk`
- **Server:** `server/target/release/second-brain-server` (~5–8MB, single binary)
- **Vault:** `~/SecondBrain` (or `vault/` in repo for dev)

All `build/` and `server/target/` are gitignored — build locally via commands above.

---

## Tests & quality

```bash
cd app && flutter test            # drift + vault + widget local-first
cd server && cargo test            # db + sync pull/push (when enabled)
flutter analyze                    # 0 errors
```

---

## License

MIT — see `app/README.md` for per-app notes.

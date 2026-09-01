# Second Brain — App

Flutter desktop/mobile shell. Local-first; sync off by default.

## Run (Linux — cachyos/bobtop)

```bash
cd app
~/flutter/bin/flutter pub get
~/flutter/bin/flutter run -d linux
```

Vault → `~/SecondBrain` (Settings → Vault path to switch). No server required.

## Build

```bash
flutter analyze          # 0 errors (84 infos = const/lint)
flutter test             # 6 passed — vault, drift, widget
flutter build linux --release   # 32M bundle at build/linux/x64/release/bundle/
./build/linux/x64/release/bundle/second_brain
flutter build apk --release     # Android → build/app/outputs/flutter-apk/
```

`window_manager` handles Linux window chrome; `flutter_secure_storage` + `shared_preferences` for vault path/theme/sync token.

## Features

- **Notes:** drift + FTS5 search (title/body/tags/OCR), autosave 1.4s, dirty dot, wikilink `[[ ]]` autocomplete, tag chips, `Connections` footer (outgoing/backlinks), pull-to-refresh, haptics. Responsive phone stack vs tablet rail+split.
- **Ink:** `perfect_freehand` → `assets/<ulid>.ink.json` (canonical 840×1188) ± `.png`/`.jpg`, pressure/tilt, button eraser + path-erase, palm rejection 400ms, hover cursor, `InteractiveViewer` 0.3-4× fit-to-width, templates plain/ruled/dotted/grid, `RepaintBoundary` 60/120Hz, export PNG ≥840w for OCR, 44dp toolbar.
- **Files:** `assets/` browser grid (tablet 3-4 col) / list (phone 44dp thumbs) with orphans, thumbnails, `Reveal in note`, `RefreshIndicator`.
- **Map:** force graph from `edges` (wikilink/tag/manual), scrollable toolbar, 14dp nodes on phone, zoom/pan/recenter.
- **Capture:** Typed / Photo (crop) / PDF / S Pen sheet via FAB `Create` — handwritten → `ocrStatus: pending` + sidecar `*.ocr.json`.
- **Responsive:** `shared/responsive.dart` — phone<600 / tablet 600-900 / desktop≥900 + foldable, edge-to-edge One UI (`main.dart`), `SafeArea` + `viewInsets` keyboard, `PopScope` back.
- **Sync (opt-in):** `SyncService` + `PairingPage` — QR `secondbrain://host:2718?token=…`, `WS /sync/stream`, `POST /sync/push`, `GET /sync/pull?since=`.

## Layout

```
lib/
  core/vault/vault.dart       # frontmatter, hash, watcher, sidecar I/O
  core/db/app_db.dart         # drift notes/assets/edges/handwriting/FTS5
  core/ocr/{ocr,ocr_queue}.dart
  core/sync/sync_service.dart + features/sync/pairing_page.dart
  features/notes/notes_page.dart   # desktop rail+paper + phone stack + tablet rail+split (responsive)
  features/ink/{ink_canvas,handwritten_note_page}.dart  # canonical 840×1188, InteractiveViewer, templates
  features/files/files_page.dart   # grid tablet / list phone, 44dp thumbs
  features/graph/graph_page.dart   # scrollable toolbar, 14dp phone nodes
  shared/{theme,responsive}.dart   # AdaptiveLayout phone/tabletPortrait/tabletLandscape/desktop + foldable
  main.dart                        # edgeToEdge transparent system bars (Android)
```

## Vault

```
~/SecondBrain/
  notes/ **.md              # id ULID, frontmatter {title, tags, source, links}
  assets/YYYY/MM/DD/*       #.jpg .pdf .ink.json
  .secondbrain/db.sqlite    # derived index, FTS5
  *.ocr.json                # OcrSidecar per asset
```

## Packaging

See [`../docs/PACKAGING.md`](../docs/PACKAGING.md) for deb/systemd/docker.

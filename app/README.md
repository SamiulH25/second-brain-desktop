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

- **Notes:** drift + FTS5 search (title/body/tags/OCR), autosave 1.4s, dirty dot, wikilink `[[ ]]` autocomplete, tag chips, `Connections` footer (outgoing/backlinks).
- **Ink:** `perfect_freehand` → `assets/<ulid>.ink.json` ± `.jpg`, pressure, eraser, `RepaintBoundary`, export PNG for OCR.
- **Files:** `assets/` browser with orphans, thumbnails, `Reveal in note`.
- **Map:** force graph from `edges` (wikilink/tag/manual).
- **Capture:** Typed / Photo (crop) / PDF / S Pen — handwritten → `ocrStatus: pending` + sidecar `*.ocr.json`.
- **Sync (opt-in):** `SyncService` + `PairingPage` — QR `secondbrain://host:2718?token=…`, `WS /sync/stream`, `POST /sync/push`, `GET /sync/pull?since=`.

## Layout

```
lib/
  core/vault/vault.dart       # frontmatter, hash, watcher, sidecar I/O
  core/db/app_db.dart         # drift notes/assets/edges/handwriting/FTS5
  core/ocr/{ocr,ocr_queue}.dart
  core/sync/sync_service.dart + features/sync/pairing_page.dart
  features/notes/notes_page.dart   # paper + sidebar (resizable) + sheets
  features/ink/{ink_canvas,handwritten_note_page}.dart
  features/files/files_page.dart
  features/graph/graph_page.dart
  shared/{theme,responsive}.dart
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

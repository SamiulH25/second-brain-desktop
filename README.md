# Second Brain

Local-first notes and knowledge base. Flutter desktop app + Rust sync server + plain markdown vault.

## Stack

- **App** `app/` — Flutter 3.48, Riverpod, drift (SQLite), `window_manager`, `flutter_markdown`
- **Server** `server/` — Rust Axum 0.7, Tokio, sqlx (optional sync hub)
- **Vault** `vault/` — `.md` + YAML frontmatter + `assets/` (git-friendly, `blake3` hashed)

## Layout

```
vault/
  notes/            # markdown notes
  assets/2026/08/30 # images, PDFs
  .secondbrain/     # drift SQLite, sync state (gitignored)
app/lib/
  core/vault, db, sync, ocr
  features/notes, graph, files
  shared/theme.dart
```

## Development

```bash
# app — Linux desktop
cd app
~/flutter/bin/flutter pub get
~/flutter/bin/flutter run -d linux        # or build: flutter build linux --debug

# server — optional, only if sync enabled
cd server
cargo run -- --vault ../vault --port 2718
```

Vault defaults to `~/SecondBrain`. Override in Settings → Vault path. The app runs fully offline; sync is opt-in.

## Build

```bash
cd app
flutter analyze
flutter test
flutter build linux --debug   # bundle at build/linux/x64/debug/bundle/
```

## License

MIT

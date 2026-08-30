# Vault

Local-first vault. Works with no server, no sync.

- `notes/` — markdown with YAML frontmatter (`id`, `title`, `tags`, `source`)
- `assets/` — images, PDFs, `.ink.json` (S-Pen later)
- `.secondbrain/` — SQLite index + sync state (gitignored, derived)

This example vault has 4 notes to test graph/links/orphans. Your real vault can be `~/SecondBrain` — point server/app there with `--vault ~/SecondBrain`.

Sync is opt-in: app runs with `syncEnabled=false` until you pair via Settings → Pair with home server (QR `secondbrain://host:2718?token=...`).

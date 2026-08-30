# Second Brain

Local-first school notes vault with graph-mapped ideas, file↔note links, and handwriting → Markdown.

- **App:** Flutter (Android + Linux day-one, Samsung S-Pen future)
- **Server:** Rust Axum (home server as source of truth)
- **Vault:** Markdown + YAML frontmatter + `assets/` — git-friendly

See [ARCHITECTURE.md](./ARCHITECTURE.md) for full design.

## Quick Start

```bash
# Server (works now, no Flutter needed)
cd server && cargo run -- --vault ../vault

# App (needs Flutter)
# yay -S flutter  OR  git clone https://github.com/flutter/flutter.git ~/flutter
# flutter create .  # inside app/
```

## Vault Layout
```
vault/
  notes/           # .md files
  assets/          # images, PDFs, ink.json
  .secondbrain/    # db.sqlite (gitignored)
```

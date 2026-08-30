use std::path::PathBuf;
use tokio::sync::broadcast;

pub async fn watch(vault: PathBuf, pool: sqlx::SqlitePool, tx: broadcast::Sender<String>) {
    use notify_debouncer_mini::{new_debouncer, DebouncedEventKind};
    use std::time::Duration;

    let vault_clone = vault.clone();
    let (n_tx, n_rx) = std::sync::mpsc::channel();
    let mut debouncer = match new_debouncer(Duration::from_millis(200), n_tx) {
        Ok(d) => d,
        Err(e) => {
            tracing::warn!("watcher init failed: {e}");
            return;
        }
    };
    let _ = debouncer.watcher().watch(&vault, notify::RecursiveMode::Recursive);
    tracing::info!("watching {}", vault.display());

    loop {
        let Ok(res) = n_rx.recv() else { break; };
        let Ok(events) = res else { continue; };
        for ev in events {
            if !matches!(ev.kind, DebouncedEventKind::Any) {
                continue;
            }
            let path = ev.path;
            if path.to_string_lossy().contains(".secondbrain") {
                continue;
            }
            if path.is_file() {
                let rel = path
                    .strip_prefix(&vault_clone)
                    .unwrap_or(&path)
                    .to_string_lossy()
                    .to_string();
                let content = tokio::fs::read_to_string(&path).await.unwrap_or_default();
                let hash = blake3::hash(content.as_bytes()).to_hex().to_string();
                let body = serde_json::json!({
                    "op": "upsert",
                    "entity": if rel.starts_with("assets/") { "asset" } else { "note" },
                    "path": rel,
                    "hash": hash,
                    "content": content,
                });
                let _ = sqlx::query("INSERT INTO sync_log (body) VALUES (?)")
                    .bind(body.to_string())
                    .execute(&pool)
                    .await;
                let _ = tx.send(body.to_string());
                tracing::info!("watch upsert {}", rel);
            }
        }
    }
}

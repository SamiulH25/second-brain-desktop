use sqlx::SqlitePool;

pub async fn migrate(pool: &SqlitePool) -> anyhow::Result<()> {
    sqlx::query(
        "CREATE TABLE IF NOT EXISTS sync_log (
            seq INTEGER PRIMARY KEY AUTOINCREMENT,
            body TEXT NOT NULL,
            ts TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ','now'))
        )"
    ).execute(pool).await?;
    sqlx::query(
        "CREATE TABLE IF NOT EXISTS notes_history (
            id TEXT, seq INT, body TEXT, ts TEXT
        )"
    ).execute(pool).await?;
    sqlx::query(
        "CREATE TABLE IF NOT EXISTS assets (
            id TEXT PRIMARY KEY, path TEXT UNIQUE NOT NULL, hash TEXT, mime TEXT, bytes INT, modified TEXT, note_id TEXT
        )"
    ).execute(pool).await?;
    sqlx::query(
        "CREATE TABLE IF NOT EXISTS edges (
            from_id TEXT NOT NULL, to_id TEXT NOT NULL, kind TEXT NOT NULL, label TEXT, PRIMARY KEY (from_id, to_id, kind)
        )"
    ).execute(pool).await?;
    sqlx::query("CREATE INDEX IF NOT EXISTS idx_sync_log_seq ON sync_log(seq)").execute(pool).await?;
    sqlx::query("CREATE INDEX IF NOT EXISTS idx_edges_from ON edges(from_id)").execute(pool).await?;
    sqlx::query("CREATE INDEX IF NOT EXISTS idx_edges_to ON edges(to_id)").execute(pool).await?;
    Ok(())
}

pub async fn current_seq(pool: &SqlitePool) -> anyhow::Result<i64> {
    let r: Option<(Option<i64>,)> = sqlx::query_as("SELECT MAX(seq) FROM sync_log").fetch_optional(pool).await?;
    Ok(r.and_then(|x| x.0).unwrap_or(0))
}

pub async fn pull_since(pool: &SqlitePool, since: i64) -> anyhow::Result<Vec<serde_json::Value>> {
    let rows: Vec<(i64, String)> = sqlx::query_as("SELECT seq, body FROM sync_log WHERE seq > ? ORDER BY seq ASC LIMIT 200")
        .bind(since)
        .fetch_all(pool).await?;
    let mut out = Vec::new();
    for (seq, body) in rows {
        let mut v: serde_json::Value = serde_json::from_str(&body).unwrap_or(serde_json::Value::Null);
        if let serde_json::Value::Object(ref mut m) = v { m.insert("seq".into(), serde_json::json!(seq)); }
        out.push(v);
    }
    Ok(out)
}

pub async fn insert_change(pool: &SqlitePool, _seq: i64, body: &serde_json::Value) -> anyhow::Result<()> {
    sqlx::query("INSERT INTO sync_log (body) VALUES (?)")
        .bind(serde_json::to_string(body).unwrap())
        .execute(pool).await?;
    Ok(())
}

pub async fn insert_history(pool: &SqlitePool, id: &str, body: &str) -> anyhow::Result<()> {
    let seq = current_seq(pool).await.unwrap_or(0);
    sqlx::query("INSERT INTO notes_history (id, seq, body, ts) VALUES (?, ?, ?, strftime('%Y-%m-%dT%H:%M:%SZ','now'))")
        .bind(id)
        .bind(seq)
        .bind(body)
        .execute(pool).await?;
    Ok(())
}

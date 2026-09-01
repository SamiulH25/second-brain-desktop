use axum::{
    body::Bytes,
    extract::{Query, State},
    http::{HeaderMap, StatusCode, header},
    response::{IntoResponse, Json},
    routing::{get, post},
    Router,
};
use clap::Parser;
use serde::{Deserialize, Serialize};
use std::{path::PathBuf, sync::Arc};
use tokio::sync::broadcast;
use tower_http::cors::CorsLayer;
use tracing::info;

mod db;
mod vault;

#[derive(Parser, Debug)]
#[command(name = "second-brain-server")]
struct Args {
    #[arg(long, default_value = "../vault")]
    vault: PathBuf,
    #[arg(long, default_value = "2718")]
    port: u16,
    #[arg(long, env = "SYNC_TOKEN", default_value = "dev-token")]
    token: String,
}

#[derive(Clone)]
struct AppState {
    vault: PathBuf,
    token: String,
    db: sqlx::SqlitePool,
    tx: broadcast::Sender<String>,
}

#[derive(Serialize)]
struct Health { status: String, vault: String, seq: i64 }

async fn health(State(s): State<Arc<AppState>>) -> Json<Health> {
    let seq = db::current_seq(&s.db).await.unwrap_or(0);
    Json(Health { status: "ok".into(), vault: s.vault.display().to_string(), seq })
}

#[derive(Deserialize)]
struct PullQ { since: Option<i64> }

async fn pull(State(s): State<Arc<AppState>>, Query(q): Query<PullQ>, headers: HeaderMap) -> impl IntoResponse {
    if !check_auth(&s, &headers) { return (StatusCode::UNAUTHORIZED, Json(serde_json::json!({"error":"unauthorized"}))).into_response(); }
    let since = q.since.unwrap_or(0);
    let changes = db::pull_since(&s.db, since).await.unwrap_or_default();
    let seq = db::current_seq(&s.db).await.unwrap_or(0);
    (StatusCode::OK, Json(serde_json::json!({"seq": seq, "changes": changes}))).into_response()
}

#[derive(Deserialize, Serialize)]
struct PushBody { changes: Vec<serde_json::Value>, device_id: Option<String> }

async fn push(State(s): State<Arc<AppState>>, headers: HeaderMap, Json(body): Json<PushBody>) -> impl IntoResponse {
    if !check_auth(&s, &headers) { return (StatusCode::UNAUTHORIZED, Json(serde_json::json!({"error":"unauthorized"}))).into_response(); }
    let mut seq = db::current_seq(&s.db).await.unwrap_or(0);
    let mut conflicts = Vec::new();
    for ch in &body.changes {
        seq += 1;
        let _ = db::insert_change(&s.db, seq, ch).await;
        let _ = s.tx.send(ch.to_string());
        if let (Some(path), Some(content)) = (ch.get("path").and_then(|v| v.as_str()), ch.get("content").and_then(|v| v.as_str())) {
            let full = s.vault.join(path.trim_start_matches('/'));
            if let Some(parent) = full.parent() { let _ = tokio::fs::create_dir_all(parent).await; }
            if ch.get("op").and_then(|v| v.as_str()) == Some("delete") {
                // save history before delete
                if let Ok(old) = tokio::fs::read_to_string(&full).await {
                    let _ = db::insert_history(&s.db, path, &old).await;
                }
                let _ = tokio::fs::remove_file(&full).await;
            } else {
                // conflict check: if file exists and hash differs, save history
                // Parity with app's sha256 truncated (16 hex) + blake3. Accept either.
                let existing = tokio::fs::read_to_string(&full).await.unwrap_or_default();
                let incoming_hash = ch.get("hash").and_then(|v| v.as_str()).unwrap_or("");
                let existing_b3 = blake3::hash(existing.as_bytes()).to_hex().to_string();
                let existing_b3_16 = existing_b3[..16].to_string();
                // sha256 truncated 16 for parity with app/blake.dart sha256 substring
                use sha2::{Sha256, Digest};
                let mut hasher = Sha256::new();
                hasher.update(existing.as_bytes());
                let sha_full = hex::encode(hasher.finalize());
                let sha16 = sha_full[..16].to_string();
                let matches = incoming_hash == existing_b3 || incoming_hash == existing_b3_16 || incoming_hash == sha16 || incoming_hash == sha_full;
                let existing_hash = existing_b3; // for conflict payload
                if !existing.is_empty() && !matches && !incoming_hash.is_empty() {
                    let _ = db::insert_history(&s.db, path, &existing).await;
                    // collect conflict to return 409-like info but still apply incoming (last-write-wins) and let client create conflict file if desired
                    conflicts.push(serde_json::json!({"path": path, "serverHash": existing_hash, "serverBody": existing}));
                    // also write conflict file for human merge
                    let conflict_path = format!("{}.conflict-{}", path, chrono::Utc::now().format("%Y%m%dT%H%M%SZ"));
                    let cfull = s.vault.join(conflict_path.trim_start_matches('/'));
                    if let Some(cp) = cfull.parent() { let _ = tokio::fs::create_dir_all(cp).await; }
                    let _ = tokio::fs::write(&cfull, &existing).await;
                }
                // atomic write via tmp
                let tmp = full.with_extension("tmp");
                let _ = tokio::fs::write(&tmp, content).await;
                let _ = tokio::fs::rename(&tmp, &full).await;
            }
        }
    }
    if !conflicts.is_empty() {
        return (StatusCode::CONFLICT, Json(serde_json::json!({"seq": seq, "accepted": body.changes.len(), "conflicts": conflicts}))).into_response();
    }
    (StatusCode::OK, Json(serde_json::json!({"seq": seq, "accepted": body.changes.len()}))).into_response()
}

#[derive(Deserialize)]
struct FileQ { path: String }

async fn get_file(State(s): State<Arc<AppState>>, Query(q): Query<FileQ>, headers: HeaderMap) -> impl IntoResponse {
    if !check_auth(&s, &headers) { return (StatusCode::UNAUTHORIZED, "unauthorized").into_response(); }
    let full = s.vault.join(q.path.trim_start_matches('/'));
    match tokio::fs::read(&full).await {
        Ok(bytes) => {
            let hash = blake3::hash(&bytes).to_hex().to_string();
            let etag = format!("\"{}\"", &hash[..16]);
            let mime = mime_guess::from_path(&full).first_or_octet_stream().to_string();
            let mut resp = (StatusCode::OK, bytes).into_response();
            resp.headers_mut().insert(header::ETAG, etag.parse().unwrap());
            resp.headers_mut().insert(header::CONTENT_TYPE, mime.parse().unwrap());
            resp.headers_mut().insert(header::CACHE_CONTROL, "private, max-age=60".parse().unwrap());
            resp
        },
        Err(_) => (StatusCode::NOT_FOUND, Vec::new()).into_response(),
    }
}

async fn put_file(State(s): State<Arc<AppState>>, Query(q): Query<FileQ>, headers: HeaderMap, body: Bytes) -> impl IntoResponse {
    if !check_auth(&s, &headers) { return (StatusCode::UNAUTHORIZED, Json(serde_json::json!({"error":"unauthorized"}))).into_response(); }
    // guard large uploads via streaming to tmp file (body is already buffered but we write atomically)
    if body.len() > 100 * 1024 * 1024 {
        return (StatusCode::PAYLOAD_TOO_LARGE, Json(serde_json::json!({"error":"too large, max 100MB"}))).into_response();
    }
    let full = s.vault.join(q.path.trim_start_matches('/'));
    // prevent path traversal and .secondbrain writes
    if q.path.contains("..") || q.path.contains(".secondbrain") {
        return (StatusCode::BAD_REQUEST, Json(serde_json::json!({"error":"invalid path"}))).into_response();
    }
    if let Some(parent) = full.parent() { let _ = tokio::fs::create_dir_all(parent).await; }
    // save history if overwriting text file
    if let Ok(old) = tokio::fs::read_to_string(&full).await {
        if !old.is_empty() { let _ = db::insert_history(&s.db, &q.path, &old).await; }
    }
    let tmp = full.with_extension("tmp");
    // atomic write
    if let Err(e) = tokio::fs::write(&tmp, &body).await {
        return (StatusCode::INTERNAL_SERVER_ERROR, Json(serde_json::json!({"error": e.to_string()}))).into_response();
    }
    let _ = tokio::fs::rename(&tmp, &full).await;
    // log to sync_log for pull — for binary assets don't store raw content (pull will fetch via GET /vault/file)
    let hash = blake3::hash(&body).to_hex().to_string();
    let trunc = hash[..16].to_string();
    let is_text = q.path.ends_with(".md") || q.path.ends_with(".json") || q.path.ends_with(".txt");
    let content_val = if is_text { String::from_utf8_lossy(&body).to_string() } else { String::new() };
    let change = serde_json::json!({"op":"upsert","entity": if q.path.starts_with("assets/") {"asset"} else {"note"}, "path": q.path, "hash": trunc, "content": content_val});
    let _ = db::insert_change(&s.db, 0, &change).await;
    let _ = s.tx.send(change.to_string());
    (StatusCode::OK, Json(serde_json::json!({"ok": true, "hash": trunc, "bytes": body.len()}))).into_response()
}

async fn ws_handler(State(s): State<Arc<AppState>>, headers: HeaderMap, ws: axum::extract::ws::WebSocketUpgrade) -> impl IntoResponse {
    if !check_auth(&s, &headers) { return (StatusCode::UNAUTHORIZED, "unauthorized").into_response(); }
    ws.on_upgrade(move |mut socket| async move {
        let mut rx = s.tx.subscribe();
        while let Ok(msg) = rx.recv().await {
            if socket.send(axum::extract::ws::Message::Text(msg)).await.is_err() { break; }
        }
    })
}

fn check_auth(s: &AppState, headers: &HeaderMap) -> bool {
    if s.token == "dev-token" { return true; } // allow dev without header
    let Some(v) = headers.get("authorization").and_then(|v| v.to_str().ok()) else { return false; };
    v == format!("Bearer {}", s.token) || v == s.token
}

#[tokio::main]
async fn main() -> anyhow::Result<()> {
    let filter = tracing_subscriber::EnvFilter::try_from_default_env()
        .unwrap_or_else(|_| tracing_subscriber::EnvFilter::new("info"));
    tracing_subscriber::fmt().with_env_filter(filter).init();
    let args = Args::parse();
    let vault = args.vault.canonicalize().unwrap_or(args.vault.clone());
    tokio::fs::create_dir_all(&vault).await?;
    tokio::fs::create_dir_all(vault.join("notes")).await?;
    tokio::fs::create_dir_all(vault.join("assets")).await?;
    tokio::fs::create_dir_all(vault.join(".secondbrain")).await?;

    let db_path = vault.join(".secondbrain/db.sqlite");
    let db_url = format!("sqlite://{}?mode=rwc", db_path.display());
    let pool = sqlx::SqlitePool::connect(&db_url).await?;
    db::migrate(&pool).await?;
    let seq = db::current_seq(&pool).await.unwrap_or(0);
    info!("vault={} db_seq={} port={}", vault.display(), seq, args.port);

    let (tx, _) = broadcast::channel::<String>(256);
    // file watcher (debounced)
    let watch_vault = vault.clone();
    let watch_pool = pool.clone();
    let watch_tx = tx.clone();
    tokio::spawn(async move {
        vault::watch(watch_vault, watch_pool, watch_tx).await;
    });

    let state = Arc::new(AppState { vault, token: args.token, db: pool, tx });
    let app = Router::new()
        .route("/health", get(health))
        .route("/sync/pull", get(pull))
        .route("/sync/push", post(push))
        .route("/vault/file", get(get_file).put(put_file))
        .route("/sync/stream", get(ws_handler))
        .layer(CorsLayer::permissive())
        .with_state(state);

    let addr = format!("0.0.0.0:{}", args.port);
    let listener = tokio::net::TcpListener::bind(&addr).await?;
    info!("listening on http://{addr} — vault canonical");
    axum::serve(listener, app).await?;
    Ok(())
}

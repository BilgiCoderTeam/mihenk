mod contract;
mod guard;
mod harness;
mod mcp;
mod store;
mod tools;

use axum::{
    extract::{DefaultBodyLimit, Path, State},
    http::{HeaderMap, StatusCode},
    response::{
        sse::{Event, KeepAlive, Sse},
        IntoResponse,
    },
    routing::{get, post},
    Json, Router,
};
use contract::{ConfirmRequest, CONTRACT_VERSION, RunRequest};
use futures_util::stream::Stream;
use guard::{is_valid_uuid, normalize_ip};
use harness::{ConfirmHub, Harness, MagibuProvider, CONFIRM_TIMEOUT_SEC};
use mcp::{McpHub, McpServerConfig};
use serde::Deserialize;
use serde_json::json;
use std::convert::Infallible;
use std::net::SocketAddr;
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::Arc;
use std::time::Duration;
use store::TaskStore;
use tokio::sync::{mpsc, Semaphore};
use tools::{parse_ebruli_ndjson, HttpToolExecutor, ToolRegistry, Upstreams};

struct AppState {
    harness: Arc<Harness>,
    upstreams: Upstreams,
    http: reqwest::Client,
    queue_sem: Arc<Semaphore>,
    run_seq: AtomicU64,
}

#[derive(Deserialize)]
struct DirectEbruliReq {
    istek: String,
    #[serde(default)]
    tarz: String,
    #[serde(default = "default_bicim")]
    bicim: String,
    #[serde(default)]
    tohum: Option<u64>,
}

fn default_bicim() -> String {
    "kare".into()
}

#[derive(Deserialize)]
struct DirectEditReq {
    foto: String,
    komut: String,
    #[serde(default = "default_adim")]
    adim: u32,
    #[serde(default = "default_cfg")]
    cfg: f32,
    #[serde(default = "default_tohum")]
    tohum: u64,
    #[serde(default)]
    guc: Option<f32>,
}

fn default_adim() -> u32 { 24 }
fn default_cfg() -> f32 { 4.0 }
fn default_tohum() -> u64 { 1 }

async fn health() -> impl IntoResponse {
    Json(json!({
        "status": "ok",
        "service": "mihenk-core",
        "version": env!("CARGO_PKG_VERSION"),
        "contractVersion": CONTRACT_VERSION
    }))
}

async fn studio_health(State(st): State<Arc<AppState>>) -> impl IntoResponse {
    let ebruli_url = format!("{}/durum", st.upstreams.ebruli_url.trim_end_matches('/'));
    let edit_base = st.upstreams.ebruli_edit_url.trim_end_matches("/duzenle").trim_end_matches('/');
    let edit_url = format!("{edit_base}/durum");

    let (ebruli_res, edit_res) = tokio::join!(
        st.http.get(&ebruli_url).timeout(Duration::from_secs(4)).send(),
        st.http.get(&edit_url).timeout(Duration::from_secs(4)).send(),
    );

    let ebruli_json = match ebruli_res {
        Ok(r) if r.status().is_success() => r.json::<serde_json::Value>().await.unwrap_or(json!({"hazir": true})),
        _ => json!({"hazir": false}),
    };
    let edit_json = match edit_res {
        Ok(r) if r.status().is_success() => r.json::<serde_json::Value>().await.unwrap_or(json!({"hazir": true})),
        _ => json!({"hazir": false}),
    };

    Json(json!({
        "ok": true,
        "magibu_melez": !st.upstreams.magibu_key.is_empty(),
        "ebruli": ebruli_json,
        "ebruli_edit": edit_json
    }))
}

async fn direct_ebruli(
    State(st): State<Arc<AppState>>,
    Json(req): Json<DirectEbruliReq>,
) -> impl IntoResponse {
    if req.istek.trim().is_empty() || req.istek.chars().count() > 1000 {
        return (StatusCode::BAD_REQUEST, Json(json!({ "ok": false, "hata": "İstek boş veya çok uzun." })));
    }
    let url = format!("{}/ciz", st.upstreams.ebruli_url.trim_end_matches('/'));
    let mut payload = json!({
        "istek": req.istek.trim(),
        "tarz": req.tarz,
        "bicim": req.bicim
    });
    if let Some(t) = req.tohum {
        payload["tohum"] = json!(t);
    }
    match st.http.post(&url).json(&payload).send().await {
        Ok(r) if r.status().is_success() => {
            let txt = r.text().await.unwrap_or_default();
            match parse_ebruli_ndjson(&txt) {
                Ok((gorsel, tarif, saniye)) => (
                    StatusCode::OK,
                    Json(json!({ "ok": true, "gorsel": gorsel, "tarif": tarif, "saniye": saniye, "surum": "2.6.0" })),
                ),
                Err(e) => (StatusCode::OK, Json(json!({ "ok": false, "hata": e }))),
            }
        }
        Ok(r) => (
            StatusCode::OK,
            Json(json!({ "ok": false, "hata": format!("Ebruli HTTP {}", r.status()) })),
        ),
        Err(e) => (
            StatusCode::OK,
            Json(json!({ "ok": false, "hata": format!("Ebruli bağlantı hatası: {e}") })),
        ),
    }
}

async fn direct_edit(
    State(st): State<Arc<AppState>>,
    Json(req): Json<DirectEditReq>,
) -> impl IntoResponse {
    if req.foto.trim().is_empty() || req.komut.trim().is_empty() {
        return (StatusCode::BAD_REQUEST, Json(json!({ "ok": false, "hata": "Fotoğraf ve komut gerekir." })));
    }
    let mut body = json!({
        "foto": req.foto,
        "komut": req.komut.trim(),
        "adim": req.adim.clamp(10, 40),
        "cfg": req.cfg.clamp(1.0, 8.0),
        "tohum": req.tohum
    });
    if let Some(g) = req.guc {
        body["guc"] = json!(g.clamp(0.35, 1.0));
    }
    match st
        .http
        .post(&st.upstreams.ebruli_edit_url)
        .json(&body)
        .send()
        .await
    {
        Ok(r) if r.status().is_success() => {
            let j = r.json::<serde_json::Value>().await.unwrap_or(json!({"ok": false}));
            (StatusCode::OK, Json(j))
        }
        Ok(r) => {
            let code = r.status();
            let txt = r.text().await.unwrap_or_default();
            (
                StatusCode::OK,
                Json(json!({ "ok": false, "hata": format!("Ebruli-Edit HTTP {code}: {}", &txt[..txt.len().min(200)]) })),
            )
        }
        Err(e) => (
            StatusCode::OK,
            Json(json!({ "ok": false, "hata": format!("Ebruli-Edit bağlantı hatası: {e}") })),
        ),
    }
}

async fn status(State(st): State<Arc<AppState>>) -> impl IntoResponse {
    let available = st.queue_sem.available_permits();
    Json(json!({
        "v": CONTRACT_VERSION,
        "remaining": 150,
        "dailyLimit": 150,
        "tokensLeft": 10000,
        "tokensTotal": 10000,
        "maxInputChars": 4000,
        "queued": 12usize.saturating_sub(available)
    }))
}

async fn list_tools(State(st): State<Arc<AppState>>) -> impl IntoResponse {
    let mut all = st.harness.tools.list().to_vec();
    all.extend(st.harness.mcp.list_specs().await);
    Json(json!({
        "v": CONTRACT_VERSION,
        "tools": all
    }))
}

async fn list_runs(State(st): State<Arc<AppState>>, headers: HeaderMap) -> impl IntoResponse {
    let device_id = headers
        .get("x-device-id")
        .and_then(|v| v.to_str().ok())
        .unwrap_or("");
    let runs = st.harness.store.list_runs(device_id, 30);
    Json(json!({ "v": CONTRACT_VERSION, "runs": runs }))
}

async fn list_run_steps(
    State(st): State<Arc<AppState>>,
    Path(run_id): Path<String>,
) -> impl IntoResponse {
    let steps = st.harness.store.list_steps(&run_id);
    Json(json!({ "v": CONTRACT_VERSION, "runId": run_id, "steps": steps }))
}

async fn list_mcp_servers(State(st): State<Arc<AppState>>) -> impl IntoResponse {
    let servers = st.harness.mcp.list_servers().await;
    Json(json!({ "v": CONTRACT_VERSION, "servers": servers }))
}

async fn add_mcp_server(
    State(st): State<Arc<AppState>>,
    Json(cfg): Json<McpServerConfig>,
) -> impl IntoResponse {
    match st.harness.mcp.register_and_discover(cfg).await {
        Ok(specs) => (
            StatusCode::OK,
            Json(json!({ "ok": true, "discovered": specs.len(), "tools": specs })),
        ),
        Err(e) => (StatusCode::BAD_GATEWAY, Json(json!({ "ok": false, "error": e }))),
    }
}

async fn confirm(
    State(st): State<Arc<AppState>>,
    Json(body): Json<ConfirmRequest>,
) -> impl IntoResponse {
    let resolved = st.harness.confirms.resolve(&body.confirm_id, body.approved).await;
    if resolved {
        (StatusCode::OK, Json(json!({ "ok": true, "confirmId": body.confirm_id })))
    } else {
        (
            StatusCode::NOT_FOUND,
            Json(json!({ "ok": false, "error": "Onay kaydı bulunamadı veya süresi doldu." })),
        )
    }
}

async fn run_stream(
    State(st): State<Arc<AppState>>,
    headers: HeaderMap,
    Json(req): Json<RunRequest>,
) -> Result<Sse<impl Stream<Item = Result<Event, Infallible>>>, (StatusCode, Json<serde_json::Value>)> {
    if req.text.trim().is_empty() || req.text.chars().count() > 4000 {
        return Err((
            StatusCode::BAD_REQUEST,
            Json(json!({ "error": "Metin boş olamaz ve 4000 karakteri aşamaz." })),
        ));
    }

    let device_id = headers
        .get("x-device-id")
        .and_then(|v| v.to_str().ok())
        .unwrap_or("")
        .to_string();
    if !device_id.is_empty() && !is_valid_uuid(&device_id) {
        return Err((
            StatusCode::BAD_REQUEST,
            Json(json!({ "error": "Geçersiz X-Device-Id biçimi (UUID gerekir)." })),
        ));
    }

    let _client_ip = headers
        .get("x-forwarded-for")
        .and_then(|v| v.to_str().ok())
        .and_then(|s| s.split(',').next())
        .map(normalize_ip)
        .unwrap_or_else(|| "127.0.0.1".into());

    let permit = st.queue_sem.clone().try_acquire_owned().map_err(|_| {
        (
            StatusCode::TOO_MANY_REQUESTS,
            Json(json!({ "error": "Sunucu şu an yoğun, lütfen kısa süre sonra tekrar deneyin." })),
        )
    })?;

    let seq = st.run_seq.fetch_add(1, Ordering::Relaxed) + 1;
    let run_id = format!("run-{seq}");
    let (tx, rx) = mpsc::channel(64);
    let harness = st.harness.clone();

    tokio::spawn(async move {
        let _permit = permit;
        harness.run_session(run_id, device_id, req, tx).await;
    });

    let stream = async_stream(rx);
    Ok(Sse::new(stream).keep_alive(KeepAlive::default()))
}

fn async_stream(
    rx: mpsc::Receiver<contract::SseEvent>,
) -> impl Stream<Item = Result<Event, Infallible>> {
    futures_util::stream::unfold(rx, |mut rx| async move {
        let ev = rx.recv().await?;
        let sse = Event::default().event(ev.event_name()).data(ev.data_json());
        Some((Ok(sse), rx))
    })
}

#[tokio::main]
async fn main() {
    tracing_subscriber::fmt()
        .with_env_filter(
            tracing_subscriber::EnvFilter::try_from_default_env()
                .unwrap_or_else(|_| "mihenk_core=info".into()),
        )
        .init();

    let port: u16 = std::env::var("MIHENK_CORE_PORT")
        .ok()
        .and_then(|s| s.parse().ok())
        .unwrap_or(8099);
    let db_path = std::env::var("MIHENK_CORE_DB")
        .unwrap_or_else(|_| "/var/lib/mihenk-core/runs.db".into());
    let upstreams = Upstreams::from_env();

    let store = Arc::new(
        TaskStore::open(&db_path)
            .unwrap_or_else(|_| TaskStore::open_in_memory().expect("in-memory sqlite")),
    );
    let llm = Arc::new(MagibuProvider::new(
        upstreams.magibu_base.clone(),
        upstreams.magibu_key.clone(),
    ));
    let tools = Arc::new(ToolRegistry::default_with_executor(Arc::new(
        HttpToolExecutor::new(upstreams.clone()),
    )));
    let harness = Arc::new(Harness {
        llm,
        tools,
        mcp: McpHub::new(),
        store,
        confirms: Arc::new(ConfirmHub::default()),
        confirm_timeout: Duration::from_secs(CONFIRM_TIMEOUT_SEC),
    });

    let http = reqwest::Client::builder()
        .user_agent("mihenk-core/0.2")
        .timeout(Duration::from_secs(180))
        .build()
        .expect("reqwest");

    let state = Arc::new(AppState {
        harness,
        upstreams,
        http,
        queue_sem: Arc::new(Semaphore::new(12)),
        run_seq: AtomicU64::new(0),
    });

    let app = Router::new()
        .route("/health", get(health))
        .route("/api/status", get(status))
        .route("/api/studio/health", get(studio_health))
        .route("/api/direct/ebruli", post(direct_ebruli))
        .route("/api/direct/edit", post(direct_edit))
        .route("/api/tools", get(list_tools))
        .route("/api/runs", get(list_runs))
        .route("/api/runs/{run_id}/steps", get(list_run_steps))
        .route("/api/mcp/servers", get(list_mcp_servers).post(add_mcp_server))
        .route("/api/run", post(run_stream))
        .route("/api/confirm", post(confirm))
        .layer(DefaultBodyLimit::max(24 * 1024 * 1024))
        .with_state(state);

    let addr = SocketAddr::from(([127, 0, 0, 1], port));
    tracing::info!("mihenk-core v{} Agentic OS Harness dinliyor: http://{addr}", env!("CARGO_PKG_VERSION"));
    let listener = tokio::net::TcpListener::bind(addr).await.expect("bind");
    axum::serve(listener, app).await.expect("serve");
}

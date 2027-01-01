use serde::{Deserialize, Serialize};
use serde_json::Value;

pub const CONTRACT_VERSION: u8 = 2;

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct HistoryTurn {
    pub prompt: String,
    pub response: String,
}

#[derive(Debug, Clone, Deserialize)]
#[serde(rename_all = "camelCase")]
#[allow(dead_code)]
pub struct RunRequest {
    pub text: String,
    #[serde(default)]
    pub history: Vec<HistoryTurn>,
    #[serde(default = "default_model")]
    pub model: String,
    #[serde(default)]
    pub web_search: bool,
    #[serde(default)]
    pub thinking: bool,
    #[serde(default)]
    pub agentic: bool,
    /// Onay modu: "confirm" (varsayılan, maliyetli araçta onay ister) veya "turbo" (yerleşik araçları direkt çalıştırır).
    #[serde(default = "default_mode")]
    pub mode: String,
    #[serde(default)]
    pub image: Option<String>,
    #[serde(default)]
    pub doc_id: Option<String>,
    #[serde(default)]
    pub attachments: Vec<String>,
    #[serde(default)]
    pub max_tokens: Option<u32>,
}

fn default_model() -> String {
    "magibu-melez".to_string()
}

fn default_mode() -> String {
    "confirm".to_string()
}

#[derive(Debug, Clone, Deserialize)]
#[serde(rename_all = "camelCase")]
#[allow(dead_code)]
pub struct ConfirmRequest {
    pub confirm_id: String,
    pub approved: bool,
    #[serde(default)]
    pub note: Option<String>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ToolPolicy {
    Auto,
    RequireConfirm,
    Deny,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ToolSpec {
    pub name: String,
    pub description: String,
    pub policy: ToolPolicy,
    pub upstream: String,
    pub parameters: Value,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct PlanStep {
    pub title: String,
    pub status: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct SourceItem {
    pub title: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub url: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub domain: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub snippet: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ArtifactKind {
    Image,
    Pdf,
    Audio,
    Text,
}

/// Tek sözleşmeli (v2) SSE olay kümesi.
/// Eski Mihenk istemcilerinin beklediği olay adları birebir korunur;
/// Agentic OS Harness (canlı plan listesi, uzman alt-ajan rozeti, onay kapısı) olayları eklenir.
#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(tag = "event", content = "data", rename_all = "snake_case")]
pub enum SseEvent {
    Start {
        v: u8,
        #[serde(rename = "runId")]
        run_id: String,
        remaining: u32,
        #[serde(rename = "dailyLimit")]
        daily_limit: u32,
        #[serde(rename = "tokensLeft")]
        tokens_left: u32,
        #[serde(rename = "tokensTotal")]
        tokens_total: u32,
    },
    Queue {
        position: usize,
    },
    Plan {
        step: usize,
        summary: String,
    },
    PlanUpdate {
        steps: Vec<PlanStep>,
        #[serde(rename = "activeLabel", skip_serializing_if = "Option::is_none")]
        active_label: Option<String>,
    },
    SubagentStart {
        #[serde(rename = "agentId")]
        agent_id: String,
        role: String,
        badge: String,
        #[serde(skip_serializing_if = "Option::is_none")]
        detail: Option<String>,
    },
    SubagentEnd {
        #[serde(rename = "agentId")]
        agent_id: String,
        ok: bool,
        summary: String,
        #[serde(rename = "durationMs")]
        duration_ms: u64,
    },
    Search {
        tool: String,
    },
    Sources {
        items: Vec<SourceItem>,
    },
    Doc {
        pages: Vec<u32>,
        partial: bool,
    },
    Thinking {
        text: String,
    },
    ToolCall {
        #[serde(rename = "callId")]
        call_id: String,
        step: usize,
        name: String,
        arguments: Value,
    },
    ConfirmRequired {
        #[serde(rename = "confirmId")]
        confirm_id: String,
        #[serde(rename = "callId")]
        call_id: String,
        tool: String,
        reason: String,
        arguments: Value,
        #[serde(rename = "timeoutSec")]
        timeout_sec: u64,
    },
    ToolResult {
        #[serde(rename = "callId")]
        call_id: String,
        name: String,
        ok: bool,
        summary: String,
        #[serde(rename = "durationMs")]
        duration_ms: u64,
    },
    Verify {
        #[serde(rename = "callId")]
        call_id: String,
        passed: bool,
        notes: String,
    },
    Artifact {
        kind: ArtifactKind,
        id: String,
        title: String,
        #[serde(skip_serializing_if = "Option::is_none")]
        url: Option<String>,
        mime: String,
    },
    Token {
        text: String,
    },
    Done {
        v: u8,
        #[serde(rename = "runId")]
        run_id: String,
        steps: usize,
        tokens: u32,
        remaining: u32,
        #[serde(rename = "tokensLeft")]
        tokens_left: u32,
    },
    Error {
        code: String,
        message: String,
    },
}

impl SseEvent {
    pub fn event_name(&self) -> &'static str {
        match self {
            SseEvent::Start { .. } => "start",
            SseEvent::Queue { .. } => "queue",
            SseEvent::Plan { .. } => "plan",
            SseEvent::PlanUpdate { .. } => "plan_update",
            SseEvent::SubagentStart { .. } => "subagent_start",
            SseEvent::SubagentEnd { .. } => "subagent_end",
            SseEvent::Search { .. } => "search",
            SseEvent::Sources { .. } => "sources",
            SseEvent::Doc { .. } => "doc",
            SseEvent::Thinking { .. } => "thinking",
            SseEvent::ToolCall { .. } => "tool_call",
            SseEvent::ConfirmRequired { .. } => "confirm_required",
            SseEvent::ToolResult { .. } => "tool_result",
            SseEvent::Verify { .. } => "verify",
            SseEvent::Artifact { .. } => "artifact",
            SseEvent::Token { .. } => "token",
            SseEvent::Done { .. } => "done",
            SseEvent::Error { .. } => "error",
        }
    }

    pub fn data_json(&self) -> String {
        let v = serde_json::to_value(self).unwrap_or(Value::Null);
        v.get("data").cloned().unwrap_or(Value::Null).to_string()
    }
}

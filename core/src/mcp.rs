use crate::contract::{ToolPolicy, ToolSpec};
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use std::collections::HashMap;
use std::sync::Arc;
use std::time::{Duration, Instant};
use tokio::sync::RwLock;

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct McpServerConfig {
    pub name: String,
    pub endpoint: String,
    #[serde(default)]
    pub bearer_token: Option<String>,
    #[serde(default = "default_policy")]
    pub default_policy: ToolPolicy,
}

fn default_policy() -> ToolPolicy {
    ToolPolicy::RequireConfirm
}

#[derive(Debug, Clone)]
pub struct McpRegisteredTool {
    pub server_name: String,
    pub remote_name: String,
    pub spec: ToolSpec,
}

/// Model Context Protocol (JSON-RPC 2.0 over HTTP) eklenti yöneticisi.
/// Her harici MCP aracı güvenlik gereği varsayılan olarak `RequireConfirm` ile eklenir
/// ve `mcp__<sunucu>__<arac>` ad alanında izole edilir.
pub struct McpHub {
    client: reqwest::Client,
    servers: RwLock<HashMap<String, McpServerConfig>>,
    tools: RwLock<HashMap<String, McpRegisteredTool>>,
}

impl McpHub {
    pub fn new() -> Arc<Self> {
        let client = reqwest::Client::builder()
            .user_agent("mihenk-core-mcp/0.2")
            .timeout(Duration::from_secs(30))
            .build()
            .expect("mcp reqwest client");
        Arc::new(Self {
            client,
            servers: RwLock::new(HashMap::new()),
            tools: RwLock::new(HashMap::new()),
        })
    }

    /// MCP sunucusunu kaydeder ve JSON-RPC `tools/list` ile araçlarını keşfeder.
    pub async fn register_and_discover(&self, cfg: McpServerConfig) -> Result<Vec<ToolSpec>, String> {
        let payload = json!({
            "jsonrpc": "2.0",
            "id": 1,
            "method": "tools/list",
            "params": {}
        });
        let mut req = self.client.post(&cfg.endpoint).json(&payload);
        if let Some(tok) = &cfg.bearer_token {
            req = req.bearer_auth(tok);
        }
        let resp = req
            .send()
            .await
            .map_err(|e| format!("MCP sunucusuna bağlanılamadı ({}): {e}", cfg.name))?;
        if !resp.status().is_success() {
            return Err(format!("MCP tools/list HTTP {}", resp.status()));
        }
        let body: Value = resp.json().await.map_err(|e| format!("MCP JSON hatası: {e}"))?;
        let discovered = parse_tools_list(&cfg, &body);

        self.servers.write().await.insert(cfg.name.clone(), cfg.clone());
        let mut tmap = self.tools.write().await;
        let mut specs = Vec::with_capacity(discovered.len());
        for item in discovered {
            specs.push(item.spec.clone());
            tmap.insert(item.spec.name.clone(), item);
        }
        Ok(specs)
    }

    pub async fn list_servers(&self) -> Vec<McpServerConfig> {
        self.servers
            .read()
            .await
            .values()
            .map(|c| McpServerConfig {
                name: c.name.clone(),
                endpoint: c.endpoint.clone(),
                bearer_token: None, // token asla dışarı sızmaz
                default_policy: c.default_policy,
            })
            .collect()
    }

    pub async fn list_specs(&self) -> Vec<ToolSpec> {
        self.tools.read().await.values().map(|t| t.spec.clone()).collect()
    }

    pub async fn get_spec(&self, full_name: &str) -> Option<ToolSpec> {
        self.tools.read().await.get(full_name).map(|t| t.spec.clone())
    }

    pub async fn call_tool(&self, full_name: &str, arguments: Value) -> (bool, String, String, u64) {
        let t0 = Instant::now();
        let entry = match self.tools.read().await.get(full_name).cloned() {
            Some(e) => e,
            None => return (false, format!("MCP aracı bulunamadı: {full_name}"), String::new(), 0),
        };
        let cfg = match self.servers.read().await.get(&entry.server_name).cloned() {
            Some(c) => c,
            None => return (false, format!("MCP sunucusu bulunamadı: {}", entry.server_name), String::new(), 0),
        };

        let payload = json!({
            "jsonrpc": "2.0",
            "id": 2,
            "method": "tools/call",
            "params": {
                "name": entry.remote_name,
                "arguments": arguments
            }
        });
        let mut req = self.client.post(&cfg.endpoint).json(&payload);
        if let Some(tok) = &cfg.bearer_token {
            req = req.bearer_auth(tok);
        }
        match req.send().await {
            Ok(r) if r.status().is_success() => {
                let txt = r.text().await.unwrap_or_default();
                (
                    true,
                    format!("MCP '{}' aracı tamamlandı.", entry.remote_name),
                    txt,
                    t0.elapsed().as_millis() as u64,
                )
            }
            Ok(r) => (
                false,
                format!("MCP HTTP hata ({})", r.status()),
                r.text().await.unwrap_or_default(),
                t0.elapsed().as_millis() as u64,
            ),
            Err(e) => (
                false,
                format!("MCP bağlantı hatası: {e}"),
                String::new(),
                t0.elapsed().as_millis() as u64,
            ),
        }
    }
}

pub fn parse_tools_list(cfg: &McpServerConfig, body: &Value) -> Vec<McpRegisteredTool> {
    let mut out = Vec::new();
    let Some(arr) = body["result"]["tools"].as_array() else {
        return out;
    };
    for t in arr {
        let Some(remote_name) = t["name"].as_str() else { continue };
        let desc = t["description"].as_str().unwrap_or("Harici MCP aracı").to_string();
        let schema = t.get("inputSchema").cloned().unwrap_or_else(|| json!({"type": "object"}));
        let full_name = format!("mcp__{}__{}", cfg.name, remote_name);
        out.push(McpRegisteredTool {
            server_name: cfg.name.clone(),
            remote_name: remote_name.to_string(),
            spec: ToolSpec {
                name: full_name,
                description: format!("[MCP:{}] {}", cfg.name, desc),
                policy: cfg.default_policy,
                upstream: format!("mcp:{}", cfg.name),
                parameters: schema,
            },
        });
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn mcp_parser_namespaces_and_defaults_to_confirm() {
        let cfg = McpServerConfig {
            name: "takvim".into(),
            endpoint: "http://127.0.0.1:9999/mcp".into(),
            bearer_token: Some("gizli".into()),
            default_policy: ToolPolicy::RequireConfirm,
        };
        let body = json!({
            "jsonrpc": "2.0",
            "id": 1,
            "result": {
                "tools": [
                    {
                        "name": "etkinlik_ekle",
                        "description": "Takvime yeni toplantı ekler",
                        "inputSchema": {"type": "object", "properties": {"baslik": {"type": "string"}}}
                    }
                ]
            }
        });
        let list = parse_tools_list(&cfg, &body);
        assert_eq!(list.len(), 1);
        assert_eq!(list[0].spec.name, "mcp__takvim__etkinlik_ekle");
        assert_eq!(list[0].spec.policy, ToolPolicy::RequireConfirm);
    }
}

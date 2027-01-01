use rusqlite::{params, Connection};
use serde::Serialize;
use std::path::Path;
use std::sync::Mutex;
use std::time::{SystemTime, UNIX_EPOCH};

#[derive(Debug, Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct RunRecord {
    pub run_id: String,
    pub device_id: String,
    pub model: String,
    pub prompt: String,
    pub status: String,
    pub steps: usize,
    pub tokens: u32,
    pub response: String,
    pub created_at: i64,
    pub updated_at: i64,
}

#[derive(Debug, Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct FeedbackRecord {
    pub id: i64,
    pub device_id: String,
    pub run_id: String,
    pub rating: i32,
    pub note: String,
    pub created_at: i64,
}

#[derive(Debug, Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct ConversationRecord {
    pub id: String,
    pub device_id: String,
    pub title: String,
    pub model: String,
    pub created_at: i64,
    pub updated_at: i64,
}

#[derive(Debug, Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct MessageRecord {
    pub id: i64,
    pub conversation_id: String,
    pub role: String,
    pub content: String,
    pub meta_json: String,
    pub created_at: i64,
}

#[derive(Debug, Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct StepRecord {
    pub id: i64,
    pub run_id: String,
    pub step_no: usize,
    pub kind: String,
    pub tool_name: String,
    pub payload_json: String,
    pub ok: bool,
    pub created_at: i64,
}

pub struct TaskStore {
    conn: Mutex<Connection>,
}

fn now_ts() -> i64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs() as i64)
        .unwrap_or(0)
}

impl TaskStore {
    pub fn open<P: AsRef<Path>>(path: P) -> Result<Self, String> {
        if let Some(parent) = path.as_ref().parent() {
            if !parent.as_os_str().is_empty() {
                let _ = std::fs::create_dir_all(parent);
            }
        }
        let conn = Connection::open(path).map_err(|e| format!("SQLite açılamadı: {e}"))?;
        let store = Self { conn: Mutex::new(conn) };
        store.init_schema()?;
        Ok(store)
    }

    pub fn open_in_memory() -> Result<Self, String> {
        let conn = Connection::open_in_memory().map_err(|e| format!("SQLite bellek hatası: {e}"))?;
        let store = Self { conn: Mutex::new(conn) };
        store.init_schema()?;
        Ok(store)
    }

    fn init_schema(&self) -> Result<(), String> {
        let c = self.conn.lock().map_err(|_| "DB lock hatası".to_string())?;
        c.execute_batch(
            "PRAGMA journal_mode=WAL;
             PRAGMA foreign_keys=ON;
             CREATE TABLE IF NOT EXISTS runs (
               run_id TEXT PRIMARY KEY,
               device_id TEXT NOT NULL,
               model TEXT NOT NULL,
               prompt TEXT NOT NULL,
               status TEXT NOT NULL,
               steps INTEGER NOT NULL DEFAULT 0,
               tokens INTEGER NOT NULL DEFAULT 0,
               response TEXT NOT NULL DEFAULT '',
               created_at INTEGER NOT NULL,
               updated_at INTEGER NOT NULL
             );
             CREATE TABLE IF NOT EXISTS run_steps (
               id INTEGER PRIMARY KEY AUTOINCREMENT,
               run_id TEXT NOT NULL,
               step_no INTEGER NOT NULL,
               kind TEXT NOT NULL,
               tool_name TEXT NOT NULL DEFAULT '',
               payload_json TEXT NOT NULL,
               ok INTEGER NOT NULL DEFAULT 1,
               created_at INTEGER NOT NULL,
               FOREIGN KEY(run_id) REFERENCES runs(run_id) ON DELETE CASCADE
             );
             CREATE TABLE IF NOT EXISTS feedback (
               id INTEGER PRIMARY KEY AUTOINCREMENT,
               device_id TEXT NOT NULL DEFAULT '',
               run_id TEXT NOT NULL DEFAULT '',
               rating INTEGER NOT NULL,
               note TEXT NOT NULL DEFAULT '',
               created_at INTEGER NOT NULL
             );
             CREATE TABLE IF NOT EXISTS conversations (
               id TEXT PRIMARY KEY,
               device_id TEXT NOT NULL DEFAULT '',
               title TEXT NOT NULL,
               model TEXT NOT NULL DEFAULT 'magibu-melez',
               created_at INTEGER NOT NULL,
               updated_at INTEGER NOT NULL
             );
             CREATE TABLE IF NOT EXISTS messages (
               id INTEGER PRIMARY KEY AUTOINCREMENT,
               conversation_id TEXT NOT NULL,
               role TEXT NOT NULL,
               content TEXT NOT NULL,
               meta_json TEXT NOT NULL DEFAULT '{}',
               created_at INTEGER NOT NULL,
               FOREIGN KEY(conversation_id) REFERENCES conversations(id) ON DELETE CASCADE
             );
             CREATE INDEX IF NOT EXISTS idx_runs_device ON runs(device_id, created_at DESC);
             CREATE INDEX IF NOT EXISTS idx_steps_run ON run_steps(run_id, id ASC);
             CREATE INDEX IF NOT EXISTS idx_conv_device ON conversations(device_id, updated_at DESC);
             CREATE INDEX IF NOT EXISTS idx_msg_conv ON messages(conversation_id, id ASC);",
        )
        .map_err(|e| format!("SQLite şema hatası: {e}"))?;
        Ok(())
    }

    pub fn create_run(&self, run_id: &str, device_id: &str, model: &str, prompt: &str) {
        if let Ok(c) = self.conn.lock() {
            let ts = now_ts();
            let _ = c.execute(
                "INSERT OR REPLACE INTO runs(run_id, device_id, model, prompt, status, steps, tokens, response, created_at, updated_at)
                 VALUES(?1, ?2, ?3, ?4, 'running', 0, 0, '', ?5, ?5)",
                params![run_id, device_id, model, prompt, ts],
            );
        }
    }

    pub fn log_step(&self, run_id: &str, step_no: usize, kind: &str, tool_name: &str, payload_json: &str, ok: bool) {
        if let Ok(c) = self.conn.lock() {
            let ts = now_ts();
            let _ = c.execute(
                "INSERT INTO run_steps(run_id, step_no, kind, tool_name, payload_json, ok, created_at)
                 VALUES(?1, ?2, ?3, ?4, ?5, ?6, ?7)",
                params![run_id, step_no as i64, kind, tool_name, payload_json, if ok { 1 } else { 0 }, ts],
            );
        }
    }

    pub fn finish_run(&self, run_id: &str, status: &str, steps: usize, tokens: u32, response: &str) {
        if let Ok(c) = self.conn.lock() {
            let ts = now_ts();
            let _ = c.execute(
                "UPDATE runs SET status=?1, steps=?2, tokens=?3, response=?4, updated_at=?5 WHERE run_id=?6",
                params![status, steps as i64, tokens as i64, response, ts, run_id],
            );
        }
    }

    pub fn list_runs(&self, device_id: &str, limit: usize) -> Vec<RunRecord> {
        let Ok(c) = self.conn.lock() else { return vec![] };
        let mut stmt = match c.prepare(
            "SELECT run_id, device_id, model, prompt, status, steps, tokens, response, created_at, updated_at
             FROM runs WHERE (?1 = '' OR device_id = ?1)
             ORDER BY created_at DESC LIMIT ?2",
        ) {
            Ok(s) => s,
            Err(_) => return vec![],
        };
        let rows = stmt.query_map(params![device_id, limit as i64], |r| {
            Ok(RunRecord {
                run_id: r.get(0)?,
                device_id: r.get(1)?,
                model: r.get(2)?,
                prompt: r.get(3)?,
                status: r.get(4)?,
                steps: r.get::<_, i64>(5)? as usize,
                tokens: r.get::<_, i64>(6)? as u32,
                response: r.get(7)?,
                created_at: r.get(8)?,
                updated_at: r.get(9)?,
            })
        });
        match rows {
            Ok(iter) => iter.filter_map(Result::ok).collect(),
            Err(_) => vec![],
        }
    }

    pub fn get_run(&self, run_id: &str) -> Option<RunRecord> {
        let Ok(c) = self.conn.lock() else { return None };
        let mut stmt = c
            .prepare(
                "SELECT run_id, device_id, model, prompt, status, steps, tokens, response, created_at, updated_at
                 FROM runs WHERE run_id = ?1 LIMIT 1",
            )
            .ok()?;
        stmt.query_row(params![run_id], |r| {
            Ok(RunRecord {
                run_id: r.get(0)?,
                device_id: r.get(1)?,
                model: r.get(2)?,
                prompt: r.get(3)?,
                status: r.get(4)?,
                steps: r.get::<_, i64>(5)? as usize,
                tokens: r.get::<_, i64>(6)? as u32,
                response: r.get(7)?,
                created_at: r.get(8)?,
                updated_at: r.get(9)?,
            })
        })
        .ok()
    }

    pub fn list_steps(&self, run_id: &str) -> Vec<StepRecord> {
        let Ok(c) = self.conn.lock() else { return vec![] };
        let mut stmt = match c.prepare(
            "SELECT id, run_id, step_no, kind, tool_name, payload_json, ok, created_at
             FROM run_steps WHERE run_id = ?1 ORDER BY id ASC",
        ) {
            Ok(s) => s,
            Err(_) => return vec![],
        };
        let rows = stmt.query_map(params![run_id], |r| {
            Ok(StepRecord {
                id: r.get(0)?,
                run_id: r.get(1)?,
                step_no: r.get::<_, i64>(2)? as usize,
                kind: r.get(3)?,
                tool_name: r.get(4)?,
                payload_json: r.get(5)?,
                ok: r.get::<_, i64>(6)? != 0,
                created_at: r.get(7)?,
            })
        });
        match rows {
            Ok(iter) => iter.filter_map(Result::ok).collect(),
            Err(_) => vec![],
        }
    }

    pub fn insert_feedback(&self, device_id: &str, run_id: &str, rating: i32, note: &str) -> Result<i64, String> {
        let c = self.conn.lock().map_err(|_| "DB lock hatası".to_string())?;
        let ts = now_ts();
        c.execute(
            "INSERT INTO feedback(device_id, run_id, rating, note, created_at) VALUES(?1, ?2, ?3, ?4, ?5)",
            params![device_id, run_id, rating, note, ts],
        )
        .map_err(|e| format!("Geri bildirim kaydedilemedi: {e}"))?;
        Ok(c.last_insert_rowid())
    }

    pub fn list_feedback(&self, limit: usize) -> Vec<FeedbackRecord> {
        let Ok(c) = self.conn.lock() else { return vec![] };
        let mut stmt = match c.prepare(
            "SELECT id, device_id, run_id, rating, note, created_at FROM feedback ORDER BY id DESC LIMIT ?1",
        ) {
            Ok(s) => s,
            Err(_) => return vec![],
        };
        let rows = stmt.query_map(params![limit as i64], |r| {
            Ok(FeedbackRecord {
                id: r.get(0)?,
                device_id: r.get(1)?,
                run_id: r.get(2)?,
                rating: r.get(3)?,
                note: r.get(4)?,
                created_at: r.get(5)?,
            })
        });
        match rows {
            Ok(iter) => iter.filter_map(Result::ok).collect(),
            Err(_) => vec![],
        }
    }

    pub fn upsert_conversation(&self, id: &str, device_id: &str, title: &str, model: &str) -> Result<(), String> {
        let c = self.conn.lock().map_err(|_| "DB lock hatası".to_string())?;
        let ts = now_ts();
        c.execute(
            "INSERT INTO conversations(id, device_id, title, model, created_at, updated_at)
             VALUES(?1, ?2, ?3, ?4, ?5, ?5)
             ON CONFLICT(id) DO UPDATE SET title=excluded.title, model=excluded.model, updated_at=excluded.updated_at",
            params![id, device_id, title, model, ts],
        )
        .map_err(|e| format!("Sohbet kaydedilemedi: {e}"))?;
        Ok(())
    }

    pub fn list_conversations(&self, device_id: &str, limit: usize) -> Vec<ConversationRecord> {
        let Ok(c) = self.conn.lock() else { return vec![] };
        let mut stmt = match c.prepare(
            "SELECT id, device_id, title, model, created_at, updated_at
             FROM conversations WHERE (?1 = '' OR device_id = ?1)
             ORDER BY updated_at DESC LIMIT ?2",
        ) {
            Ok(s) => s,
            Err(_) => return vec![],
        };
        let rows = stmt.query_map(params![device_id, limit as i64], |r| {
            Ok(ConversationRecord {
                id: r.get(0)?,
                device_id: r.get(1)?,
                title: r.get(2)?,
                model: r.get(3)?,
                created_at: r.get(4)?,
                updated_at: r.get(5)?,
            })
        });
        match rows {
            Ok(iter) => iter.filter_map(Result::ok).collect(),
            Err(_) => vec![],
        }
    }

    pub fn append_message(&self, conversation_id: &str, role: &str, content: &str, meta_json: &str) -> Result<i64, String> {
        let c = self.conn.lock().map_err(|_| "DB lock hatası".to_string())?;
        let ts = now_ts();
        c.execute(
            "INSERT INTO messages(conversation_id, role, content, meta_json, created_at)
             VALUES(?1, ?2, ?3, ?4, ?5)",
            params![conversation_id, role, content, meta_json, ts],
        )
        .map_err(|e| format!("Mesaj kaydedilemedi: {e}"))?;
        let row_id = c.last_insert_rowid();
        let _ = c.execute(
            "UPDATE conversations SET updated_at=?1 WHERE id=?2",
            params![ts, conversation_id],
        );
        Ok(row_id)
    }

    pub fn list_messages(&self, conversation_id: &str, limit: usize) -> Vec<MessageRecord> {
        let Ok(c) = self.conn.lock() else { return vec![] };
        let mut stmt = match c.prepare(
            "SELECT id, conversation_id, role, content, meta_json, created_at
             FROM messages WHERE conversation_id = ?1 ORDER BY id ASC LIMIT ?2",
        ) {
            Ok(s) => s,
            Err(_) => return vec![],
        };
        let rows = stmt.query_map(params![conversation_id, limit as i64], |r| {
            Ok(MessageRecord {
                id: r.get(0)?,
                conversation_id: r.get(1)?,
                role: r.get(2)?,
                content: r.get(3)?,
                meta_json: r.get(4)?,
                created_at: r.get(5)?,
            })
        });
        match rows {
            Ok(iter) => iter.filter_map(Result::ok).collect(),
            Err(_) => vec![],
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn sqlite_store_persists_runs_and_steps() {
        let store = TaskStore::open_in_memory().expect("in-memory sqlite");
        store.create_run("run-1", "dev-a", "magibu-melez", "Ebruli çiz");
        store.log_step("run-1", 1, "tool_call", "gorsel_ciz", "{\"istem\":\"tabela\"}", true);
        store.finish_run("run-1", "done", 2, 120, "Hazır.");

        let runs = store.list_runs("dev-a", 10);
        assert_eq!(runs.len(), 1);
        assert_eq!(runs[0].status, "done");
        assert_eq!(runs[0].tokens, 120);

        let steps = store.list_steps("run-1");
        assert_eq!(steps.len(), 1);
        assert_eq!(steps[0].tool_name, "gorsel_ciz");
    }

    #[test]
    fn sqlite_store_persists_feedback_and_conversations() {
        let store = TaskStore::open_in_memory().expect("in-memory sqlite");
        let fb_id = store
            .insert_feedback("dev-a", "run-1", 1, "Çok net yanıt")
            .expect("insert feedback");
        assert!(fb_id > 0);
        let fbs = store.list_feedback(10);
        assert_eq!(fbs.len(), 1);
        assert_eq!(fbs[0].rating, 1);
        assert_eq!(fbs[0].note, "Çok net yanıt");

        store
            .upsert_conversation("conv-1", "dev-a", "İTÜ Başvuru", "magibu-melez")
            .expect("upsert conv");
        store
            .upsert_conversation("conv-1", "dev-a", "İTÜ Başvuru Güncel", "magibu-melez")
            .expect("update conv");
        let convs = store.list_conversations("dev-a", 10);
        assert_eq!(convs.len(), 1);
        assert_eq!(convs[0].title, "İTÜ Başvuru Güncel");

        let m1 = store
            .append_message("conv-1", "user", "Merhaba", "{}")
            .expect("msg 1");
        let m2 = store
            .append_message("conv-1", "assistant", "Selam!", "{\"runId\":\"run-1\"}")
            .expect("msg 2");
        assert!(m2 > m1);
        let msgs = store.list_messages("conv-1", 20);
        assert_eq!(msgs.len(), 2);
        assert_eq!(msgs[0].role, "user");
        assert_eq!(msgs[1].content, "Selam!");
    }
}

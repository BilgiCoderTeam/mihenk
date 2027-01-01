use crate::contract::{ArtifactKind, ToolPolicy, ToolSpec};
use async_trait_or_boxed::BoxFuture;
use serde_json::{json, Value};
use std::collections::HashMap;
use std::sync::Arc;
use std::time::Instant;

mod async_trait_or_boxed {
    use std::future::Future;
    use std::pin::Pin;
    pub type BoxFuture<'a, T> = Pin<Box<dyn Future<Output = T> + Send + 'a>>;
}

#[derive(Debug, Clone)]
pub struct ToolArtifact {
    pub kind: ArtifactKind,
    pub id: String,
    pub title: String,
    pub url: Option<String>,
    pub mime: String,
}

#[derive(Debug, Clone)]
pub struct ToolExecOutput {
    pub ok: bool,
    pub summary: String,
    pub raw_output: String,
    pub duration_ms: u64,
    pub artifacts: Vec<ToolArtifact>,
}

pub trait ToolExecutor: Send + Sync {
    fn execute<'a>(
        &'a self,
        tool_name: &'a str,
        arguments: Value,
        device_id: &'a str,
    ) -> BoxFuture<'a, ToolExecOutput>;
}

#[derive(Debug, Clone)]
pub struct Upstreams {
    pub pdf_url: String,
    pub atolye_url: String,
    pub ebruli_url: String,
    pub ebruli_edit_url: String,
    pub ses_url: String,
    pub magibu_base: String,
    pub magibu_key: String,
}

impl Upstreams {
    pub fn from_env() -> Self {
        let ebruli_url = std::env::var("MIHENK_EBRULI_URL")
            .unwrap_or_else(|_| "http://127.0.0.1:19101".into());
        Self {
            pdf_url: std::env::var("MIHENK_PDF_URL")
                .unwrap_or_else(|_| "http://127.0.0.1:8096".into()),
            atolye_url: std::env::var("MIHENK_ATOLYE_URL")
                .unwrap_or_else(|_| "http://127.0.0.1:8098".into()),
            ebruli_edit_url: std::env::var("MIHENK_EBRULI_EDIT_URL")
                .unwrap_or_else(|_| "http://127.0.0.1:19102/duzenle".into()),
            ebruli_url,
            ses_url: std::env::var("MIHENK_SES_URL")
                .unwrap_or_else(|_| "http://127.0.0.1:8091".into()),
            magibu_base: std::env::var("MAGIBU_BASE_URL")
                .unwrap_or_else(|_| "https://api.magibu.ai/v1".into()),
            magibu_key: std::env::var("MAGIBU_API_KEY").unwrap_or_default(),
        }
    }
}

pub struct ToolRegistry {
    specs: Vec<ToolSpec>,
    by_name: HashMap<String, usize>,
    executor: Arc<dyn ToolExecutor>,
}

impl ToolRegistry {
    pub fn default_with_executor(executor: Arc<dyn ToolExecutor>) -> Self {
        let specs = vec![
            ToolSpec {
                name: "plan_guncelle".into(),
                description: "Çok adımlı görevlerde canlı kontrol listesini kullanıcıya gösterir ve günceller.".into(),
                policy: ToolPolicy::Auto,
                upstream: "mihenk-core".into(),
                parameters: json!({
                    "type": "object",
                    "properties": {
                        "aktif_etiket": { "type": "string", "description": "Şu an yapılan işin kısa canlı açıklaması" },
                        "adimlar": {
                            "type": "array",
                            "items": {
                                "type": "object",
                                "properties": {
                                    "baslik": { "type": "string" },
                                    "durum": { "type": "string", "enum": ["pending", "in_progress", "done", "failed"] }
                                },
                                "required": ["baslik", "durum"]
                            }
                        }
                    },
                    "required": ["adimlar"]
                }),
            },
            ToolSpec {
                name: "belge_oku".into(),
                description: "Yüklenmiş PDF/Word/Excel belgesinden soruyla ilgili bölümleri BM25 ile okur.".into(),
                policy: ToolPolicy::Auto,
                upstream: "mihenk-pdf".into(),
                parameters: json!({
                    "type": "object",
                    "properties": {
                        "doc_id": { "type": "string", "description": "Sunucudaki belge kimliği" },
                        "sorgu": { "type": "string", "description": "Aranacak soru veya kavram" }
                    },
                    "required": ["doc_id", "sorgu"]
                }),
            },
            ToolSpec {
                name: "belge_uret".into(),
                description: "İzole bwrap WeasyPrint atölyesinde baskıya hazır Türkçe PDF belge üretir.".into(),
                policy: ToolPolicy::Auto,
                upstream: "mihenk-atolye".into(),
                parameters: json!({
                    "type": "object",
                    "properties": {
                        "baslik": { "type": "string" },
                        "html": { "type": "string", "description": "Belgenin HTML gövdesi" }
                    },
                    "required": ["baslik", "html"]
                }),
            },
            ToolSpec {
                name: "web_ara".into(),
                description: "Güncel bilgi, haber, veri veya internet araştırması gerektiğinde canlı web araması yapar ve özet sonuçlar döndürür (fotoğraf aramak için değil, metin/bilgi aramak için kullanılır).".into(),
                policy: ToolPolicy::Auto,
                upstream: "web".into(),
                parameters: json!({
                    "type": "object",
                    "properties": {
                        "sorgu": { "type": "string", "description": "Arama sorgusu (Türkçe veya İngilizce)" }
                    },
                    "required": ["sorgu"]
                }),
            },
            ToolSpec {
                name: "referans_foto_ara".into(),
                description: "Gerçek bir yer, anıt, yapı, heykel veya şehir simgesi istendiğinde Türkçe Wikipedia ve Wikimedia Commons'tan gerçek referans fotoğrafı bulup getirir; ardından gorsel_duzenle (Ebruli-Edit) ile bu fotoğrafa bakarak doğru çizim yapılır.".into(),
                policy: ToolPolicy::Auto,
                upstream: "wikimedia".into(),
                parameters: json!({
                    "type": "object",
                    "properties": {
                        "sorgu": { "type": "string", "description": "Aranacak yer, anıt veya nesne adı (örn: Samsun Onur Anıtı)" }
                    },
                    "required": ["sorgu"]
                }),
            },
            ToolSpec {
                name: "gorsel_ciz".into(),
                description: "Ebruli 2.6.0 ile Türkçe yazılı, arayüz konsepti veya Türk kültürüne sadık görsel çizer.".into(),
                policy: ToolPolicy::RequireConfirm,
                upstream: "ebruli-2.6".into(),
                parameters: json!({
                    "type": "object",
                    "properties": {
                        "istem": { "type": "string", "description": "Ayrıntılı Türkçe görsel tarifi (yazı varsa çift tırnak içinde belirt)" },
                        "tarz": { "type": "string", "enum": ["", "foto", "suluboya", "yagliboya", "karakalem", "cizgifilm", "piksel", "minyatur"] },
                        "bicim": { "type": "string", "enum": ["kare", "yatay", "dikey"] }
                    },
                    "required": ["istem"]
                }),
            },
            ToolSpec {
                name: "gorsel_duzenle".into(),
                description: "Ebruli-Edit 1.0.0 ile yüklenen veya son üretilen fotoğraftaki Türkçe yazıyı değiştirir ya da fotoğrafa bakarak yeni sahne çizer.".into(),
                policy: ToolPolicy::RequireConfirm,
                upstream: "ebruli-edit-1.0".into(),
                parameters: json!({
                    "type": "object",
                    "properties": {
                        "referans_id": { "type": "string", "description": "Yüklenen veya Wikimedia'dan bulunan referans fotoğraf için 'referans' yazın" },
                        "komut": { "type": "string", "description": "Nesneyi/yapıyı açıkça tarif eden komut. Örn: Yazıyı \"Çiçekçi\" yap  veya  Fotoğraftaki yere bakarak çiz: bronze statue of Atatürk on a rearing horse, rainy sunset evening" },
                        "guc": { "type": "number", "description": "0.55 (yapıyı çok sıkı koru) - 0.80 (ışık/mevsim değiştir) - 1.0 (yazı değiştirme). Boş bırakılırsa otomatik seçilir." }
                    },
                    "required": ["komut"]
                }),
            },
            ToolSpec {
                name: "gorsel_dogrula".into(),
                description: "Üretilen veya verilen görseli Magibu Melez görüşüyle inceleyip harf, renk paleti, yerleşim ve içerik doğruluğunu denetler.".into(),
                policy: ToolPolicy::Auto,
                upstream: "magibu-vision".into(),
                parameters: json!({
                    "type": "object",
                    "properties": {
                        "gorsel_url": { "type": "string", "description": "Son görseli denetlemek için 'son' yazın" },
                        "beklenen": { "type": "string", "description": "Görselde kontrol edilecek yazı, palet veya kalite ölçütü" }
                    },
                    "required": ["beklenen"]
                }),
            },
            ToolSpec {
                name: "seslendir".into(),
                description: "Ahenk TTS ile kısa Türkçe metni ses dosyasına dönüştürür.".into(),
                policy: ToolPolicy::Auto,
                upstream: "mihenk-ses".into(),
                parameters: json!({
                    "type": "object",
                    "properties": {
                        "metin": { "type": "string" }
                    },
                    "required": ["metin"]
                }),
            },
        ];

        let mut by_name = HashMap::new();
        for (i, s) in specs.iter().enumerate() {
            by_name.insert(s.name.clone(), i);
        }
        Self { specs, by_name, executor }
    }

    pub fn list(&self) -> &[ToolSpec] {
        &self.specs
    }

    pub fn get(&self, name: &str) -> Option<&ToolSpec> {
        self.by_name.get(name).map(|&i| &self.specs[i])
    }

    pub fn openai_tools_schema(&self) -> Vec<Value> {
        self.specs
            .iter()
            .filter(|s| s.policy != ToolPolicy::Deny)
            .map(|s| {
                json!({
                    "type": "function",
                    "function": {
                        "name": s.name,
                        "description": s.description,
                        "parameters": s.parameters
                    }
                })
            })
            .collect()
    }

    pub async fn run(&self, name: &str, args: Value, device_id: &str) -> ToolExecOutput {
        self.executor.execute(name, args, device_id).await
    }
}

/// Ebruli 2.6.0 sunucu NDJSON çıktısından son görseli ve açıklamayı ayıklar.
pub fn parse_ebruli_ndjson(body: &str) -> Result<(String, String, Option<f64>), String> {
    let mut tarif = String::new();
    let mut gorsel: Option<String> = None;
    let mut saniye: Option<f64> = None;
    for line in body.lines() {
        let l = line.trim();
        if l.is_empty() {
            continue;
        }
        let Ok(j) = serde_json::from_str::<Value>(l) else {
            continue;
        };
        match j["tur"].as_str().unwrap_or("") {
            "anladi" => {
                if let Some(t) = j["tarif"].as_str() {
                    tarif = t.to_string();
                }
            }
            "bitti" => {
                if let Some(raw) = j["dosya"]
                    .as_str()
                    .or_else(|| j["gorsel"].as_str())
                    .or_else(|| j["resim"].as_str())
                {
                    let url = if raw.starts_with("data:image/") {
                        raw.to_string()
                    } else {
                        let mime = j["mime"].as_str().unwrap_or_else(|| {
                            if raw.starts_with("iVBORw") {
                                "image/png"
                            } else if raw.starts_with("UklGR") {
                                "image/webp"
                            } else {
                                "image/jpeg"
                            }
                        });
                        format!("data:{mime};base64,{raw}")
                    };
                    gorsel = Some(url);
                }
                saniye = j["saniye"].as_f64();
            }
            "hata" => {
                let neden = j["neden"].as_str().or_else(|| j["mesaj"].as_str()).unwrap_or("cizim_hatasi");
                return Err(format!("Ebruli reddetti veya hata verdi: {neden}"));
            }
            _ => {}
        }
    }
    if let Some(g) = gorsel {
        Ok((g, tarif, saniye))
    } else if let Ok(j) = serde_json::from_str::<Value>(body) {
        if let Some(raw) = j["gorsel"].as_str().or_else(|| j["url"].as_str()) {
            let url = if raw.starts_with("data:image/") || raw.starts_with("http") {
                raw.to_string()
            } else {
                format!("data:image/jpeg;base64,{raw}")
            };
            Ok((url, tarif, j["saniye"].as_f64()))
        } else {
            Err(format!("Ebruli görsel döndürmedi: {}", &body[..body.len().min(200)]))
        }
    } else {
        Err("Ebruli akışı görsel üretmeden kapandı.".into())
    }
}

fn url_encode_utf8(s: &str) -> String {
    let mut out = String::with_capacity(s.len() * 2);
    for b in s.as_bytes() {
        match b {
            b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'-' | b'_' | b'.' | b'~' => out.push(*b as char),
            b' ' => out.push_str("%20"),
            _ => out.push_str(&format!("%{:02X}", b)),
        }
    }
    out
}

fn b64_encode(data: &[u8]) -> String {
    const T: &[u8; 64] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    let mut out = String::with_capacity(data.len().div_ceil(3) * 4);
    for chunk in data.chunks(3) {
        let b0 = chunk[0] as u32;
        let b1 = if chunk.len() > 1 { chunk[1] as u32 } else { 0 };
        let b2 = if chunk.len() > 2 { chunk[2] as u32 } else { 0 };
        let n = (b0 << 16) | (b1 << 8) | b2;
        out.push(T[((n >> 18) & 63) as usize] as char);
        out.push(T[((n >> 12) & 63) as usize] as char);
        out.push(if chunk.len() > 1 { T[((n >> 6) & 63) as usize] as char } else { '=' });
        out.push(if chunk.len() > 2 { T[(n & 63) as usize] as char } else { '=' });
    }
    out
}

/// Gerçek yerel Mihenk servislerine HTTP köprüsü (mihenk-pdf, ebruli 2.6, ebruli-edit 1.0, atolye, ses, Magibu Vision, Wikimedia).
pub struct HttpToolExecutor {
    client: reqwest::Client,
    upstreams: Upstreams,
}

impl HttpToolExecutor {
    pub fn new(upstreams: Upstreams) -> Self {
        let client = reqwest::Client::builder()
            .user_agent("mihenk-core/0.2")
            .timeout(std::time::Duration::from_secs(180))
            .build()
            .expect("reqwest client");
        Self { client, upstreams }
    }
}

impl ToolExecutor for HttpToolExecutor {
    fn execute<'a>(
        &'a self,
        tool_name: &'a str,
        arguments: Value,
        device_id: &'a str,
    ) -> BoxFuture<'a, ToolExecOutput> {
        Box::pin(async move {
            let t0 = Instant::now();
            match tool_name {
                "referans_foto_ara" => {
                    let sorgu = arguments.get("sorgu").and_then(|v| v.as_str()).unwrap_or("").trim();
                    if sorgu.is_empty() {
                        return ToolExecOutput {
                            ok: false,
                            summary: "Arama sorgusu boş.".into(),
                            raw_output: json!({ "ok": false, "error": "sorgu_bos" }).to_string(),
                            duration_ms: t0.elapsed().as_millis() as u64,
                            artifacts: vec![],
                        };
                    }
                    let ua = "MihenkAgenticOS/0.2 (https://mihenkai.com.tr)";
                    let mut queries = vec![sorgu.to_string()];
                    // Yazım hatası varsa (örn. "Balıkly Göl") Wikipedia otomatik düzeltme önerisini al
                    let sug_url = format!(
                        "https://tr.wikipedia.org/w/api.php?action=query&list=search&srsearch={}&srlimit=1&srinfo=suggestion&format=json",
                        url_encode_utf8(sorgu)
                    );
                    if let Ok(r) = self.client.get(&sug_url).header("User-Agent", ua).send().await {
                        if let Ok(j) = r.json::<Value>().await {
                            if let Some(sug) = j["query"]["searchinfo"]["suggestion"].as_str() {
                                if !sug.is_empty() && !queries.iter().any(|x| x.eq_ignore_ascii_case(sug)) {
                                    queries.push(sug.to_string());
                                }
                            }
                            if let Some(top_title) = j["query"]["search"][0]["title"].as_str() {
                                if !top_title.is_empty() && !queries.iter().any(|x| x.eq_ignore_ascii_case(top_title)) {
                                    queries.push(top_title.to_string());
                                }
                            }
                        }
                    }

                    let mut found: Option<(String, String, String)> = None; // (title, extract, img_url)

                    // 1) Türkçe Wikipedia (orijinal sorgu + yazım düzeltme önerisi)
                    'wiki_loop: for q_try in &queries {
                        let enc = url_encode_utf8(q_try);
                        let wiki_url = format!(
                            "https://tr.wikipedia.org/w/api.php?action=query&generator=search&gsrsearch={enc}&gsrlimit=5&prop=pageimages|extracts&exintro=1&explaintext=1&exchars=260&piprop=thumbnail&pithumbsize=1024&format=json"
                        );
                        if let Ok(r) = self.client.get(&wiki_url).header("User-Agent", ua).send().await {
                            if let Ok(j) = r.json::<Value>().await {
                                if let Some(pages) = j["query"]["pages"].as_object() {
                                    let mut list: Vec<(u64, &Value)> = pages
                                        .values()
                                        .map(|p| (p["index"].as_u64().unwrap_or(99), p))
                                        .collect();
                                    list.sort_by_key(|(idx, _)| *idx);
                                    for (_, p) in list {
                                        if let Some(src) = p["thumbnail"]["source"].as_str() {
                                            let low = src.to_lowercase();
                                            if !low.contains(".svg") && !low.contains("map") && !low.contains("harita") {
                                                let title = p["title"].as_str().unwrap_or(q_try).to_string();
                                                let ext = p["extract"].as_str().unwrap_or("").to_string();
                                                found = Some((title, ext, src.to_string()));
                                                break 'wiki_loop;
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // 2) Fallback: Wikimedia Commons dosya araması
                    if found.is_none() {
                        for q_try in &queries {
                            let enc = url_encode_utf8(q_try);
                            let c_url = format!(
                                "https://commons.wikimedia.org/w/api.php?action=query&generator=search&gsrnamespace=6&gsrsearch={enc}&gsrlimit=5&prop=imageinfo&iiprop=url&iiurlwidth=1024&format=json"
                            );
                            if let Ok(r) = self.client.get(&c_url).header("User-Agent", ua).send().await {
                                if let Ok(j) = r.json::<Value>().await {
                                    if let Some(pages) = j["query"]["pages"].as_object() {
                                        let mut list: Vec<(u64, &Value)> = pages
                                            .values()
                                            .map(|p| (p["index"].as_u64().unwrap_or(99), p))
                                            .collect();
                                        list.sort_by_key(|(idx, _)| *idx);
                                        for (_, p) in list {
                                            if let Some(src) = p["imageinfo"][0]["thumburl"]
                                                .as_str()
                                                .or_else(|| p["imageinfo"][0]["url"].as_str())
                                            {
                                                let low = src.to_lowercase();
                                                if low.contains(".jpg") || low.contains(".jpeg") || low.contains(".png") {
                                                    let title = p["title"].as_str().unwrap_or(q_try).trim_start_matches("File:").to_string();
                                                    found = Some((title, String::new(), src.to_string()));
                                                    break;
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                            if found.is_some() {
                                break;
                            }
                        }
                    }

                    let Some((title, ext, img_url)) = found else {
                        return ToolExecOutput {
                            ok: false,
                            summary: format!("'{sorgu}' için Wikimedia'da uygun referans fotoğraf bulunamadı."),
                            raw_output: json!({ "ok": false, "sorgu": sorgu }).to_string(),
                            duration_ms: t0.elapsed().as_millis() as u64,
                            artifacts: vec![],
                        };
                    };

                    match self.client.get(&img_url).header("User-Agent", ua).send().await {
                        Ok(r) if r.status().is_success() => {
                            let bytes = r.bytes().await.unwrap_or_default();
                            if bytes.is_empty() || bytes.len() > 10 * 1024 * 1024 {
                                return ToolExecOutput {
                                    ok: false,
                                    summary: "Referans fotoğraf indirilemedi (boyut hatası).".into(),
                                    raw_output: json!({ "ok": false }).to_string(),
                                    duration_ms: t0.elapsed().as_millis() as u64,
                                    artifacts: vec![],
                                };
                            }
                            let mime = if bytes.starts_with(b"\x89PNG") { "image/png" } else { "image/jpeg" };
                            let data_url = format!("data:{mime};base64,{}", b64_encode(&bytes));
                            let ms = t0.elapsed().as_millis() as u64;
                            ToolExecOutput {
                                ok: true,
                                summary: format!("Gerçek referans fotoğraf bulundu: {title}"),
                                raw_output: json!({
                                    "ok": true,
                                    "baslik": title,
                                    "ozet": ext,
                                    "gorsel_id": "son",
                                    "talimat": "Referans fotoğraf 'son' olarak bağlandı. Şimdi gorsel_duzenle aracını referans_id='son' ve 'Fotoğraftaki yere bakarak çiz: ...' komutuyla çağır."
                                })
                                .to_string(),
                                duration_ms: ms,
                                artifacts: vec![ToolArtifact {
                                    kind: ArtifactKind::Image,
                                    id: format!("ref-{ms}"),
                                    title: format!("Referans: {title}"),
                                    url: Some(data_url),
                                    mime: mime.into(),
                                }],
                            }
                        }
                        _ => ToolExecOutput {
                            ok: false,
                            summary: "Wikimedia görseli indirilirken bağlantı hatası oluştu.".into(),
                            raw_output: json!({ "ok": false }).to_string(),
                            duration_ms: t0.elapsed().as_millis() as u64,
                            artifacts: vec![],
                        },
                    }
                }
                "gorsel_ciz" => {
                    let url = format!("{}/ciz", self.upstreams.ebruli_url.trim_end_matches('/'));
                    let istek = arguments
                        .get("istem")
                        .or_else(|| arguments.get("istek"))
                        .and_then(|v| v.as_str())
                        .unwrap_or("");
                    let tarz = arguments.get("tarz").and_then(|v| v.as_str()).unwrap_or("");
                    let bicim = arguments.get("bicim").and_then(|v| v.as_str()).unwrap_or("kare");
                    let resp = self
                        .client
                        .post(&url)
                        .header("X-Device-Id", device_id)
                        .json(&json!({ "istek": istek, "istem": istek, "tarz": tarz, "bicim": bicim }))
                        .send()
                        .await;
                    match resp {
                        Ok(r) if r.status().is_success() => {
                            let txt = r.text().await.unwrap_or_default();
                            match parse_ebruli_ndjson(&txt) {
                                Ok((data_url, tarif, sn)) => {
                                    let ms = t0.elapsed().as_millis() as u64;
                                    ToolExecOutput {
                                        ok: true,
                                        summary: format!(
                                            "Ebruli 2.6.0 görseli üretildi ({:.1} sn).",
                                            sn.unwrap_or(ms as f64 / 1000.0)
                                        ),
                                        raw_output: json!({
                                            "ok": true,
                                            "gorsel_id": "son",
                                            "tarif": tarif,
                                            "saniye": sn
                                        })
                                        .to_string(),
                                        duration_ms: ms,
                                        artifacts: vec![ToolArtifact {
                                            kind: ArtifactKind::Image,
                                            id: format!("ebruli-{ms}"),
                                            title: "Ebruli 2.6.0".into(),
                                            url: Some(data_url),
                                            mime: "image/jpeg".into(),
                                        }],
                                    }
                                }
                                Err(e) => ToolExecOutput {
                                    ok: false,
                                    summary: e.clone(),
                                    raw_output: json!({ "ok": false, "error": e }).to_string(),
                                    duration_ms: t0.elapsed().as_millis() as u64,
                                    artifacts: vec![],
                                },
                            }
                        }
                        Ok(r) => ToolExecOutput {
                            ok: false,
                            summary: format!("Ebruli hata döndü ({})", r.status()),
                            raw_output: r.text().await.unwrap_or_default(),
                            duration_ms: t0.elapsed().as_millis() as u64,
                            artifacts: vec![],
                        },
                        Err(e) => ToolExecOutput {
                            ok: false,
                            summary: format!("Ebruli erişim hatası: {e}"),
                            raw_output: String::new(),
                            duration_ms: t0.elapsed().as_millis() as u64,
                            artifacts: vec![],
                        },
                    }
                }
                "gorsel_duzenle" => {
                    let foto = arguments
                        .get("foto")
                        .and_then(|v| v.as_str())
                        .unwrap_or("");
                    let komut = arguments.get("komut").and_then(|v| v.as_str()).unwrap_or("");
                    let adim = arguments.get("adim").and_then(|v| v.as_u64()).unwrap_or(24);
                    let cfg = arguments.get("cfg").and_then(|v| v.as_f64()).unwrap_or(4.0);
                    let tohum = arguments.get("tohum").and_then(|v| v.as_u64()).unwrap_or(1);
                    let mut payload = json!({ "foto": foto, "komut": komut, "adim": adim, "cfg": cfg, "tohum": tohum });
                    if let Some(g) = arguments.get("guc").and_then(|v| v.as_f64()) {
                        payload["guc"] = json!(g);
                    }
                    if foto.is_empty() {
                        return ToolExecOutput {
                            ok: false,
                            summary: "Düzenlenecek referans fotoğraf bulunamadı; önce bir fotoğraf yükleyin veya görsel çizin.".into(),
                            raw_output: json!({ "ok": false, "error": "referans_yok" }).to_string(),
                            duration_ms: t0.elapsed().as_millis() as u64,
                            artifacts: vec![],
                        };
                    }
                    let resp = self
                        .client
                        .post(&self.upstreams.ebruli_edit_url)
                        .header("X-Device-Id", device_id)
                        .json(&payload)
                        .send()
                        .await;
                    match resp {
                        Ok(r) if r.status().is_success() => {
                            let j: Value = r.json().await.unwrap_or(Value::Null);
                            let gorsel = j["gorsel"].as_str().map(|s| s.to_string());
                            let sn = j["saniye"].as_f64();
                            let ms = t0.elapsed().as_millis() as u64;
                            if let Some(url) = gorsel {
                                ToolExecOutput {
                                    ok: true,
                                    summary: format!(
                                        "Ebruli-Edit 1.0.0 düzenlemesi tamamlandı ({:.1} sn).",
                                        sn.unwrap_or(ms as f64 / 1000.0)
                                    ),
                                    raw_output: json!({ "ok": true, "gorsel_id": "son", "saniye": sn }).to_string(),
                                    duration_ms: ms,
                                    artifacts: vec![ToolArtifact {
                                        kind: ArtifactKind::Image,
                                        id: format!("edit-{ms}"),
                                        title: "Ebruli-Edit 1.0.0".into(),
                                        url: Some(url),
                                        mime: "image/jpeg".into(),
                                    }],
                                }
                            } else {
                                ToolExecOutput {
                                    ok: false,
                                    summary: "Ebruli-Edit görsel döndürmedi.".into(),
                                    raw_output: j.to_string(),
                                    duration_ms: ms,
                                    artifacts: vec![],
                                }
                            }
                        }
                        Ok(r) => ToolExecOutput {
                            ok: false,
                            summary: format!("Ebruli-Edit hata döndü ({})", r.status()),
                            raw_output: r.text().await.unwrap_or_default(),
                            duration_ms: t0.elapsed().as_millis() as u64,
                            artifacts: vec![],
                        },
                        Err(e) => ToolExecOutput {
                            ok: false,
                            summary: format!("Ebruli-Edit erişilemedi: {e}"),
                            raw_output: String::new(),
                            duration_ms: t0.elapsed().as_millis() as u64,
                            artifacts: vec![],
                        },
                    }
                }
                "gorsel_dogrula" => {
                    let gorsel_url = arguments.get("gorsel_url").and_then(|v| v.as_str()).unwrap_or("");
                    let beklenen = arguments
                        .get("beklenen")
                        .and_then(|v| v.as_str())
                        .unwrap_or("Genel görsel kalite, Türkçe yazım, renk paleti ve yerleşim tutarlılığını değerlendir.");
                    if gorsel_url.is_empty() {
                        return ToolExecOutput {
                            ok: false,
                            summary: "Denetlenecek görsel bulunamadı.".into(),
                            raw_output: json!({ "passed": false, "notes": "gorsel_yok" }).to_string(),
                            duration_ms: t0.elapsed().as_millis() as u64,
                            artifacts: vec![],
                        };
                    }
                    if self.upstreams.magibu_key.is_empty() {
                        return ToolExecOutput {
                            ok: false,
                            summary: "MAGIBU_API_KEY tanımlı değil; görsel denetimi yapılamadı.".into(),
                            raw_output: json!({ "passed": false, "notes": "API anahtarı eksik" }).to_string(),
                            duration_ms: t0.elapsed().as_millis() as u64,
                            artifacts: vec![],
                        };
                    }
                    let url = format!("{}/chat/completions", self.upstreams.magibu_base.trim_end_matches('/'));
                    let body = json!({
                        "model": "magibu-melez",
                        "max_tokens": 512,
                        "messages": [
                            {
                                "role": "system",
                                "content": "Sen titiz bir Türkçe görsel denetçisisin. Görseli incele, varsa Türkçe harf hatalarını, renk paleti ve tasarım sorunlarını kısaca listele. İlk satırda sadece GECTI veya DUZELTME_GEREKLI yaz."
                            },
                            {
                                "role": "user",
                                "content": [
                                    { "type": "text", "text": format!("Denetim ölçütü: {beklenen}") },
                                    { "type": "image_url", "image_url": { "url": gorsel_url } }
                                ]
                            }
                        ]
                    });
                    match self
                        .client
                        .post(&url)
                        .bearer_auth(&self.upstreams.magibu_key)
                        .json(&body)
                        .send()
                        .await
                    {
                        Ok(r) if r.status().is_success() => {
                            let j: Value = r.json().await.unwrap_or(Value::Null);
                            let report = j["choices"][0]["message"]["content"]
                                .as_str()
                                .unwrap_or("Görsel incelendi.")
                                .to_string();
                            let passed = !report.to_uppercase().contains("DUZELTME_GEREKLI");
                            ToolExecOutput {
                                ok: true,
                                summary: if passed {
                                    "Melez Vision denetimi geçti.".into()
                                } else {
                                    "Melez Vision düzeltme önerdi.".into()
                                },
                                raw_output: json!({ "passed": passed, "report": report }).to_string(),
                                duration_ms: t0.elapsed().as_millis() as u64,
                                artifacts: vec![],
                            }
                        }
                        Ok(r) => ToolExecOutput {
                            ok: false,
                            summary: format!("Melez Vision HTTP {} döndü.", r.status()),
                            raw_output: r.text().await.unwrap_or_default(),
                            duration_ms: t0.elapsed().as_millis() as u64,
                            artifacts: vec![],
                        },
                        Err(e) => ToolExecOutput {
                            ok: false,
                            summary: format!("Melez Vision bağlantı hatası: {e}"),
                            raw_output: String::new(),
                            duration_ms: t0.elapsed().as_millis() as u64,
                            artifacts: vec![],
                        },
                    }
                }
                "web_ara" => {
                    let sorgu = arguments
                        .get("sorgu")
                        .or_else(|| arguments.get("query"))
                        .and_then(|v| v.as_str())
                        .unwrap_or("")
                        .trim();
                    if sorgu.is_empty() {
                        return ToolExecOutput {
                            ok: false,
                            summary: "Arama sorgusu boş olamaz.".into(),
                            raw_output: String::new(),
                            duration_ms: t0.elapsed().as_millis() as u64,
                            artifacts: vec![],
                        };
                    }
                    let results = live_web_search(&self.client, sorgu).await;
                    let ok = !results.is_empty();
                    let summary = if ok {
                        format!("Web araması tamamlandı ({} sonuç).", results.len())
                    } else {
                        "Web aramasında uygun özet bulunamadı.".into()
                    };
                    ToolExecOutput {
                        ok,
                        summary,
                        raw_output: json!({ "sorgu": sorgu, "sonuclar": results }).to_string(),
                        duration_ms: t0.elapsed().as_millis() as u64,
                        artifacts: vec![],
                    }
                }
                "belge_oku" => {
                    let doc_id = arguments.get("doc_id").and_then(|v| v.as_str()).unwrap_or("");
                    let sorgu = arguments.get("sorgu").and_then(|v| v.as_str()).unwrap_or("");
                    let url = format!("{}/select", self.upstreams.pdf_url);
                    let resp = self
                        .client
                        .post(&url)
                        .json(&json!({ "id": doc_id, "query": sorgu }))
                        .send()
                        .await;
                    match resp {
                        Ok(r) if r.status().is_success() => ToolExecOutput {
                            ok: true,
                            summary: "Belgeden ilgili bölümler okundu.".into(),
                            raw_output: r.text().await.unwrap_or_default(),
                            duration_ms: t0.elapsed().as_millis() as u64,
                            artifacts: vec![],
                        },
                        Ok(r) => ToolExecOutput {
                            ok: false,
                            summary: format!("PDF servisi hatası ({})", r.status()),
                            raw_output: r.text().await.unwrap_or_default(),
                            duration_ms: t0.elapsed().as_millis() as u64,
                            artifacts: vec![],
                        },
                        Err(e) => ToolExecOutput {
                            ok: false,
                            summary: format!("PDF servisi erişilemedi: {e}"),
                            raw_output: String::new(),
                            duration_ms: t0.elapsed().as_millis() as u64,
                            artifacts: vec![],
                        },
                    }
                }
                "belge_uret" => {
                    let baslik = arguments.get("baslik").and_then(|v| v.as_str()).unwrap_or("Belge");
                    let html = arguments.get("html").and_then(|v| v.as_str()).unwrap_or("");
                    let url = format!("{}/uret", self.upstreams.atolye_url);
                    let resp = self
                        .client
                        .post(&url)
                        .json(&json!({ "baslik": baslik, "html": html }))
                        .send()
                        .await;
                    match resp {
                        Ok(r) if r.status().is_success() => ToolExecOutput {
                            ok: true,
                            summary: "PDF belge atölyede üretildi.".into(),
                            raw_output: r.text().await.unwrap_or_default(),
                            duration_ms: t0.elapsed().as_millis() as u64,
                            artifacts: vec![],
                        },
                        Ok(r) => ToolExecOutput {
                            ok: false,
                            summary: format!("Atölye hatası ({})", r.status()),
                            raw_output: r.text().await.unwrap_or_default(),
                            duration_ms: t0.elapsed().as_millis() as u64,
                            artifacts: vec![],
                        },
                        Err(e) => ToolExecOutput {
                            ok: false,
                            summary: format!("Atölye erişilemedi: {e}"),
                            raw_output: String::new(),
                            duration_ms: t0.elapsed().as_millis() as u64,
                            artifacts: vec![],
                        },
                    }
                }
                "seslendir" => {
                    let metin = arguments.get("metin").and_then(|v| v.as_str()).unwrap_or("");
                    let url = format!("{}/tts", self.upstreams.ses_url);
                    let resp = self
                        .client
                        .post(&url)
                        .json(&json!({ "text": metin }))
                        .send()
                        .await;
                    match resp {
                        Ok(r) if r.status().is_success() => ToolExecOutput {
                            ok: true,
                            summary: "Ahenk TTS ile ses üretildi.".into(),
                            raw_output: format!("{{\"bytes\":{}}}", r.content_length().unwrap_or(0)),
                            duration_ms: t0.elapsed().as_millis() as u64,
                            artifacts: vec![],
                        },
                        Ok(r) => ToolExecOutput {
                            ok: false,
                            summary: format!("Ses servisi hatası ({})", r.status()),
                            raw_output: r.text().await.unwrap_or_default(),
                            duration_ms: t0.elapsed().as_millis() as u64,
                            artifacts: vec![],
                        },
                        Err(e) => ToolExecOutput {
                            ok: false,
                            summary: format!("Ses servisi erişilemedi: {e}"),
                            raw_output: String::new(),
                            duration_ms: t0.elapsed().as_millis() as u64,
                            artifacts: vec![],
                        },
                    }
                }
                other => ToolExecOutput {
                    ok: false,
                    summary: format!("'{other}' aracı köprüsü henüz yapılandırılmadı."),
                    raw_output: json!({ "status": "not_connected", "tool": other }).to_string(),
                    duration_ms: t0.elapsed().as_millis() as u64,
                    artifacts: vec![],
                },
            }
        })
    }
}

fn strip_html_tags(input: &str) -> String {
    let mut out = String::with_capacity(input.len());
    let mut in_tag = false;
    for ch in input.chars() {
        match ch {
            '<' => in_tag = true,
            '>' => {
                in_tag = false;
                out.push(' ');
            }
            _ if !in_tag => out.push(ch),
            _ => {}
        }
    }
    let decoded = out
        .replace("&amp;", "&")
        .replace("&quot;", "\"")
        .replace("&#x27;", "'")
        .replace("&#39;", "'")
        .replace("&lt;", "<")
        .replace("&gt;", ">")
        .replace("&nbsp;", " ");
    decoded.split_whitespace().collect::<Vec<_>>().join(" ")
}

fn percent_encode(s: &str) -> String {
    let mut out = String::with_capacity(s.len() * 2);
    for b in s.as_bytes() {
        match b {
            b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'-' | b'_' | b'.' | b'~' => {
                out.push(*b as char);
            }
            b' ' => out.push('+'),
            _ => out.push_str(&format!("%{b:02X}")),
        }
    }
    out
}

fn extract_xml_tag(block: &str, tag: &str) -> String {
    let open = format!("<{tag}>");
    let close = format!("</{tag}>");
    if let Some(s) = block.find(&open) {
        let rest = &block[s + open.len()..];
        if let Some(e) = rest.find(&close) {
            let inner = rest[..e].trim();
            let inner = inner
                .strip_prefix("<![CDATA[")
                .and_then(|x| x.strip_suffix("]]>"))
                .unwrap_or(inner);
            return strip_html_tags(inner);
        }
    }
    String::new()
}

async fn live_web_search(client: &reqwest::Client, query: &str) -> Vec<Value> {
    let mut items: Vec<Value> = Vec::new();
    let enc_q = percent_encode(query);

    // 1) Güncel genel web/haber sonuçları (Google News RSS — genel, sıfır ezber)
    let gnews_url = format!(
        "https://news.google.com/rss/search?q={enc_q}&hl=tr&gl=TR&ceid=TR:tr"
    );
    if let Ok(resp) = client
        .get(&gnews_url)
        .header(
            reqwest::header::USER_AGENT,
            "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0 Safari/537.36",
        )
        .timeout(std::time::Duration::from_secs(10))
        .send()
        .await
    {
        if resp.status().is_success() {
            if let Ok(xml) = resp.text().await {
                for chunk in xml.split("<item>").skip(1) {
                    let block = chunk.split("</item>").next().unwrap_or(chunk);
                    let title = extract_xml_tag(block, "title");
                    let pub_date = extract_xml_tag(block, "pubDate");
                    let desc = extract_xml_tag(block, "description");
                    if !title.is_empty() {
                        items.push(json!({
                            "baslik": title,
                            "tarih": pub_date,
                            "ozet": desc.chars().take(240).collect::<String>(),
                            "kaynak": "google-news"
                        }));
                    }
                    if items.len() >= 5 {
                        break;
                    }
                }
            }
        }
    }

    // 2) Ansiklopedik/genel bilgi tamamlayıcı: Türkçe Wikipedia
    if items.len() < 3 {
        let wiki_url = format!(
            "https://tr.wikipedia.org/w/api.php?action=query&list=search&srsearch={enc_q}&srlimit=3&format=json"
        );
        if let Ok(resp) = client
            .get(&wiki_url)
            .timeout(std::time::Duration::from_secs(10))
            .send()
            .await
        {
            if let Ok(j) = resp.json::<Value>().await {
                if let Some(arr) = j["query"]["search"].as_array() {
                    for r in arr {
                        let title = r["title"].as_str().unwrap_or("").trim();
                        let snip = strip_html_tags(r["snippet"].as_str().unwrap_or(""));
                        if !title.is_empty() {
                            items.push(json!({ "baslik": title, "ozet": snip, "kaynak": "tr.wikipedia.org" }));
                        }
                    }
                }
            }
        }
    }
    items
}

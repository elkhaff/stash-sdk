//! Client Rust untuk stash.cc.cd. Upload biasa; enkripsi client-side hanya
//! ada di SDK JavaScript.
//! Rust client for stash.cc.cd. Plain uploads; client-side encryption is
//! JavaScript-SDK only.

use serde_json::{json, Value};
use sha2::{Digest, Sha256};
use std::path::Path;

/// Alamat layanan / Service address.
pub const BASE_URL: &str = "https://stash.cc.cd";
const CHUNK: usize = 2 * 1024 * 1024;
const THRESHOLD: usize = 4 * 1024 * 1024;

pub type Result<T> = std::result::Result<T, Box<dyn std::error::Error>>;

fn sha256_hex(data: &[u8]) -> String {
    let mut h = Sha256::new();
    h.update(data);
    h.finalize().iter().map(|b| format!("{b:02x}")).collect()
}

fn agent() -> ureq::Agent {
    ureq::AgentBuilder::new().user_agent("stashcc-rust/1.0").build()
}


/// Kirim multipart/form-data manual (ureq 2 tidak punya modul multipart).
/// Send multipart/form-data manually (ureq 2 has no multipart module).
fn post_multipart(
    path: &str,
    fields: &[(&str, String)],
    file_field: &str,
    filename: &str,
    mime: &str,
    data: &[u8],
) -> Result<Value> {
    let boundary = format!("----stashcc{}", &sha256_hex(data)[..24]);
    let mut body: Vec<u8> = Vec::new();
    for (k, v) in fields {
        body.extend_from_slice(
            format!("--{boundary}\r\nContent-Disposition: form-data; name=\"{k}\"\r\n\r\n{v}\r\n").as_bytes(),
        );
    }
    let safe_name = filename.replace('"', "");
    body.extend_from_slice(
        format!(
            "--{boundary}\r\nContent-Disposition: form-data; name=\"{file_field}\"; filename=\"{safe_name}\"\r\nContent-Type: {mime}\r\n\r\n"
        )
        .as_bytes(),
    );
    body.extend_from_slice(data);
    body.extend_from_slice(format!("\r\n--{boundary}--\r\n").as_bytes());
    let res = agent()
        .post(&format!("{BASE_URL}{path}"))
        .set("Content-Type", &format!("multipart/form-data; boundary={boundary}"))
        .send_bytes(&body)?;
    Ok(res.into_json()?)
}

fn post_json(path: &str, payload: Value) -> Result<Value> {
    let res = agent().post(&format!("{BASE_URL}{path}")).send_json(payload)?;
    Ok(res.into_json()?)
}

/// Upload file (maks 50 MB). `expiry`: "5m"|"1h"|"1d"|"1mo"|"forever".
/// `max_downloads`: None atau Some(1|3|10). Hasil JSON berisi id, url, dl,
/// delete_token (simpan, cuma muncul sekali).
/// Upload a file (max 50 MB). JSON result has id, url, dl, delete_token
/// (keep it, shown only once).
pub fn upload(path: &Path, expiry: &str, max_downloads: Option<u32>) -> Result<Value> {
    let data = std::fs::read(path)?;
    let name = path
        .file_name()
        .map(|s| s.to_string_lossy().into_owned())
        .unwrap_or_else(|| "file".into());
    let mime = mime_guess(&name);
    let sha = sha256_hex(&data);

    if data.len() < THRESHOLD {
        let mut fields = vec![
            ("expiry", expiry.to_string()),
            ("sha", sha.clone()),
        ];
        if let Some(m) = max_downloads {
            fields.push(("maxDownloads", m.to_string()));
        }
        return post_multipart("/api/upload", &fields, "file", &name, mime, &data);
    }

    let upload_id: String = sha256_hex(&data)[..22].to_string();
    let total = (data.len() + CHUNK - 1) / CHUNK;
    for i in 0..total {
        let end = ((i + 1) * CHUNK).min(data.len());
        let mut fields = vec![
            ("uploadId", upload_id.clone()),
            ("index", i.to_string()),
            ("total", total.to_string()),
        ];
        if i == 0 {
            fields.push(("sha", sha.clone()));
            fields.push(("expiry", expiry.to_string()));
            if let Some(m) = max_downloads {
                fields.push(("maxDownloads", m.to_string()));
            }
        }
        let res: Value = post_multipart(
            "/api/upload/chunk",
            &fields,
            "chunk",
            &format!("part-{i}"),
            "application/octet-stream",
            &data[i * CHUNK..end],
        )?;
        if res.get("dedup").and_then(Value::as_bool) == Some(true) {
            return Ok(res);
        }
    }
    post_json(
        "/api/upload/finish",
        json!({
            "uploadId": upload_id, "total": total, "name": name, "mime": mime,
            "size": data.len(), "sha": sha, "expiry": expiry,
            "maxDownloads": max_downloads, "encrypted": false,
            "origMime": null, "origName": null
        }),
    )
}

fn mime_guess(name: &str) -> &'static str {
    match name.rsplit('.').next().unwrap_or("").to_ascii_lowercase().as_str() {
        "png" => "image/png",
        "jpg" | "jpeg" => "image/jpeg",
        "gif" => "image/gif",
        "webp" => "image/webp",
        "mp4" => "video/mp4",
        "mp3" => "audio/mpeg",
        "pdf" => "application/pdf",
        "txt" => "text/plain",
        "json" => "application/json",
        "zip" => "application/zip",
        _ => "application/octet-stream",
    }
}

/// Unduh file / Download a file.
pub fn download(id: &str) -> Result<Vec<u8>> {
    let res = agent().get(&format!("{BASE_URL}/f/{id}?raw=1")).call()?;
    let mut buf = Vec::new();
    use std::io::Read;
    res.into_reader().read_to_end(&mut buf)?;
    Ok(buf)
}

/// Hapus file pakai delete_token / Delete a file with its delete_token.
pub fn remove(id: &str, token: &str) -> Result<Value> {
    post_json("/api/delete", json!({ "id": id, "token": token }))
}

/// Perpanjang masa berlaku / Extend a file lifetime.
pub fn extend(id: &str, token: &str, expiry: &str) -> Result<Value> {
    post_json(
        "/api/extend",
        json!({ "id": id, "token": token, "expiry": expiry }),
    )
}

/// Gabungkan 2-20 file jadi album / Combine 2-20 files into an album.
pub fn album(ids: &[&str]) -> Result<Value> {
    post_json("/api/album", json!({ "ids": ids }))
}

/// Laporkan file / Report a file (spam|malware|illegal|privacy|other).
pub fn report(id: &str, reason: &str, note: &str) -> Result<Value> {
    post_json(
        "/api/report",
        json!({ "id": id, "reason": reason, "note": note }),
    )
}

/// Cek status layanan / Check service status.
pub fn health() -> Result<Value> {
    let res = agent().get(&format!("{BASE_URL}/api/health")).call()?;
    Ok(res.into_json()?)
}

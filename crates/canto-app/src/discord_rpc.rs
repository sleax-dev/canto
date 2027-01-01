use std::io::{Read, Write};
use std::sync::mpsc::{self, Sender};
use std::time::{SystemTime, UNIX_EPOCH};

use serde_json::json;

/// The Discord application presence is sent through; `name` below is what people see.
/// CANTO_DISCORD_CLIENT_ID replaces it, for example with an application registered as "Canto".
const DEFAULT_CLIENT_ID: &str = "773825528921849856";

#[derive(Debug, Clone)]
pub struct PresencePayload {
    pub title: String,
    pub artist: String,
    pub album: String,
    pub artwork_url: String,
    pub quality_badge: String,
    /// Catalog song id; empty for local files
    pub song_id: String,
    pub storefront: String,
    pub show_artist: bool,
    pub buttons: bool,
    pub position_ms: u64,
    pub duration_ms: u64,
    pub playing: bool,
}

enum RpcCmd {
    Update(PresencePayload),
    Clear,
    SetEnabled(bool),
}

/// Non-blocking cross-platform Discord IPC Rich Presence bridge (Linux Unix socket + Windows Named Pipe)
pub struct DiscordRpcBridge {
    tx: Sender<RpcCmd>,
}

impl DiscordRpcBridge {
    pub fn new(initial_enabled: bool) -> Self {
        let (tx, rx) = mpsc::channel::<RpcCmd>();
        std::thread::Builder::new()
            .name("canto-discord-rpc".into())
            .spawn(move || {
                let mut enabled = initial_enabled;
                let mut conn: Option<IpcConn> = None;
                let client_id =
                    std::env::var("CANTO_DISCORD_CLIENT_ID").unwrap_or_else(|_| DEFAULT_CLIENT_ID.to_string());

                while let Ok(cmd) = rx.recv() {
                    match cmd {
                        RpcCmd::SetEnabled(en) => {
                            enabled = en;
                            if !enabled {
                                if let Some(c) = conn.as_mut() {
                                    let _ = c.clear_activity();
                                }
                                conn = None;
                            }
                        }
                        RpcCmd::Clear => {
                            if let Some(c) = conn.as_mut() {
                                if c.clear_activity().is_err() {
                                    conn = None;
                                }
                            }
                        }
                        RpcCmd::Update(payload) => {
                            if !enabled {
                                continue;
                            }
                            if conn.is_none() {
                                conn = IpcConn::connect_and_handshake(&client_id);
                            }
                            if let Some(c) = conn.as_mut() {
                                let res = if payload.playing { c.set_activity(&payload) } else { c.clear_activity() };
                                if res.is_err() {
                                    conn = None;
                                }
                            }
                        }
                    }
                }
            })
            .ok();
        Self { tx }
    }

    pub fn set_enabled(&self, enabled: bool) {
        let _ = self.tx.send(RpcCmd::SetEnabled(enabled));
    }

    pub fn update(&self, payload: PresencePayload) {
        let _ = self.tx.send(RpcCmd::Update(payload));
    }

    pub fn clear(&self) {
        let _ = self.tx.send(RpcCmd::Clear);
    }
}

struct IpcConn {
    #[cfg(unix)]
    stream: std::os::unix::net::UnixStream,
    #[cfg(windows)]
    stream: std::fs::File,
}

impl IpcConn {
    fn connect_and_handshake(client_id: &str) -> Option<Self> {
        let mut conn = Self::connect_raw()?;
        let handshake = json!({
            "v": 1,
            "client_id": client_id,
        });
        conn.write_frame(0, &handshake.to_string()).ok()?;
        let _ = conn.read_frame();
        Some(conn)
    }

    #[cfg(unix)]
    fn connect_raw() -> Option<Self> {
        use std::os::unix::net::UnixStream;
        use std::time::Duration;

        let mut dirs = Vec::new();
        for env_key in ["XDG_RUNTIME_DIR", "TMPDIR", "TMP", "TEMP"] {
            if let Ok(v) = std::env::var(env_key) {
                if !v.is_empty() {
                    dirs.push(v);
                }
            }
        }
        dirs.push("/tmp".into());

        for dir in &dirs {
            for idx in 0..10 {
                for sub in ["", "/app/com.discordapp.Discord", "/snap.discord"] {
                    let path = format!("{dir}{sub}/discord-ipc-{idx}");
                    if let Ok(stream) = UnixStream::connect(&path) {
                        let _ = stream.set_read_timeout(Some(Duration::from_millis(800)));
                        let _ = stream.set_write_timeout(Some(Duration::from_millis(800)));
                        return Some(Self { stream });
                    }
                }
            }
        }
        None
    }

    #[cfg(windows)]
    fn connect_raw() -> Option<Self> {
        use std::fs::OpenOptions;
        for idx in 0..10 {
            let path = format!(r"\\.\pipe\discord-ipc-{idx}");
            if let Ok(stream) = OpenOptions::new().read(true).write(true).open(&path) {
                return Some(Self { stream });
            }
        }
        None
    }

    fn write_frame(&mut self, opcode: u32, payload: &str) -> std::io::Result<()> {
        let bytes = payload.as_bytes();
        let mut header = [0u8; 8];
        header[0..4].copy_from_slice(&opcode.to_le_bytes());
        header[4..8].copy_from_slice(&(bytes.len() as u32).to_le_bytes());
        self.stream.write_all(&header)?;
        self.stream.write_all(bytes)?;
        self.stream.flush()
    }

    fn read_frame(&mut self) -> std::io::Result<(u32, String)> {
        let mut header = [0u8; 8];
        self.stream.read_exact(&mut header)?;
        let opcode = u32::from_le_bytes([header[0], header[1], header[2], header[3]]);
        let len = u32::from_le_bytes([header[4], header[5], header[6], header[7]]) as usize;
        if len > 256 * 1024 {
            return Err(std::io::Error::new(std::io::ErrorKind::InvalidData, "oversized discord frame"));
        }
        let mut buf = vec![0u8; len];
        self.stream.read_exact(&mut buf)?;
        Ok((opcode, String::from_utf8_lossy(&buf).to_string()))
    }

    fn set_activity(&mut self, p: &PresencePayload) -> std::io::Result<()> {
        let now_s = SystemTime::now().duration_since(UNIX_EPOCH).map(|d| d.as_secs()).unwrap_or(0);
        let start_s = now_s.saturating_sub(p.position_ms / 1000);
        let end_s = if p.duration_ms > 0 { start_s + (p.duration_ms / 1000) } else { 0 };

        let mut assets = serde_json::Map::new();
        if p.artwork_url.starts_with("http://") || p.artwork_url.starts_with("https://") {
            assets.insert("large_image".into(), json!(p.artwork_url));
        }
        if !p.album.is_empty() {
            assets.insert("large_text".into(), json!(p.album));
        }
        if !p.quality_badge.is_empty() {
            assets.insert("small_text".into(), json!(format!("Canto · {}", p.quality_badge)));
        }

        let mut timestamps = serde_json::Map::new();
        timestamps.insert("start".into(), json!(start_s));
        if end_s > start_s {
            timestamps.insert("end".into(), json!(end_s));
        }

        let nonce = format!("canto-{now_s}");
        let state_text = if p.artist.trim().is_empty() { "Canto".to_string() } else { p.artist.clone() };
        let mut activity = json!({
            "name": "Canto",
            "type": 2, // "Listening to Canto"
            "status_display_type": if p.show_artist { 1 } else { 2 },
            "details": truncate_str(&p.title, 120),
            "state": truncate_str(&state_text, 120),
            "timestamps": timestamps,
            "assets": assets,
        });
        if p.buttons {
            activity["buttons"] = buttons(p, start_s);
        }
        if let Some(url) = song_url(p) {
            activity["details_url"] = json!(url);
        }
        let frame = json!({
            "cmd": "SET_ACTIVITY",
            "args": { "pid": std::process::id(), "activity": activity },
            "nonce": nonce,
        });
        self.write_frame(1, &frame.to_string())?;
        // Older Discord versions ignore the name and show the application's own
        if let Ok((_, answer)) = self.read_frame() {
            let answer: serde_json::Value = serde_json::from_str(&answer).unwrap_or_default();
            tracing::debug!("Discord shows: {}", answer["data"]["name"]);
        }
        Ok(())
    }

    fn clear_activity(&mut self) -> std::io::Result<()> {
        let nonce =
            format!("canto-clr-{}", SystemTime::now().duration_since(UNIX_EPOCH).map(|d| d.as_secs()).unwrap_or(0));
        let frame = json!({
            "cmd": "SET_ACTIVITY",
            "args": {
                "pid": std::process::id(),
                "activity": null
            },
            "nonce": nonce,
        });
        self.write_frame(1, &frame.to_string())?;
        let _ = self.read_frame();
        Ok(())
    }
}

fn song_url(p: &PresencePayload) -> Option<String> {
    let known = !p.song_id.is_empty() && p.song_id.bytes().all(|b| b.is_ascii_digit());
    let sf = if p.storefront.is_empty() { "tr" } else { &p.storefront };
    known.then(|| format!("https://music.apple.com/{sf}/song/{}", p.song_id))
}

/// Discord allows two, and shows them to everybody except the user. With the start time in the link
/// Canto joins at the same second; without Canto the song's page opens.
fn buttons(p: &PresencePayload, start_s: u64) -> serde_json::Value {
    let mut out = Vec::new();
    if let Some(url) = song_url(p) {
        out.push(json!({ "label": "Listen Along", "url": format!("{url}?canto={start_s}") }));
    }
    let words = truncate_str(&format!("{} {}", p.title, p.artist), 60);
    out.push(json!({
        "label": "Open in Spotify",
        "url": format!("https://open.spotify.com/search/{}", urlencoding::encode(words.trim_end_matches('…'))),
    }));
    json!(out)
}

fn truncate_str(s: &str, max_chars: usize) -> String {
    if s.chars().count() <= max_chars {
        s.to_string()
    } else {
        let mut out: String = s.chars().take(max_chars.saturating_sub(1)).collect();
        out.push('…');
        out
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn buttons_stay_within_discords_limits() {
        let mut p = PresencePayload {
            title: "Ş".repeat(300),
            artist: "İ & Ğ".into(),
            album: String::new(),
            artwork_url: String::new(),
            quality_badge: String::new(),
            song_id: "1440882165".into(),
            storefront: "tr".into(),
            show_artist: false,
            buttons: true,
            position_ms: 0,
            duration_ms: 0,
            playing: true,
        };
        let b = buttons(&p, 1767240000);
        assert_eq!(b[0]["url"], "https://music.apple.com/tr/song/1440882165?canto=1767240000");
        for x in b.as_array().unwrap() {
            assert!(x["label"].as_str().unwrap().chars().count() <= 32 && x["url"].as_str().unwrap().len() <= 512);
        }
        p.song_id = "i.local".into();
        assert_eq!(buttons(&p, 0).as_array().unwrap().len(), 1);
    }
}

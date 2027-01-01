use std::collections::BTreeMap;
use std::time::{SystemTime, UNIX_EPOCH};

use anyhow::Result;
use canto_core::{AppSettings, Track};
use reqwest::Client;
use serde_json::json;

/// Submit "Now Playing" to ListenBrainz and/or Last.fm if enabled in settings
pub async fn scrobble_now_playing(settings: &AppSettings, track: &Track) {
    let client = Client::new();
    if settings.listenbrainz_enabled && !settings.listenbrainz_token.trim().is_empty() {
        if let Err(e) = submit_listenbrainz(&client, &settings.listenbrainz_token, track, true).await {
            tracing::warn!("ListenBrainz playing_now failed: {e}");
        }
    }
    if settings.lastfm_enabled
        && !settings.lastfm_api_key.trim().is_empty()
        && !settings.lastfm_api_secret.trim().is_empty()
        && !settings.lastfm_session_key.trim().is_empty()
    {
        if let Err(e) = submit_lastfm(&client, settings, track, true).await {
            tracing::warn!("Last.fm updateNowPlaying failed: {e}");
        }
    }
}

/// Submit completed track scrobble to ListenBrainz and/or Last.fm
pub async fn scrobble_completed(settings: &AppSettings, track: &Track) {
    let client = Client::new();
    if settings.listenbrainz_enabled && !settings.listenbrainz_token.trim().is_empty() {
        if let Err(e) = submit_listenbrainz(&client, &settings.listenbrainz_token, track, false).await {
            tracing::warn!("ListenBrainz scrobble failed: {e}");
        }
    }
    if settings.lastfm_enabled
        && !settings.lastfm_api_key.trim().is_empty()
        && !settings.lastfm_api_secret.trim().is_empty()
        && !settings.lastfm_session_key.trim().is_empty()
    {
        if let Err(e) = submit_lastfm(&client, settings, track, false).await {
            tracing::warn!("Last.fm scrobble failed: {e}");
        }
    }
}

async fn submit_listenbrainz(client: &Client, token: &str, track: &Track, playing_now: bool) -> Result<()> {
    let now_s = SystemTime::now().duration_since(UNIX_EPOCH).map(|d| d.as_secs()).unwrap_or(0);

    let mut meta = serde_json::Map::new();
    meta.insert("artist_name".into(), json!(track.artist));
    meta.insert("track_name".into(), json!(track.title));
    if !track.album.is_empty() {
        meta.insert("release_name".into(), json!(track.album));
    }
    meta.insert(
        "additional_info".into(),
        json!({
            "media_player": "Canto",
            "submission_client": "Canto",
            "duration_ms": track.duration_ms,
        }),
    );

    let payload_entry = if playing_now {
        json!({ "track_metadata": meta })
    } else {
        json!({ "listened_at": now_s, "track_metadata": meta })
    };

    let body = json!({
        "listen_type": if playing_now { "playing_now" } else { "single" },
        "payload": [payload_entry],
    });

    client
        .post("https://api.listenbrainz.org/1/submit-listens")
        .header("Authorization", format!("Token {}", token.trim()))
        .json(&body)
        .send()
        .await?
        .error_for_status()?;
    Ok(())
}

async fn submit_lastfm(client: &Client, settings: &AppSettings, track: &Track, playing_now: bool) -> Result<()> {
    let now_s = SystemTime::now().duration_since(UNIX_EPOCH).map(|d| d.as_secs()).unwrap_or(0);

    let mut params: BTreeMap<String, String> = BTreeMap::new();
    params.insert("api_key".into(), settings.lastfm_api_key.trim().to_string());
    params.insert("artist".into(), track.artist.clone());
    params.insert("method".into(), if playing_now { "track.updateNowPlaying".into() } else { "track.scrobble".into() });
    params.insert("sk".into(), settings.lastfm_session_key.trim().to_string());
    params.insert("track".into(), track.title.clone());
    if !track.album.is_empty() {
        params.insert("album".into(), track.album.clone());
    }
    if !playing_now {
        params.insert("timestamp".into(), now_s.to_string());
    }

    let mut sig_input = String::new();
    for (k, v) in &params {
        sig_input.push_str(k);
        sig_input.push_str(v);
    }
    sig_input.push_str(settings.lastfm_api_secret.trim());
    let api_sig = md5_hex(sig_input.as_bytes());
    params.insert("api_sig".into(), api_sig);
    params.insert("format".into(), "json".into());

    client.post("https://ws.audioscrobbler.com/2.0/").form(&params).send().await?.error_for_status()?;
    Ok(())
}

/// Last.fm signs requests with MD5
fn md5_hex(input: &[u8]) -> String {
    use md5::{Digest, Md5};
    Md5::digest(input).iter().map(|b| format!("{b:02x}")).collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn signature_digest() {
        assert_eq!(md5_hex(b""), "d41d8cd98f00b204e9800998ecf8427e");
        assert_eq!(md5_hex(b"abc"), "900150983cd24fb0d6963f7d28e17f72");
        assert_eq!(md5_hex(b"message digest"), "f96b697d7cb7938d525a2f31aaf161d0");
    }
}

//! Pages that come from Apple: albums, artists, playlists, search, New, Radio and links.

use super::*;

impl qobject::CantoBackend {
    pub fn open_album_detail(mut self: Pin<&mut Self>, album_json: &QString) {
        let raw = album_json.to_string();
        let Ok(album) = serde_json::from_str::<Album>(&raw) else {
            return;
        };
        let local_tracks: Vec<Track> = self.rust().tracks.iter().filter(|t| t.album_id == album.id).cloned().collect();

        self.as_mut().rust_mut().detail_request = album.catalog_id.clone().unwrap_or_default();
        if !local_tracks.is_empty() && album.catalog_id.is_none() {
            let s = serde_json::to_string(&serde_json::json!({
                "loading": false,
                "album": album,
                "tracks": local_tracks
            }))
            .unwrap_or_else(|_| "{}".into());
            self.set_active_album_detail_json(QString::from(&s));
            return;
        }

        let id = album.catalog_id.clone().unwrap_or_else(|| album.id.clone());
        let json = self.cached_page(&format!("album:{id}"));
        self.as_mut().rust_mut().detail_from_cache = json.is_some();
        // The header is known already; the songs follow
        let json = json.unwrap_or_else(|| {
            serde_json::json!({ "loading": true, "album": album, "tracks": local_tracks }).to_string()
        });
        self.as_mut().set_active_album_detail_json(QString::from(&json));
        self.as_mut().show_cached_shelves(&id);
        self.fetch_detail(DetailKind::Album, &id);
    }

    pub fn open_playlist_detail(mut self: Pin<&mut Self>, playlist_json: &QString) {
        let raw = playlist_json.to_string();
        let Ok(playlist) = serde_json::from_str::<Playlist>(&raw) else {
            return;
        };

        if playlist.source == TrackSource::Local {
            let local_tracks: Vec<Track> = {
                let rust = self.rust();
                playlist.track_ids.iter().filter_map(|id| rust.tracks.iter().find(|t| &t.id == id).cloned()).collect()
            };
            let s = serde_json::to_string(&serde_json::json!({
                "loading": false,
                "playlist": playlist,
                "tracks": local_tracks
            }))
            .unwrap_or_else(|_| "{}".into());
            self.set_active_playlist_detail_json(QString::from(&s));
            return;
        }

        let id = playlist.id.clone();
        self.as_mut().rust_mut().detail_request = id.clone();
        let json = self.cached_page(&format!("playlist:{id}"));
        self.as_mut().rust_mut().detail_from_cache = json.is_some();
        let json = json
            .unwrap_or_else(|| serde_json::json!({ "loading": true, "playlist": playlist, "tracks": [] }).to_string());
        self.as_mut().set_active_playlist_detail_json(QString::from(&json));
        self.fetch_detail(DetailKind::Playlist, &id);
    }

    pub fn open_artist_detail(mut self: Pin<&mut Self>, artist_id: &QString) {
        let aid = artist_id.to_string();
        if aid.trim().is_empty() {
            return;
        }
        self.as_mut().rust_mut().detail_request = aid.clone();
        let json = self.cached_page(&format!("artist:{aid}"));
        self.as_mut().rust_mut().detail_from_cache = json.is_some();
        let json = json.unwrap_or_else(|| "{\"loading\":true,\"artist\":{}}".into());
        self.as_mut().set_active_artist_detail_json(QString::from(&json));
        self.as_mut().show_cached_shelves(&aid);
        self.fetch_detail(DetailKind::Artist, &aid);
    }

    pub(super) fn cached_page(&self, key: &str) -> Option<String> {
        self.rust().db.as_ref().and_then(|d| d.cached_page(key))
    }

    pub(super) fn cache_page(&self, key: &str, json: &str) {
        if let Some(db) = self.rust().db.as_ref() {
            if let Err(e) = db.cache_page(key, json) {
                tracing::warn!("caching {key}: {e}");
            }
        }
    }

    pub(super) fn show_cached_shelves(self: Pin<&mut Self>, id: &str) {
        if let Some(json) = self.cached_page(&format!("shelves:{id}")) {
            self.set_detail_shelves_json(QString::from(&json));
        }
    }

    /// Fetch in the background; the result is stored, and shown if its page is open.
    /// Asking again within a minute does nothing.
    pub(super) fn fetch_detail(mut self: Pin<&mut Self>, kind: DetailKind, id: &str) {
        let Some((dt, ut, sf)) = self.catalog_access() else { return };
        let (now, key) = (unix_ms(), format!("{kind:?}:{id}"));
        {
            let mut rust = self.as_mut().rust_mut();
            rust.fetched_at.retain(|_, at| now < *at + 60_000);
            if rust.fetched_at.insert(key, now).is_some() {
                return;
            }
        }
        let (id, tx) = (id.to_string(), self.rust().bg_tx.clone());
        runtime().spawn(async move { load_detail(kind, &id, &dt, &ut, &sf, &tx).await });
    }

    pub fn prefetch(self: Pin<&mut Self>, kind: &QString, id: &QString) {
        let kind = match kind.to_string().as_str() {
            "album" => DetailKind::Album,
            "playlist" => DetailKind::Playlist,
            "artist" => DetailKind::Artist,
            _ => return,
        };
        let id = id.to_string();
        if !id.is_empty() && id.chars().all(|c| c.is_ascii_alphanumeric() || "._-".contains(c)) {
            self.fetch_detail(kind, &id);
        }
    }

    pub fn search(mut self: Pin<&mut Self>, query: &QString) {
        let q = query.to_string().trim().to_string();
        self.as_mut().rust_mut().search_query = q.clone();
        if q.is_empty() {
            self.set_search_results_json(QString::from(
                "{\"query\":\"\",\"tracks\":[],\"albums\":[],\"playlists\":[]}",
            ));
            return;
        }
        let q_low = q.to_lowercase();
        let (local_tracks, local_albums, dev_tok, user_tok, sf, tx) = {
            let rust = self.rust();
            let lt: Vec<Track> = rust
                .tracks
                .iter()
                .filter(|t| {
                    t.title.to_lowercase().contains(&q_low)
                        || t.artist.to_lowercase().contains(&q_low)
                        || t.album.to_lowercase().contains(&q_low)
                })
                .cloned()
                .collect();
            let la = LibraryDb::build_albums(&lt);
            (
                lt,
                la,
                rust.apple_session.developer_token.clone(),
                rust.apple_session.music_user_token.clone(),
                rust.apple_session.storefront.clone(),
                rust.bg_tx.clone(),
            )
        };

        let instant = serde_json::to_string(&serde_json::json!({
            "query": q,
            "tracks": local_tracks,
            "albums": local_albums,
            "playlists": [],
            "searching": !dev_tok.is_empty(),
        }))
        .unwrap_or_else(|_| "{}".into());
        self.set_search_results_json(QString::from(&instant));

        // Full Apple Music catalog search works immediately with dev_tok (even before signing in!)
        if !dev_tok.is_empty() {
            runtime().spawn(async move {
                let client = AppleMusicClient::new();
                match client.search_catalog(&dev_tok, &user_tok, &sf, &q).await {
                    Ok(found) => {
                        let _ = tx.send(BgEvent::AppleSearchReady(q, found));
                    }
                    Err(e) => {
                        tracing::warn!("catalog search: {e}");
                        let _ = tx.send(BgEvent::SearchFailed(q));
                    }
                }
            });
        }
    }

    pub fn load_credits(mut self: Pin<&mut Self>, song_id: &QString) {
        let id = song_id.to_string();
        let Some((dt, _, sf)) = self.catalog_access() else { return };
        if !plain_id(&id) {
            return;
        }
        let waiting = serde_json::json!({ "id": id, "loading": true }).to_string();
        self.as_mut().set_credits_json(QString::from(&waiting));
        let tx = self.rust().bg_tx.clone();
        runtime().spawn(async move {
            let credits = AppleMusicClient::new().fetch_credits(&dt, &sf, &id).await.unwrap_or_else(|e| {
                tracing::warn!("credits of {id}: {e}");
                Vec::new()
            });
            let _ = tx.send(BgEvent::Credits(id, credits));
        });
    }

    /// The cover in the best size Apple has, written to the file the user chose
    pub fn save_cover(self: Pin<&mut Self>, url: &QString, file: &QString) {
        let (url, file) = (url.to_string(), file.to_string());
        let file = file.strip_prefix("file://").unwrap_or(&file);
        let Ok(file) = urlencoding::decode(file).map(|f| PathBuf::from(f.into_owned())) else { return };
        let tx = self.rust().bg_tx.clone();
        runtime().spawn(async move {
            let picture = match url.strip_prefix("file://") {
                Some(path) => std::fs::read(path).map_err(anyhow::Error::from),
                None => AppleMusicClient::new().download_preview_bytes(&url).await,
            };
            let saved = picture.and_then(|bytes| Ok(std::fs::write(&file, bytes)?));
            let _ = tx.send(BgEvent::Status(match saved {
                Ok(()) => "Cover saved".into(),
                Err(e) => {
                    tracing::warn!("saving a cover: {e}");
                    "The cover could not be saved".into()
                }
            }));
        });
    }

    pub fn load_listening(mut self: Pin<&mut Self>, period: &QString) {
        let found = self.rust().db.as_ref().map(|d| d.listening(&period.to_string()));
        match found {
            Some(Ok(v)) => self.as_mut().set_listening_json(QString::from(&v.to_string())),
            Some(Err(e)) => tracing::warn!("listening summary: {e}"),
            None => {}
        }
    }

    pub fn forget_listening(mut self: Pin<&mut Self>) {
        if let Some(db) = self.rust().db.as_ref() {
            let _ = db.forget_plays();
        }
        self.as_mut().rust_mut().current_play = None;
        self.as_mut().load_listening(&QString::from(""));
        self.set_status_message(QString::from("Listening history deleted"));
    }

    /// The whole list behind a row; `key` as in `AppleMusicClient::fetch_all`
    pub fn load_all(mut self: Pin<&mut Self>, key: &QString) {
        let key = key.to_string();
        let Some((dt, _, sf)) = self.catalog_access() else { return };
        let shown = self.cached_page(&format!("all:{key}"));
        let shown = shown.unwrap_or_else(|| serde_json::json!({ "key": key, "loading": true }).to_string());
        self.as_mut().set_see_all_json(QString::from(&shown));
        let tx = self.rust().bg_tx.clone();
        runtime().spawn(async move {
            let found = AppleMusicClient::new().fetch_all(&dt, &sf, &key).await;
            let found = found.inspect_err(|e| tracing::warn!("list {key}: {e}")).ok();
            let _ = tx.send(BgEvent::SeeAll { key, found });
        });
    }

    pub(super) fn store_web_page(mut self: Pin<&mut Self>, path: String, value: serde_json::Value) {
        let json = {
            let mut rust = self.as_mut().rust_mut();
            // Keep the three main pages and the one opened last
            rust.web_pages.retain(|k, _| matches!(k.as_str(), "new" | "radio" | "search") || *k == path);
            rust.web_pages.insert(path, value);
            serde_json::to_string(&rust.web_pages).unwrap_or_else(|_| "{}".into())
        };
        self.as_mut().set_web_pages_json(QString::from(&json));
    }

    pub fn load_web_page(mut self: Pin<&mut Self>, path: &QString) {
        let path = path.to_string();
        // Only paths the link parser accepts, so nothing else ends up in the request URL
        let known = matches!(path.as_str(), "new" | "radio" | "search")
            || parse_apple_link(&format!("https://music.apple.com/{path}"))
                .is_some_and(|l| l.kind == "page" && l.id == path);
        let (dt, ut, sf, tx) = {
            let rust = self.rust();
            if !known || rust.fresh_pages.contains(&path) {
                return;
            }
            (
                rust.apple_session.developer_token.clone(),
                rust.apple_session.music_user_token.clone(),
                rust.apple_session.storefront.clone(),
                rust.bg_tx.clone(),
            )
        };
        let older = self.cached_page(&format!("web:{path}")).and_then(|s| serde_json::from_str(&s).ok());
        let shown = older.unwrap_or_else(|| serde_json::json!({ "loading": true, "sections": [] }));
        self.as_mut().store_web_page(path.clone(), shown);
        runtime().spawn(async move {
            let client = AppleMusicClient::new();
            let page = match client.fetch_web_page(&dt, &ut, &sf, &path).await {
                Ok(p) => Some(p),
                Err(e) => {
                    tracing::warn!("Apple page {path} failed: {e}");
                    None
                }
            };
            let _ = tx.send(BgEvent::WebPageReady { path, page });
        });
    }

    pub fn open_apple_link(self: Pin<&mut Self>, url: &QString) {
        let raw = url.to_string();
        if let (Some(start), Some(link)) = (listen_start(&raw), parse_apple_link(&raw).filter(|l| l.kind == "song")) {
            let a = &self.rust().apple_session;
            let (dt, ut, sf) = (a.developer_token.clone(), a.music_user_token.clone(), a.storefront.clone());
            let tx = self.rust().bg_tx.clone();
            runtime().spawn(async move {
                let sf = if sf.is_empty() { "tr".to_string() } else { sf };
                let found = AppleMusicClient::new().fetch_songs(&dt, &ut, &sf, &[link.id]).await;
                let _ = tx.send(BgEvent::ListenAlong(found.ok().and_then(|mut t| t.pop()), start));
            });
            return;
        }
        match parse_apple_link(&url.to_string()) {
            Some(link) => self.open_link_target(link),
            None => self.set_status_message(QString::from("This Apple Music link is not supported")),
        }
    }

    pub fn open_artist_of(self: Pin<&mut Self>, kind: &QString, id: &QString) {
        let kind = if kind.to_string() == "album" { "albums" } else { "songs" };
        let id = id.to_string();
        if id.is_empty() || !id.chars().all(|c| c.is_ascii_digit()) {
            self.set_status_message(QString::from("Artist page not found"));
            return;
        }
        let Access { dt, sf, tx, .. } = self.access();
        runtime().spawn(async move {
            let sf = if sf.is_empty() { "tr".to_string() } else { sf };
            let found = AppleMusicClient::new().fetch_artist_id_of(&dt, &sf, kind, &id).await.ok();
            let _ = tx.send(BgEvent::LinkArtist(found));
        });
    }

    pub(super) fn open_link_target(mut self: Pin<&mut Self>, link: AppleLink) {
        match link.kind.as_str() {
            "song" => {
                let Access { dt, sf, tx, .. } = self.access();
                runtime().spawn(async move {
                    let sf = if sf.is_empty() { "tr".to_string() } else { sf };
                    let album_id = AppleMusicClient::new().fetch_song_album_id(&dt, &sf, &link.id).await.ok();
                    let _ = tx.send(BgEvent::LinkSongAlbum { song_id: link.id, album_id });
                });
                return;
            }
            "album" => {
                let s = serde_json::to_string(&album_stub(&link.id, "", "")).unwrap_or_default();
                self.as_mut().open_album_detail(&QString::from(&s));
            }
            "playlist" => {
                let s = serde_json::to_string(&playlist_stub(&link.id, "", "")).unwrap_or_default();
                self.as_mut().open_playlist_detail(&QString::from(&s));
            }
            "artist" => self.as_mut().open_artist_detail(&QString::from(&link.id)),
            "station" => self.as_mut().play_radio_station(&QString::from(&link.id)),
            "page" => self.as_mut().load_web_page(&QString::from(&link.id)),
            _ => {}
        }
        let seq = {
            let mut rust = self.as_mut().rust_mut();
            rust.cmd_seq += 1;
            rust.cmd_seq
        };
        let target = serde_json::json!({
            "seq": seq, "kind": link.kind, "id": link.id, "songId": link.song_id
        });
        self.as_mut().set_link_target_json(QString::from(&target.to_string()));
    }
}

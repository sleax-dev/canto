//! The tick that runs on the interface thread, and what it does with finished background work.

use super::*;

impl qobject::CantoBackend {
    pub fn poll_tick(mut self: Pin<&mut Self>) {
        self.as_mut().keep_position();
        if !self.rust().checked_leftovers {
            self.as_mut().rust_mut().checked_leftovers = true;
            if self.rust().apple_session.music_user_token.is_empty() {
                self.clear_apple_library();
                self.as_mut().forget_apple_playback();
            }
        }
        // Half a minute after the start, then once a day
        let (now, rust) = (unix_ms(), self.rust());
        let due = if rust.update_checked == 0 { rust.started + 30_000 } else { rust.update_checked + 86_400_000 };
        if rust.settings.auto_update && now > due {
            self.as_mut().check_for_update(false);
        }
        // Media keys and the desktop's own player controls
        let mut media_actions = Vec::new();
        while let Ok(act) = self.rust().media_rx.try_recv() {
            media_actions.push(act);
        }
        for act in media_actions {
            match act {
                OsMediaAction::Toggle => self.as_mut().toggle_play_pause(),
                OsMediaAction::Play => {
                    if !*self.as_ref().is_playing() {
                        self.as_mut().toggle_play_pause();
                    }
                }
                OsMediaAction::Pause | OsMediaAction::Stop => {
                    if *self.as_ref().is_playing() {
                        self.as_mut().toggle_play_pause();
                    }
                }
                OsMediaAction::Next => self.as_mut().next_track(),
                OsMediaAction::Previous => self.as_mut().previous_track(),
                OsMediaAction::Volume(level) => self.as_mut().set_volume_level(level),
            }
        }

        if self.rust().volume_changed.is_some_and(|t| t.elapsed().as_millis() > 400) {
            self.as_mut().rust_mut().volume_changed = None;
            self.as_mut().save_prefs();
        }

        // Links need the developer token, which is fetched at startup
        if !self.rust().apple_session.developer_token.is_empty() {
            let links = PENDING_LINKS.lock().map(|mut q| std::mem::take(&mut *q)).unwrap_or_default();
            if let Some(url) = links.last() {
                self.as_mut().open_apple_link(&QString::from(url));
            }
        }

        while let Ok(event) = self.rust().bg_rx.try_recv() {
            self.as_mut().handle(event);
        }

        // Progress of the local player; Apple's reports itself
        let is_local = self.as_ref().playback_engine().to_string() == "local";
        if is_local {
            let (pos, dur, playing, finished) = {
                let a = &self.rust().audio;
                (a.position_ms() as i64, a.duration_ms() as i64, a.is_playing(), a.take_track_finished())
            };
            if self.rust().audio.take_error() {
                self.as_mut().set_is_playing(false);
                self.as_mut().rust_mut().restored_not_started = true;
                self.as_mut().set_status_message(QString::from("The audio file could not be played"));
            }
            self.as_mut().set_audible(playing && pos > 0);
            if playing {
                self.as_mut().set_position_ms(pos);
                if dur > 0 {
                    self.as_mut().set_duration_ms(dur);
                }
                self.as_mut().maybe_trigger_scrobble(pos, dur);
            }
            if finished {
                self.as_mut().handle_track_finished();
            }
        }
    }

    /// Results of background work, on the interface thread
    pub(super) fn handle(mut self: Pin<&mut Self>, event: BgEvent) {
        // Read for an account that has signed out since
        let personal = matches!(
            event,
            BgEvent::Profile(..)
                | BgEvent::RecommendationsReady(_)
                | BgEvent::RecentPlayedReady(_)
                | BgEvent::AppleSynced { .. }
                | BgEvent::PlaylistCreated(_)
        );
        if personal && !*self.as_ref().apple_signed_in() {
            return;
        }
        match event {
            BgEvent::ScannedLocal(found, msg) => {
                {
                    let mut rust = self.as_mut().rust_mut();
                    if let Some(db) = rust.db.as_mut() {
                        let _ = db.upsert_tracks(&found);
                        if let Ok(all) = db.list_tracks() {
                            rust.tracks = all;
                        }
                    } else {
                        rust.tracks = found;
                    }
                }
                self.as_mut().refresh_library_props();
                self.as_mut().set_status_message(QString::from(&msg));
            }
            BgEvent::LyricsReady { track_id, lyrics } => {
                let s = serde_json::to_string(&lyrics).unwrap_or_else(|_| "{}".into());
                if self.rust().lyrics_track_id == track_id {
                    self.as_mut().set_lyrics_json(QString::from(&s));
                }
                if !lyrics.lines.is_empty() {
                    let mut rust = self.as_mut().rust_mut();
                    rust.lyrics_ready.retain(|(id, _)| *id != track_id);
                    rust.lyrics_ready.push_back((track_id, s));
                    if rust.lyrics_ready.len() > 30 {
                        rust.lyrics_ready.pop_front();
                    }
                }
            }
            BgEvent::DetailFailed(id, msg) => {
                // A page shown from the cache stays; only an empty one turns into an error
                if self.rust().detail_request != id || self.rust().detail_from_cache {
                    return;
                }
                self.as_mut()
                    .set_active_album_detail_json(QString::from("{\"loading\":false,\"album\":{},\"tracks\":[]}"));
                self.as_mut().set_active_playlist_detail_json(QString::from(
                    "{\"loading\":false,\"playlist\":{},\"tracks\":[]}",
                ));
                self.as_mut().set_active_artist_detail_json(QString::from("{\"loading\":false,\"artist\":{}}"));
                self.as_mut().set_status_message(QString::from(&msg));
            }
            BgEvent::SearchFailed(query) => {
                if self.rust().search_query == query {
                    let mut v: serde_json::Value =
                        serde_json::from_str(&self.search_results_json().to_string()).unwrap_or_default();
                    v["searching"] = false.into();
                    self.as_mut().set_search_results_json(QString::from(&v.to_string()));
                    self.as_mut().set_status_message(QString::from("Apple Music search is not reachable"));
                }
            }
            BgEvent::AppleAuthUrlReady { dev_token, authorize_url } => {
                self.as_mut().rust_mut().apple_session.developer_token = dev_token.clone();
                self.as_mut().set_apple_dev_token(QString::from(&dev_token));
                self.as_mut().set_apple_authorize_url(QString::from(&authorize_url));
            }
            BgEvent::Profile(name, art) => {
                self.as_mut().rust_mut().apple_profile = (name, art);
                self.as_mut().refresh_profile();
            }
            BgEvent::LinkArtist(found) => match found {
                Some(id) => {
                    self.as_mut().open_link_target(AppleLink { kind: "artist".into(), id, song_id: String::new() })
                }
                None => self.as_mut().set_status_message(QString::from("Artist page not found")),
            },
            BgEvent::RadioTrack(track) => {
                let same = self.rust().current_track.as_ref().is_some_and(|t| t.apple_id == track.apple_id);
                if self.rust().radio_active && same {
                    self.as_mut().show_radio_track(track);
                }
            }
            BgEvent::PreviewUnavailable(track_id) => {
                if self.rust().current_track.as_ref().is_some_and(|t| t.id == track_id) {
                    self.as_mut().set_is_playing(false);
                    self.as_mut().set_status_message(QString::from("Apple is not playing this song right now"));
                }
            }
            BgEvent::WebPageReady { path, page } => {
                let value = match page {
                    Some(p) => {
                        for s in &p.sections {
                            self.as_mut().cache_catalog_tracks(&s.tracks);
                        }
                        serde_json::to_value(&p).unwrap_or_default()
                    }
                    None => serde_json::json!({ "failed": true, "sections": [] }),
                };
                let failed = value["failed"] == serde_json::json!(true);
                if failed
                    && self.rust().web_pages.contains_key(&path)
                    && self.rust().web_pages[&path]["loading"] != serde_json::json!(true)
                {
                    return; // the older version is better than an error
                }
                if !failed {
                    self.cache_page(&format!("web:{path}"), &value.to_string());
                    self.as_mut().rust_mut().fresh_pages.insert(path.clone());
                }
                self.as_mut().store_web_page(path, value);
            }
            BgEvent::LinkSongAlbum { song_id, album_id } => match album_id {
                Some(aid) => self.as_mut().open_link_target(AppleLink { kind: "album".into(), id: aid, song_id }),
                None => self.as_mut().set_status_message(QString::from("The song in this link could not be opened")),
            },
            BgEvent::ChartsReady(charts) => {
                self.as_mut().cache_catalog_tracks(&charts.top_songs);
                let s = serde_json::to_string(&charts).unwrap_or_else(|_| "{}".into());
                self.cache_page("charts", &s);
                self.as_mut().set_charts_json(QString::from(&s));
            }
            BgEvent::RecommendationsReady(shelves) => {
                let s = serde_json::to_string(&shelves).unwrap_or_else(|_| "[]".into());
                self.cache_page("home", &s);
                self.as_mut().set_recommendations_json(QString::from(&s));
            }
            BgEvent::RecentPlayedReady(tracks) => {
                self.as_mut().cache_catalog_tracks(&tracks);
                let s = serde_json::to_string(&tracks).unwrap_or_else(|_| "[]".into());
                self.as_mut().set_recent_played_json(QString::from(&s));
                let first_seed = tracks.first().cloned();
                let (seed_hist, need_track_seed) = {
                    let mut rust = self.as_mut().rust_mut();
                    let h = if rust.history.is_empty() {
                        rust.history = tracks;
                        true
                    } else {
                        false
                    };
                    let need_t = rust.current_track.is_none() && first_seed.is_some();
                    if need_t {
                        rust.current_track = first_seed.clone();
                        rust.restored_not_started = true;
                    }
                    (h, need_t)
                };
                if need_track_seed {
                    if let Some(t) = first_seed {
                        let tj = serde_json::to_string(&t).unwrap_or_else(|_| "{}".into());
                        self.as_mut().set_current_track_json(QString::from(&tj));
                        self.as_mut().set_duration_ms(t.duration_ms as i64);
                        self.as_mut().set_playback_engine(QString::from("apple"));
                    }
                }
                if seed_hist {
                    self.as_mut().refresh_queue_props();
                }
            }
            BgEvent::AutoplayTracksReady { seed_id, tracks, play_immediately } => {
                self.as_mut().cache_catalog_tracks(&tracks);
                let next_to_play = {
                    let mut rust = self.as_mut().rust_mut();
                    if rust.autoplay_in_flight_seed == seed_id {
                        rust.autoplay_in_flight_seed.clear();
                    }
                    let mut added = 0usize;
                    let start_idx = rust.queue.len();
                    for t in tracks {
                        let already_in_q = rust.queue.iter().any(|e| e.id == t.id);
                        let already_cur = rust.current_track.as_ref().map(|c| c.id == t.id).unwrap_or(false);
                        let already_hist = rust.history.iter().take(15).any(|h| h.id == t.id);
                        if !already_in_q && !already_cur && !already_hist {
                            rust.queue.push(Track { queued: "auto".into(), ..t });
                            added += 1;
                        }
                    }
                    if play_immediately && added > 0 && start_idx < rust.queue.len() {
                        rust.queue_index = start_idx;
                        Some(rust.queue[start_idx].clone())
                    } else {
                        None
                    }
                };
                self.as_mut().refresh_queue_props();
                if let Some(t) = next_to_play {
                    self.as_mut().start_playing_track(t);
                }
            }
            BgEvent::CatalogPlayReady { mut tracks, shuffle, from } => {
                if !tracks.is_empty() {
                    self.as_mut().name_queue(&tracks);
                    if !from.is_empty() {
                        self.as_mut().set_queue_title(QString::from(&from));
                    }
                    self.as_mut().cache_catalog_tracks(&tracks);
                    if shuffle {
                        simple_shuffle(&mut tracks);
                        self.as_mut().set_shuffle_enabled(true);
                    }
                    let first = tracks[0].clone();
                    {
                        let mut rust = self.as_mut().rust_mut();
                        rust.queue = tracks;
                        rust.queue_index = 0;
                    }
                    self.as_mut().start_playing_track(first);
                }
            }
            BgEvent::AlbumDetailReady { album, tracks } => {
                self.as_mut().cache_catalog_tracks(&tracks);
                let id = album.catalog_id.clone().unwrap_or_default();
                let json = serde_json::json!({ "loading": false, "album": album, "tracks": tracks }).to_string();
                self.cache_page(&format!("album:{id}"), &json);
                if self.rust().detail_request == id {
                    self.as_mut().set_active_album_detail_json(QString::from(&json));
                }
            }
            BgEvent::PlaylistDetailReady { playlist, tracks } => {
                self.as_mut().cache_catalog_tracks(&tracks);
                let id = playlist.id.clone();
                let json = serde_json::json!({ "loading": false, "playlist": playlist, "tracks": tracks }).to_string();
                self.cache_page(&format!("playlist:{id}"), &json);
                if self.rust().detail_request == id {
                    self.as_mut().set_active_playlist_detail_json(QString::from(&json));
                }
            }
            BgEvent::ArtistDetailReady(artist) => {
                self.as_mut().cache_catalog_tracks(&artist.top_songs);
                let id = artist.id.clone();
                let json = serde_json::json!({ "loading": false, "artist": artist }).to_string();
                self.cache_page(&format!("artist:{id}"), &json);
                if self.rust().detail_request == id {
                    self.as_mut().set_active_artist_detail_json(QString::from(&json));
                }
            }
            BgEvent::PreviewBytesReady { track_id, bytes } => {
                let is_same = self.rust().current_track.as_ref().map(|t| t.id == track_id).unwrap_or(false);
                if is_same {
                    self.rust().audio.play_bytes(bytes, "m4a".into());
                    self.as_mut().rust_mut().media_bridge.update_playback(true);
                    self.as_mut().set_is_playing(true);
                }
            }
            BgEvent::Library { account, quiet, tracks, playlists, favorites } => {
                if account != self.rust().apple_session.music_user_token {
                    return;
                }
                let count = tracks.as_ref().map_or(0, Vec::len) + favorites.as_ref().map_or(0, Vec::len);
                let complete = tracks.is_some() && playlists.is_some() && favorites.is_some();
                {
                    let mut guard = self.as_mut().rust_mut();
                    let rust = &mut *guard;
                    if let Some(db) = rust.db.as_mut() {
                        let stored = db
                            .sync_apple_library(tracks.as_deref(), favorites.as_deref())
                            .and_then(|_| playlists.map_or(Ok(()), |p| db.replace_apple_playlists(&p)));
                        if let Err(e) = stored {
                            tracing::warn!("storing the Apple library: {e}");
                        }
                        if let Ok(all) = db.list_tracks() {
                            rust.tracks = all;
                        }
                        if let Ok(all) = db.list_playlists() {
                            rust.playlists = all;
                        }
                    }
                }
                self.as_mut().refresh_library_props();
                let lists: Vec<String> = self.rust().playlists.iter().take(30).map(|p| p.id.clone()).collect();
                for id in lists.iter().filter(|id| id.starts_with("am_pl_")) {
                    if self.cached_page(&format!("playlist:{id}")).is_none() {
                        self.as_mut().fetch_detail(DetailKind::Playlist, id);
                    }
                }
                if !quiet {
                    self.as_mut().set_status_message(QString::from(&if complete {
                        say("Apple Music library synced (%1 songs)", &[&count.to_string()])
                    } else {
                        "Your library could not be read completely. Try again in a moment".to_string()
                    }));
                }
            }
            BgEvent::FavoriteRejected { track_id, on } => {
                self.as_mut().apply_favorite(&track_id, on);
                self.as_mut()
                    .set_status_message(QString::from("Apple Music did not save the favorite, so it was undone"));
            }
            BgEvent::ListenAlong(Some(track), start) => {
                let list = serde_json::to_string(&[&track]).unwrap_or_default();
                self.as_mut().play_track_list_json(&QString::from(&list), 0, false);
                self.as_mut().rust_mut().join_start = Some(start);
                self.as_mut().set_status_message(QString::from(&say("Listening along: %1", &[&track.title])));
            }
            BgEvent::ListenAlong(None, _) => {
                self.as_mut().set_status_message(QString::from("The song could not be opened"));
            }
            BgEvent::PlaylistCreated(pl) => {
                let name = pl.name.clone();
                self.as_mut().store_playlist(pl);
                self.as_mut().set_status_message(QString::from(&say("“%1” created in Apple Music", &[&name])));
            }
            BgEvent::DetailShelves(id, shelves) => {
                let json = serde_json::json!({ "id": id, "shelves": shelves }).to_string();
                self.cache_page(&format!("shelves:{id}"), &json);
                if self.rust().detail_request == id {
                    self.as_mut().set_detail_shelves_json(QString::from(&json));
                }
            }
            BgEvent::UpdateFound(found, by_hand) => {
                let auto = self.rust().settings.auto_update;
                let install = found.as_ref().is_some_and(|u| u.can_install) && auto && !by_hand;
                let status = if found.is_some() { "available" } else { "current" };
                self.as_mut().rust_mut().update = found;
                self.as_mut().show_update(status, 0, "");
                if install {
                    self.as_mut().install_update();
                }
            }
            BgEvent::UpdateProgress(percent) => self.as_mut().show_update("downloading", percent, ""),
            BgEvent::UpdateInstalled => {
                let version = self.rust().update.as_ref().map(|u| u.version.clone()).unwrap_or_default();
                self.as_mut().show_update("ready", 100, "");
                let text = say("Canto %1 is installed. It starts the next time you open Canto", &[&version]);
                self.as_mut().set_status_message(QString::from(&text));
            }
            BgEvent::UpdateFailed(text) => self.as_mut().show_update("error", 0, text),
            BgEvent::PlaylistDeleted(id) => {
                self.as_mut().forget_playlist(&id);
                self.as_mut().set_status_message(QString::from("Playlist deleted"));
            }
            BgEvent::AppleSynced { storefront, recommendations } => {
                {
                    let mut rust = self.as_mut().rust_mut();
                    rust.apple_session.storefront = storefront.clone();
                    let session_copy = rust.apple_session.clone();
                    if let Some(db) = rust.db.as_ref() {
                        let _ = db.save_apple_session(&session_copy);
                    }
                }
                let recs_s = serde_json::to_string(&recommendations).unwrap_or_else(|_| "[]".into());
                self.as_mut().set_recommendations_json(QString::from(&recs_s));
                self.as_mut().set_apple_storefront(QString::from(&storefront));
            }
            BgEvent::PlaylistChanged { id, name, order } => self.as_mut().apply_playlist(&id, name, &order),
            BgEvent::SongsDeleted(ids, failed) => {
                self.as_mut().forget_songs(&ids);
                self.as_mut().set_status_message(QString::from(&if failed > 0 {
                    "Apple Music did not delete everything, try again".to_string()
                } else {
                    say("%1 songs deleted from your library", &[&ids.len().to_string()])
                }));
            }
            BgEvent::Folders { account, folders } => {
                if account == self.rust().apple_session.music_user_token {
                    let json = serde_json::to_string(&folders).unwrap_or_else(|_| "[]".into());
                    if let Some(db) = self.rust().db.as_ref() {
                        let _ = db.set_kv("playlist_folders", &json);
                    }
                    self.as_mut().set_folders_json(QString::from(&json));
                }
            }
            BgEvent::FoldersChanged(text) => {
                self.as_mut().set_status_message(QString::from(text));
                let Access { dt, ut, tx, .. } = self.access();
                runtime().spawn(async move { load_folders(&AppleMusicClient::new(), &dt, &ut, &tx).await });
            }
            BgEvent::Credits(id, groups) => {
                let json = serde_json::json!({ "id": id, "loading": false, "groups": groups }).to_string();
                self.as_mut().set_credits_json(QString::from(&json));
            }
            BgEvent::SeeAll { key, found } => {
                if serde_json::from_str::<serde_json::Value>(&self.see_all_json().to_string())
                    .is_ok_and(|v| v["key"] != key.as_str())
                {
                    return; // another list is open by now
                }
                let json = match found {
                    Some((tracks, items)) => {
                        self.as_mut().cache_catalog_tracks(&tracks);
                        let all = serde_json::json!({ "key": key, "tracks": tracks, "items": items }).to_string();
                        self.cache_page(&format!("all:{key}"), &all);
                        all
                    }
                    None if self.cached_page(&format!("all:{key}")).is_some() => return,
                    None => serde_json::json!({ "key": key, "failed": true }).to_string(),
                };
                self.as_mut().set_see_all_json(QString::from(&json));
            }
            BgEvent::AppleSearchReady(query, SearchResults { top, tracks, albums, playlists, artists }) => {
                self.as_mut().cache_catalog_tracks(&tracks);
                if self.rust().search_query != query {
                    return;
                }
                let combined_json = {
                    let rust = self.rust();
                    let q_low = query.to_lowercase();
                    let mut local_matches: Vec<Track> = rust
                        .tracks
                        .iter()
                        .filter(|t| {
                            t.title.to_lowercase().contains(&q_low)
                                || t.artist.to_lowercase().contains(&q_low)
                                || t.album.to_lowercase().contains(&q_low)
                        })
                        .cloned()
                        .collect();
                    for t in tracks {
                        if !local_matches.iter().any(|l| l.id == t.id) {
                            local_matches.push(t);
                        }
                    }
                    serde_json::to_string(&serde_json::json!({
                        "query": query,
                        "top": top,
                        "tracks": local_matches,
                        "albums": albums,
                        "playlists": playlists,
                        "artists": artists,
                    }))
                    .unwrap_or_else(|_| "{}".into())
                };
                self.as_mut().set_search_results_json(QString::from(&combined_json));
            }
            BgEvent::Status(msg) => {
                self.as_mut().set_status_message(QString::from(&msg));
            }
        }
    }
}

//! Playing: the queue, the two players (local files and Apple's), lyrics and the equalizer.

use super::*;

impl qobject::CantoBackend {
    pub(super) fn emit_apple_cmd(mut self: Pin<&mut Self>, payload: serde_json::Value) {
        let seq = {
            let mut rust = self.as_mut().rust_mut();
            rust.cmd_seq += 1;
            rust.cmd_seq
        };
        let mut obj = payload;
        if let Some(m) = obj.as_object_mut() {
            m.insert("seq".into(), serde_json::json!(seq));
        }
        let s = serde_json::to_string(&obj).unwrap_or_else(|_| "{}".into());
        self.set_apple_command_json(QString::from(&s));
    }

    /// Every few seconds, so even a power cut loses almost nothing
    pub(super) fn keep_position(mut self: Pin<&mut Self>) {
        let now = unix_ms();
        if !*self.as_ref().is_playing() || self.rust().radio_active || now < self.rust().saved_at_ms + 4000 {
            return;
        }
        let since = now - self.rust().saved_at_ms;
        self.as_mut().rust_mut().saved_at_ms = now;
        self.save_position();
        let rust = self.rust();
        if let (Some(db), Some(play), true) = (rust.db.as_ref(), rust.current_play, since < 8000) {
            let _ = db.add_listened(play, since as i64);
        }
    }

    pub(super) fn save_position(&self) {
        let r = self.rust();
        if let (Some(db), Some(t)) = (r.db.as_ref(), r.current_track.as_ref()) {
            let _ = db.set_kv("last_position", &serde_json::json!([t.id, *self.position_ms()]).to_string());
        }
    }

    pub(super) fn refresh_queue_props(mut self: Pin<&mut Self>) {
        {
            let r = self.rust();
            if let (Some(db), false) = (r.db.as_ref(), r.radio_active) {
                let rest: Vec<&Track> = r.queue.iter().skip(r.queue_index).take(200).collect();
                let _ = db.set_kv("last_queue", &serde_json::to_string(&rest).unwrap_or_else(|_| "[]".into()));
                let _ = db.set_kv("queue_title", &self.queue_title().to_string());
            }
        }
        let (q_json, h_json) = {
            let rust = self.rust();
            let upcoming: Vec<&Track> = if rust.queue_index + 1 < rust.queue.len() {
                rust.queue[rust.queue_index + 1..].iter().collect()
            } else {
                Vec::new()
            };
            (
                serde_json::to_string(&upcoming).unwrap_or_else(|_| "[]".into()),
                serde_json::to_string(&rust.history).unwrap_or_else(|_| "[]".into()),
            )
        };
        self.as_mut().set_queue_json(QString::from(&q_json));
        self.as_mut().set_history_json(QString::from(&h_json));
        self.announce_next();
    }

    /// Official Apple Music TTML first, then LRCLIB / local .lrc. Results are tagged with
    /// the track id so a slow answer never lands on the next song.
    pub(super) fn fetch_lyrics(mut self: Pin<&mut Self>, track: &Track) {
        if self.rust().lyrics_track_id == track.id {
            return;
        }
        self.as_mut().rust_mut().lyrics_track_id = track.id.clone();
        if let Some((_, known)) = self.rust().lyrics_ready.iter().find(|(id, _)| *id == track.id) {
            let known = QString::from(known);
            self.as_mut().set_lyrics_json(known);
            return;
        }
        self.as_mut().set_lyrics_json(QString::from(
            "{\"loading\":true,\"synced\":false,\"lines\":[],\"plain\":\"\",\"sourceLabel\":\"\"}",
        ));

        self.ask_lyrics(track);
    }

    fn ask_lyrics(&self, track: &Track) {
        let signed_in = *self.apple_signed_in();
        let tx = self.rust().bg_tx.clone();
        let session = self.rust().apple_session.clone();
        let t = track.clone();
        runtime().spawn(async move {
            let (dt, ut) = (session.developer_token, session.music_user_token);
            if signed_in && !dt.is_empty() && !ut.is_empty() {
                if let Some(aid) = t.apple_id.as_deref() {
                    let client = AppleMusicClient::new();
                    if let Ok(Some(lyrics)) = client.fetch_apple_lyrics(&dt, &ut, &session.storefront, aid).await {
                        let _ = tx.send(BgEvent::LyricsReady { track_id: t.id, lyrics });
                        return;
                    }
                }
            }
            let lyrics =
                fetch_synced_lyrics(&t.title, &t.artist, &t.album, t.duration_ms / 1000, t.file_path.as_deref())
                    .await
                    .unwrap_or_default();
            let _ = tx.send(BgEvent::LyricsReady { track_id: t.id, lyrics });
        });
    }

    /// The restored "last played" track has no lyrics until someone asks for them
    pub fn ensure_lyrics(mut self: Pin<&mut Self>) {
        if let Some(t) = self.rust().current_track.clone() {
            self.as_mut().fetch_lyrics(&t);
        }
    }

    pub(super) fn start_playing_track(mut self: Pin<&mut Self>, track: Track) {
        self.as_mut().rust_mut().join_start = None;
        let at = std::mem::take(&mut self.as_mut().rust_mut().start_at);
        let already_playing = std::mem::take(&mut self.as_mut().rust_mut().already_playing);
        self.as_mut().set_audible(already_playing);
        let prev = self.rust().current_track.clone();
        if let Some(p) = prev {
            let mut rust = self.as_mut().rust_mut();
            if p.id != track.id {
                let p = Track { queued: String::new(), ..p };
                rust.history.insert(0, p);
                rust.history.truncate(50);
            }
        }

        let track_json = serde_json::to_string(&track).unwrap_or_else(|_| "{}".into());
        let dur_ms = track.duration_ms as i64;
        let is_apple = track.source == TrackSource::AppleMusic;
        let signed_in = *self.as_ref().apple_signed_in();

        // Persist last played track so next launch immediately displays it in the Top LCD Bar
        {
            let mut rust = self.as_mut().rust_mut();
            rust.restored_not_started = false;
            rust.radio_active = false;
            if let Some(db) = rust.db.as_ref() {
                let _ = db.save_last_track(&track);
            }
        }

        self.as_mut().fetch_lyrics(&track);

        // Update OS MPRIS2 / SMTC metadata + Discord Rich Presence + Scrobbler Now Playing
        {
            let title = track.title.clone();
            let artist = track.artist.clone();
            let album = track.album.clone();
            let cover = track.artwork_url.clone();
            let dur = track.duration_ms;
            let mut rust = self.as_mut().rust_mut();
            rust.scrobbled_current = false;
            rust.current_play = None;
            rust.song_began = unix_ms();
            rust.media_bridge.update_metadata(&title, &artist, &album, &cover, dur);
            rust.media_bridge.update_playback(true);
            let shown = presence(&track, &rust.settings, &rust.apple_session.storefront, 0, dur);
            rust.discord_rpc.update(shown);
            let settings_snap = rust.settings.clone();
            let track_snap = track.clone();
            if settings_snap.listenbrainz_enabled || settings_snap.lastfm_enabled {
                runtime().spawn(async move {
                    scrobble_now_playing(&settings_snap, &track_snap).await;
                });
            }
        }

        if is_apple && signed_in {
            self.rust().audio.stop();
            let badge = track.quality_badge.clone();
            let song = song_facts(&track);
            self.as_mut().rust_mut().current_track = Some(track);
            self.as_mut().set_playback_engine(QString::from("apple"));
            self.as_mut().set_current_track_json(QString::from(&track_json));
            self.as_mut().set_active_audio_badge(QString::from(&badge));
            self.as_mut().set_duration_ms(dur_ms);
            self.as_mut().set_position_ms(at);
            self.as_mut().set_is_playing(true);

            if !already_playing && !song["id"].is_null() {
                let order = serde_json::json!({ "action": "playSong", "id": song["id"], "song": song, "at": at as f64 / 1000.0 });
                self.as_mut().emit_apple_cmd(order);
            }
        } else if is_apple {
            // Instant 30s Apple Music AAC preview via pure-Rust symphonia + 10-band EQ when not signed in!
            self.as_mut().emit_apple_cmd(serde_json::json!({ "action": "pause" }));
            let preview_url = track.preview_url.clone();
            let tid = track.id.clone();
            self.as_mut().rust_mut().current_track = Some(track);
            self.as_mut().set_playback_engine(QString::from("local"));
            self.as_mut().set_current_track_json(QString::from(&track_json));
            self.as_mut().set_active_audio_badge(QString::from("Preview · Apple Music"));
            self.as_mut().set_duration_ms(30_000);
            self.as_mut().set_position_ms(0);
            if let Some(url) = preview_url {
                let tx = self.rust().bg_tx.clone();
                self.as_mut().set_is_playing(true);
                self.as_mut().set_status_message(QString::from(
                    "Playing a 30 second preview. Sign in with your Apple Account for the full song",
                ));
                runtime().spawn(async move {
                    let client = AppleMusicClient::new();
                    match client.download_preview_bytes(&url).await {
                        Ok(bytes) => {
                            let _ = tx.send(BgEvent::PreviewBytesReady { track_id: tid, bytes });
                        }
                        Err(e) => {
                            let _ = tx.send({
                                tracing::warn!("preview: {e}");
                                BgEvent::Status("The preview could not be loaded".into())
                            });
                        }
                    }
                });
            } else {
                self.as_mut().set_is_playing(false);
                self.as_mut().set_status_message(QString::from("Sign in with your Apple Account to play this song"));
            }
        } else if let Some(path) = track.file_path.clone() {
            let badge = track.quality_badge.clone();
            self.as_mut().emit_apple_cmd(serde_json::json!({
                "action": "pause"
            }));
            self.rust().audio.play_file(PathBuf::from(path));
            self.as_mut().rust_mut().current_track = Some(track);
            self.as_mut().set_playback_engine(QString::from("local"));
            self.as_mut().set_current_track_json(QString::from(&track_json));
            self.as_mut().set_active_audio_badge(QString::from(&badge));
            self.as_mut().set_duration_ms(dur_ms);
            self.as_mut().set_position_ms(0);
            self.as_mut().set_is_playing(true);
            if at > 0 {
                self.as_mut().seek_to(at);
            }
        }

        self.as_mut().refresh_queue_props();
        self.maybe_seed_autoplay(false);
    }

    pub(super) fn maybe_seed_autoplay(mut self: Pin<&mut Self>, play_immediately: bool) {
        if !*self.as_ref().autoplay_enabled() || !*self.as_ref().apple_signed_in() {
            return;
        }
        let params = {
            let mut rust = self.as_mut().rust_mut();
            let remaining = rust.queue.len().saturating_sub(rust.queue_index + 1);
            if !play_immediately && remaining >= 3 {
                return;
            }
            let seed_id = rust
                .queue
                .last()
                .and_then(|t| t.apple_id.clone())
                .or_else(|| rust.current_track.as_ref().and_then(|t| t.apple_id.clone()));
            let Some(sid) = seed_id else {
                return;
            };
            if rust.autoplay_in_flight_seed == sid && !play_immediately {
                return;
            }
            rust.autoplay_in_flight_seed = sid.clone();
            (
                sid,
                rust.apple_session.developer_token.clone(),
                rust.apple_session.music_user_token.clone(),
                rust.apple_session.storefront.clone(),
                rust.bg_tx.clone(),
            )
        };
        let (sid, dt, ut, sf, tx) = params;
        if dt.is_empty() || ut.is_empty() {
            return;
        }
        runtime().spawn(async move {
            let client = AppleMusicClient::new();
            match client.fetch_autoplay_tracks(&dt, &ut, &sf, &sid).await {
                Ok(tracks) if !tracks.is_empty() => {
                    let _ = tx.send(BgEvent::AutoplayTracksReady { seed_id: sid, tracks, play_immediately });
                }
                Ok(_) => {
                    tracing::warn!("Apple Autoplay returned 0 tracks for seed {sid}");
                }
                Err(e) => {
                    tracing::warn!("Apple Autoplay fetch failed for seed {sid}: {e}");
                }
            }
        });
    }

    pub(super) fn maybe_trigger_scrobble(mut self: Pin<&mut Self>, pos_ms: i64, dur_ms: i64) {
        if pos_ms < 15_000 {
            return;
        }
        let threshold = if dur_ms > 0 { (dur_ms / 2).clamp(15_000, 240_000) } else { 30_000 };
        if pos_ms < threshold {
            return;
        }
        let (should, settings_snap, track_snap) = {
            let mut guard = self.as_mut().rust_mut();
            let rust = &mut *guard;
            if !rust.scrobbled_current {
                let heard = (rust.db.as_ref(), rust.current_track.as_ref());
                rust.current_play = match heard {
                    (Some(db), Some(t)) => {
                        let heard = pos_ms.min((unix_ms() - rust.song_began) as i64);
                        db.add_play(t, (unix_ms() / 1000) as i64, heard).ok()
                    }
                    _ => None,
                };
            }
            if rust.scrobbled_current {
                (false, rust.settings.clone(), None)
            } else {
                rust.scrobbled_current = true;
                (
                    rust.settings.listenbrainz_enabled || rust.settings.lastfm_enabled,
                    rust.settings.clone(),
                    rust.current_track.clone(),
                )
            }
        };
        if should {
            if let Some(t) = track_snap {
                runtime().spawn(async move {
                    scrobble_completed(&settings_snap, &t).await;
                });
            }
        }
    }

    pub(super) fn handle_track_finished(mut self: Pin<&mut Self>) {
        // Stopped until something new starts, so the next Play restarts instead of resuming silence
        self.as_mut().set_is_playing(false);
        self.as_mut().rust_mut().restored_not_started = true;
        self.as_mut().rust_mut().media_bridge.update_playback(false);
        if *self.as_ref().stop_after_song() {
            self.stop_after_this_song(false);
            return;
        }
        let repeat = *self.as_ref().repeat_mode();
        if repeat == 2 {
            if let Some(cur) = self.rust().current_track.clone() {
                self.start_playing_track(cur);
                return;
            }
        }
        self.next_track();
    }

    pub(super) fn play_track(mut self: Pin<&mut Self>, track_id: &QString) {
        let id = track_id.to_string();
        if let Some(track) = self.as_ref().find_track(&id) {
            {
                let mut rust = self.as_mut().rust_mut();
                let mut album_tracks: Vec<Track> =
                    rust.tracks.iter().filter(|t| t.album_id == track.album_id).cloned().collect();
                if album_tracks.is_empty() {
                    album_tracks.push(track.clone());
                }
                let start_idx = album_tracks.iter().position(|t| t.id == track.id).unwrap_or(0);
                rust.queue = album_tracks;
                rust.queue_index = start_idx;
            }
            self.start_playing_track(track);
        }
    }

    pub fn play_track_list_json(mut self: Pin<&mut Self>, tracks_json: &QString, start_index: i32, shuffle: bool) {
        let raw = tracks_json.to_string();
        let mut list: Vec<Track> = serde_json::from_str(&raw).unwrap_or_default();
        if list.is_empty() {
            return;
        }
        list.iter_mut().for_each(|t| t.queued.clear());
        self.as_mut().name_queue(&list);
        self.as_mut().cache_catalog_tracks(&list);
        let idx = if shuffle {
            simple_shuffle(&mut list);
            self.as_mut().set_shuffle_enabled(true);
            0
        } else {
            (start_index.max(0) as usize).min(list.len() - 1)
        };
        let chosen = list[idx].clone();
        {
            let mut rust = self.as_mut().rust_mut();
            rust.queue = list;
            rust.queue_index = idx;
        }
        self.start_playing_track(chosen);
    }

    pub(super) fn play_album(mut self: Pin<&mut Self>, album_id: &QString, shuffle: bool) {
        let aid = album_id.to_string();
        let mut list: Vec<Track> = self.rust().tracks.iter().filter(|t| t.album_id == aid).cloned().collect();
        if list.is_empty() {
            // Try catalog tracks cached for this album
            list = self.rust().catalog_tracks.iter().filter(|t| t.album_id == aid).cloned().collect();
        }
        if list.is_empty() {
            return;
        }
        if shuffle {
            simple_shuffle(&mut list);
            self.as_mut().set_shuffle_enabled(true);
        }
        let first = list[0].clone();
        {
            let mut rust = self.as_mut().rust_mut();
            rust.queue = list;
            rust.queue_index = 0;
        }
        self.start_playing_track(first);
    }

    pub(super) fn play_playlist(mut self: Pin<&mut Self>, playlist_id: &QString, shuffle: bool) {
        let pid = playlist_id.to_string();
        let mut list: Vec<Track> = {
            let rust = self.rust();
            if pid == "favorites" {
                rust.tracks.iter().filter(|t| t.is_favorite).cloned().collect()
            } else if let Some(pl) = rust.playlists.iter().find(|p| p.id == pid) {
                pl.track_ids.iter().filter_map(|tid| rust.tracks.iter().find(|t| &t.id == tid).cloned()).collect()
            } else {
                Vec::new()
            }
        };
        if list.is_empty() {
            return;
        }
        if shuffle {
            simple_shuffle(&mut list);
            self.as_mut().set_shuffle_enabled(true);
        }
        let first = list[0].clone();
        {
            let mut rust = self.as_mut().rust_mut();
            rust.queue = list;
            rust.queue_index = 0;
        }
        self.start_playing_track(first);
    }

    pub fn toggle_play_pause(mut self: Pin<&mut Self>) {
        if self.rust().restored_not_started {
            if let Some(t) = self.rust().current_track.clone() {
                let at = *self.as_ref().position_ms();
                self.as_mut().rust_mut().start_at = if at > 2000 { at } else { 0 };
                self.as_mut().start_playing_track(t);
                return;
            }
        }
        if self.rust().current_track.is_none() {
            let first = self.rust().tracks.first().or_else(|| self.rust().catalog_tracks.first()).cloned();
            if let Some(t) = first {
                let id = QString::from(&t.id);
                self.play_track(&id);
            }
            return;
        }
        let next = !*self.as_ref().is_playing();
        self.as_ref().save_position();
        let is_apple = self.as_ref().playback_engine().to_string() == "apple";
        if is_apple {
            self.as_mut().emit_apple_cmd(serde_json::json!({
                "action": if next { "play" } else { "pause" }
            }));
        } else {
            self.rust().audio.set_playing(next);
        }
        self.as_mut().rust_mut().media_bridge.update_playback(next);
        self.as_mut().set_is_playing(next);
        let pos = *self.as_ref().position_ms() as u64;
        let dur = *self.as_ref().duration_ms() as u64;
        {
            let rust = self.rust();
            if next {
                if let Some(cur) = rust.current_track.as_ref() {
                    rust.discord_rpc.update(presence(cur, &rust.settings, &rust.apple_session.storefront, pos, dur));
                }
            } else {
                rust.discord_rpc.clear();
            }
        }
    }

    pub fn next_track(mut self: Pin<&mut Self>) {
        let repeat = *self.as_ref().repeat_mode();
        let next_item = {
            let mut rust = self.as_mut().rust_mut();
            if rust.queue.is_empty() {
                None
            } else if rust.queue_index + 1 < rust.queue.len() {
                rust.queue_index += 1;
                Some(rust.queue[rust.queue_index].clone())
            } else if repeat == 1 {
                rust.queue_index = 0;
                Some(rust.queue[0].clone())
            } else {
                None
            }
        };
        if let Some(t) = next_item {
            self.start_playing_track(t);
        } else if *self.as_ref().autoplay_enabled() && *self.as_ref().apple_signed_in() {
            self.as_mut().set_status_message(QString::from("Apple Music is choosing similar songs…"));
            self.maybe_seed_autoplay(true);
        } else if !*self.as_ref().is_playing() {
            self.rust().audio.set_playing(false);
            self.set_position_ms(0);
        }
    }

    pub fn previous_track(mut self: Pin<&mut Self>) {
        let pos = *self.as_ref().position_ms();
        if pos > 3500 {
            self.seek_to(0);
            return;
        }
        let prev_item = {
            let mut rust = self.as_mut().rust_mut();
            if rust.queue_index > 0 && !rust.queue.is_empty() {
                rust.queue_index -= 1;
                Some(rust.queue[rust.queue_index].clone())
            } else if !rust.history.is_empty() {
                let t = rust.history.remove(0);
                rust.queue.insert(0, t.clone());
                rust.queue_index = 0;
                rust.current_track = None;
                Some(t)
            } else {
                None
            }
        };
        if let Some(t) = prev_item {
            self.start_playing_track(t);
        } else {
            self.seek_to(0);
        }
    }

    pub fn seek_to(mut self: Pin<&mut Self>, ms: i64) {
        let clamped = ms.max(0);
        let is_apple = self.as_ref().playback_engine().to_string() == "apple";
        if is_apple {
            self.as_mut().emit_apple_cmd(serde_json::json!({
                "action": "seek",
                "seconds": (clamped as f64) / 1000.0
            }));
        } else {
            self.rust().audio.seek_ms(clamped as u64);
        }
        self.as_mut().set_audible(false);
        self.as_mut().set_position_ms(clamped);
        let playing = *self.as_ref().is_playing();
        let dur = *self.as_ref().duration_ms() as u64;
        if playing {
            let rust = self.rust();
            if let Some(cur) = rust.current_track.as_ref() {
                rust.discord_rpc.update(presence(
                    cur,
                    &rust.settings,
                    &rust.apple_session.storefront,
                    clamped as u64,
                    dur,
                ));
            }
        }
    }

    pub fn set_volume_level(mut self: Pin<&mut Self>, value: f64) {
        let level = (value.clamp(0.0, 1.0) * 100.0).round() / 100.0;
        if level > 0.0 {
            self.as_mut().rust_mut().unmute_to = level;
        }
        self.as_mut().set_volume(level);
        // The interface answers with set_output_level, which knows about fades
        self.as_mut().set_gain(gain_of(level));
        self.as_mut().rust_mut().media_bridge.update_volume(level);
        // Dragging calls this on every pixel; poll_tick writes once the value rests
        self.as_mut().rust_mut().volume_changed = Some(std::time::Instant::now());
    }

    pub fn toggle_mute(self: Pin<&mut Self>) {
        let level = if *self.as_ref().volume() > 0.0 { 0.0 } else { self.rust().unmute_to };
        self.set_volume_level(level);
    }

    pub fn toggle_shuffle(mut self: Pin<&mut Self>) {
        let next = !*self.as_ref().shuffle_enabled();
        self.as_mut().set_shuffle_enabled(next);
        if next {
            let mut rust = self.as_mut().rust_mut();
            let idx = rust.queue_index;
            if idx + 1 < rust.queue.len() {
                let upcoming = &mut rust.queue[idx + 1..];
                let first = user_part(upcoming); // what was added by hand keeps its turn
                simple_shuffle(&mut upcoming[first..]);
            }
        }
        self.as_mut().refresh_queue_props();
        self.save_prefs();
    }

    pub fn cycle_repeat(mut self: Pin<&mut Self>) {
        let next = (*self.as_ref().repeat_mode() + 1) % 3;
        self.as_mut().set_repeat_mode(next);
        self.as_mut().announce_next();
        self.save_prefs();
    }

    pub(super) fn seed_queue_from_current(mut self: Pin<&mut Self>) {
        let mut rust = self.as_mut().rust_mut();
        if rust.queue.is_empty() {
            if let Some(cur) = rust.current_track.clone() {
                rust.queue.push(cur);
                rust.queue_index = 0;
            }
        }
    }

    pub fn add_to_queue(mut self: Pin<&mut Self>, track_id: &QString) {
        let id = track_id.to_string();
        if let Some(t) = self.as_ref().find_track(&id) {
            self.as_mut().seed_queue_from_current();
            {
                let mut rust = self.as_mut().rust_mut();
                let next = (rust.queue_index + 1).min(rust.queue.len());
                let at = next + user_part(&rust.queue[next..]);
                rust.queue.insert(at, Track { queued: "user".into(), ..t });
            }
            self.as_mut().refresh_queue_props();
            self.set_status_message(QString::from("Added to the queue"));
        }
    }

    pub fn play_next(mut self: Pin<&mut Self>, track_id: &QString) {
        let id = track_id.to_string();
        if let Some(t) = self.as_ref().find_track(&id) {
            self.as_mut().seed_queue_from_current();
            {
                let mut rust = self.as_mut().rust_mut();
                let pos = (rust.queue_index + 1).min(rust.queue.len());
                rust.queue.insert(pos, Track { queued: "user".into(), ..t });
            }
            self.as_mut().refresh_queue_props();
            self.set_status_message(QString::from("Plays next"));
        }
    }

    pub fn play_queue_index(mut self: Pin<&mut Self>, index: i32) {
        if index < 0 {
            return;
        }
        let item = {
            let mut rust = self.as_mut().rust_mut();
            let abs_idx = rust.queue_index + 1 + (index as usize);
            if abs_idx < rust.queue.len() {
                rust.queue_index = abs_idx;
                Some(rust.queue[abs_idx].clone())
            } else {
                None
            }
        };
        if let Some(t) = item {
            self.start_playing_track(t);
        }
    }

    /// "From …" above the queue: the album when all songs share one. A playlist sets its name after this.
    pub(super) fn name_queue(mut self: Pin<&mut Self>, tracks: &[Track]) {
        let album = tracks.first().filter(|f| tracks.len() > 1 && tracks.iter().all(|t| t.album_id == f.album_id));
        self.as_mut().set_queue_title(QString::from(album.map_or("", |t| t.album.as_str())));
    }

    /// Both counted from the first song that is still to come
    pub fn move_queue_item(mut self: Pin<&mut Self>, from: i32, to: i32) {
        {
            let mut rust = self.as_mut().rust_mut();
            let first = (rust.queue_index + 1).min(rust.queue.len());
            move_item(&mut rust.queue[first..], from, to);
        }
        self.refresh_queue_props();
    }

    pub fn set_output_level(&self, level: f64) {
        self.rust().audio.set_volume(level.clamp(0.0, 1.0) as f32);
    }

    /// Signing out: whatever came from Apple stops and leaves the queue
    pub(super) fn forget_apple_playback(mut self: Pin<&mut Self>) {
        let from_apple = self.rust().current_track.as_ref().is_none_or(|t| t.source == TrackSource::AppleMusic);
        {
            let mut guard = self.as_mut().rust_mut();
            let rust = &mut *guard;
            rust.queue.retain(|t| t.source == TrackSource::Local);
            rust.history.retain(|t| t.source == TrackSource::Local);
            let current = rust.current_track.as_ref().map(|t| t.id.clone());
            rust.queue_index = rust.queue.iter().position(|t| Some(&t.id) == current.as_ref()).unwrap_or(0);
            rust.catalog_tracks.clear();
            if from_apple {
                rust.lyrics_track_id.clear();
                rust.current_track = None;
                rust.radio_active = false;
                rust.queue.clear();
                rust.audio.stop();
                rust.media_bridge.update_playback(false);
                rust.discord_rpc.clear();
                if let Some(db) = rust.db.as_ref() {
                    let _ = db.set_kv("last_played_track", "");
                }
            }
        }
        if from_apple {
            self.as_mut().emit_apple_cmd(serde_json::json!({ "action": "pause" }));
            self.as_mut().set_is_playing(false);
            self.as_mut().set_current_track_json(QString::from("{}"));
            self.as_mut().set_position_ms(0);
            self.as_mut().set_duration_ms(0);
            self.as_mut().set_playback_engine(QString::from("local"));
            self.as_mut().set_active_audio_badge(QString::from(""));
            self.as_mut().set_lyrics_json(QString::from("{}"));
        }
        self.refresh_queue_props();
    }

    pub fn remove_queue_index(mut self: Pin<&mut Self>, index: i32) {
        if index < 0 {
            return;
        }
        {
            let mut rust = self.as_mut().rust_mut();
            let abs_idx = rust.queue_index + 1 + (index as usize);
            if abs_idx < rust.queue.len() {
                rust.queue.remove(abs_idx);
            }
        }
        self.refresh_queue_props();
    }

    pub fn clear_queue(mut self: Pin<&mut Self>) {
        {
            let mut rust = self.as_mut().rust_mut();
            let keep = (rust.queue_index + 1).min(rust.queue.len());
            rust.queue.truncate(keep);
        }
        self.refresh_queue_props();
    }

    pub fn set_eq_enabled(mut self: Pin<&mut Self>, enabled: bool) {
        let json = {
            let mut rust = self.as_mut().rust_mut();
            rust.eq_state.enabled = enabled;
            rust.audio.set_eq_enabled(enabled);
            if let Some(db) = rust.db.as_ref() {
                let _ = db.save_eq(&rust.eq_state);
            }
            serde_json::to_string(&rust.eq_state).unwrap_or_else(|_| "{}".into())
        };
        self.set_eq_state_json(QString::from(&json));
    }

    pub fn set_eq_band(mut self: Pin<&mut Self>, index: i32, gain_db: f64) {
        let idx = index as usize;
        let json = {
            let mut rust = self.as_mut().rust_mut();
            if idx < rust.eq_state.bands.len() {
                rust.eq_state.bands[idx].gain_db = (gain_db as f32).clamp(-12.0, 12.0);
                rust.eq_state.preset = "Custom".to_string();
                let mut gains = [0.0f32; 10];
                for (i, b) in rust.eq_state.bands.iter().take(10).enumerate() {
                    gains[i] = b.gain_db;
                }
                rust.audio.set_eq_gains(gains);
                if let Some(db) = rust.db.as_ref() {
                    let _ = db.save_eq(&rust.eq_state);
                }
            }
            serde_json::to_string(&rust.eq_state).unwrap_or_else(|_| "{}".into())
        };
        self.set_eq_state_json(QString::from(&json));
    }

    pub fn apply_eq_preset(mut self: Pin<&mut Self>, name: &QString) {
        let preset_name = name.to_string();
        if let Some(gains) = EqState::preset_gains(&preset_name) {
            let json = {
                let mut rust = self.as_mut().rust_mut();
                rust.eq_state.preset = preset_name;
                rust.eq_state.enabled = true;
                for (i, b) in rust.eq_state.bands.iter_mut().take(10).enumerate() {
                    b.gain_db = gains[i];
                }
                rust.audio.set_eq_enabled(true);
                rust.audio.set_eq_gains(gains);
                if let Some(db) = rust.db.as_ref() {
                    let _ = db.save_eq(&rust.eq_state);
                }
                serde_json::to_string(&rust.eq_state).unwrap_or_else(|_| "{}".into())
            };
            self.set_eq_state_json(QString::from(&json));
        }
    }

    pub(super) fn play_radio_station(mut self: Pin<&mut Self>, station_id: &QString) {
        let sid = station_id.to_string();
        if !*self.as_ref().apple_signed_in() {
            self.set_status_message(QString::from("Sign in with your Apple Account for live radio"));
            return;
        }
        self.rust().audio.stop();
        self.as_mut().set_playback_engine(QString::from("apple"));
        self.as_mut().set_is_playing(true);
        self.as_mut().set_active_audio_badge(QString::from("Apple Music Radio"));
        {
            let mut rust = self.as_mut().rust_mut();
            rust.radio_active = true;
            rust.restored_not_started = false;
            rust.queue.clear();
            rust.queue_index = 0;
        }
        self.as_mut().set_position_ms(0);
        self.as_mut().set_duration_ms(0);
        self.as_mut().show_radio_track(radio_placeholder());
        self.as_mut().refresh_queue_props();
        self.as_mut().emit_apple_cmd(serde_json::json!({
            "action": "playStation",
            "id": sid
        }));
    }

    pub fn report_radio_item(
        mut self: Pin<&mut Self>,
        id: &QString,
        title: &QString,
        artist: &QString,
        artwork: &QString,
    ) {
        if !self.rust().radio_active {
            return;
        }
        let id = id.to_string();
        let is_song = !id.is_empty() && id.chars().all(|c| c.is_ascii_digit());
        let track = Track {
            id: format!("am_{id}"),
            title: title.to_string(),
            artist: artist.to_string(),
            artwork_url: artwork.to_string(),
            apple_id: is_song.then(|| id.clone()),
            ..radio_placeholder()
        };
        self.as_mut().show_radio_track(track);
        if is_song {
            let Access { dt, ut, sf, tx } = self.access();
            runtime().spawn(async move {
                if let Ok(found) = AppleMusicClient::new().fetch_songs(&dt, &ut, &sf, &[id]).await {
                    if let Some(t) = found.into_iter().next() {
                        let _ = tx.send(BgEvent::RadioTrack(t));
                    }
                }
            });
        }
    }

    pub(super) fn show_radio_track(mut self: Pin<&mut Self>, track: Track) {
        let json = serde_json::to_string(&track).unwrap_or_else(|_| "{}".into());
        self.as_mut().set_current_track_json(QString::from(&json));
        {
            let mut rust = self.as_mut().rust_mut();
            rust.media_bridge.update_metadata(
                &track.title,
                &track.artist,
                &track.album,
                &track.artwork_url,
                track.duration_ms,
            );
            rust.media_bridge.update_playback(true);
            rust.current_track = Some(track.clone());
        }
        self.as_mut().cache_catalog_tracks(std::slice::from_ref(&track));
        self.as_mut().fetch_lyrics(&track);
    }

    /// Apple's player went on to the song it had ready. Canto follows without giving an order.
    pub fn report_apple_advanced(mut self: Pin<&mut Self>, id: &QString) {
        let id = id.to_string();
        if self.as_ref().playback_engine().to_string() != "apple" {
            return;
        }
        let expected = self.upcoming().is_some_and(|t| t.apple_id.as_deref() == Some(id.as_str()));
        self.as_mut().rust_mut().already_playing = expected;
        self.as_mut().next_track();
        self.rust_mut().already_playing = false;
    }

    /// The song `next_track` would choose, if it is clear already
    fn upcoming(&self) -> Option<Track> {
        let r = self.rust();
        if *self.stop_after_song() || *self.repeat_mode() == 2 || r.radio_active {
            return None;
        }
        match r.queue.get(r.queue_index + 1) {
            Some(t) => Some(t.clone()),
            None if *self.repeat_mode() == 1 => r.queue.first().cloned(),
            None => None,
        }
    }

    /// Lets Apple's player get the following song ready
    pub(super) fn announce_next(self: Pin<&mut Self>) {
        let next = self.upcoming().filter(|t| t.source == TrackSource::AppleMusic && t.apple_id.is_some());
        let json = next.as_ref().map_or("null".to_string(), |t| song_facts(t).to_string());
        if self.apple_next_json().to_string() != json {
            // Its lyrics are there when it begins
            if let Some(t) = next.filter(|t| !self.rust().lyrics_ready.iter().any(|(id, _)| *id == t.id)) {
                self.ask_lyrics(&t);
            }
            self.set_apple_next_json(QString::from(&json));
        }
    }

    pub fn stop_after_this_song(mut self: Pin<&mut Self>, on: bool) {
        self.as_mut().set_stop_after_song(on);
        self.announce_next();
    }

    pub fn report_apple_playback_state(
        mut self: Pin<&mut Self>,
        playing: bool,
        pos_ms: i64,
        dur_ms: i64,
        audible: bool,
    ) {
        // The idle player reports second 0 at start; that must not replace where the song was left
        if self.as_ref().playback_engine().to_string() != "apple" || self.rust().restored_not_started {
            return;
        }
        self.as_mut().set_is_playing(playing);
        self.as_mut().set_audible(audible);
        self.as_mut().set_position_ms(pos_ms.max(0));
        if dur_ms > 0 {
            self.as_mut().set_duration_ms(dur_ms);
        }
        if playing {
            self.as_mut().maybe_trigger_scrobble(pos_ms, dur_ms);
            if dur_ms > 0 && pos_ms > 0 {
                if let Some(start) = self.as_mut().rust_mut().join_start.take() {
                    let at = unix_ms() as i64 - start as i64 * 1000;
                    // Their song may be over by now; then it simply plays from the beginning
                    if at > pos_ms + 1500 && at + 3000 < dur_ms {
                        self.as_mut().seek_to(at);
                    }
                }
            }
        }
    }

    pub fn report_apple_track_ended(self: Pin<&mut Self>) {
        if self.as_ref().playback_engine().to_string() == "apple" {
            self.handle_track_finished();
        }
    }

    pub fn report_apple_playback_error(mut self: Pin<&mut Self>, message: &QString) {
        let msg = message.to_string();
        tracing::warn!("MusicKit playback error: {msg}");
        if self.rust().radio_active {
            self.as_mut().set_is_playing(false);
            self.as_mut().set_status_message(QString::from("This station cannot be played right now"));
            return;
        }
        // Fall back to Apple's preview clip. Library songs do not store its address, so look it up:
        // skipping ahead instead would play a different song than the one that was picked.
        let fallback = self
            .rust()
            .current_track
            .as_ref()
            .filter(|t| t.preview_url.is_some() || t.apple_id.is_some())
            .map(|t| (t.id.clone(), t.preview_url.clone(), t.apple_id.clone()));
        if let Some((tid, url, apple_id)) = fallback {
            let Access { dt, ut, sf, tx } = self.access();
            self.as_mut().set_playback_engine(QString::from("local"));
            self.as_mut().set_active_audio_badge(QString::from("Preview"));
            // The HiddenMusicKitPlayer prefixes messages with MusicKit's own error code
            if msg.starts_with("CONTENT_RESTRICTED") {
                self.as_mut().set_explicit_blocked(true);
            }
            self.as_mut().set_status_message(QString::from(match msg.split(':').next() {
                Some("CONTENT_RESTRICTED") => "Explicit music is off in your Apple Account: playing the preview",
                Some("TOKEN_EXPIRED" | "AUTHORIZATION_ERROR" | "ACCESS_DENIED") => {
                    "Your Apple session has expired. Sign out and in again. Playing the preview"
                }
                Some("SUBSCRIPTION_ERROR") => "No Apple Music subscription found: playing the preview",
                _ => "Apple's stream did not answer: playing the preview",
            }));
            runtime().spawn(async move {
                let client = AppleMusicClient::new();
                let url = match (url, apple_id) {
                    (Some(u), _) => Some(u),
                    (None, Some(id)) => client
                        .fetch_songs(&dt, &ut, &sf, &[id])
                        .await
                        .ok()
                        .and_then(|t| t.into_iter().next())
                        .and_then(|t| t.preview_url),
                    _ => None,
                };
                let bytes = match url {
                    Some(u) => client.download_preview_bytes(&u).await.ok(),
                    None => None,
                };
                let _ = tx.send(match bytes {
                    Some(bytes) => BgEvent::PreviewBytesReady { track_id: tid, bytes },
                    None => BgEvent::PreviewUnavailable(tid),
                });
            });
        } else {
            self.as_mut()
                .set_status_message(QString::from("This song cannot be played right now, skipping to the next"));
            self.next_track();
        }
    }

    pub fn toggle_autoplay(mut self: Pin<&mut Self>) {
        let next = !*self.as_ref().autoplay_enabled();
        self.as_mut().set_autoplay_enabled(next);
        self.as_mut().set_status_message(QString::from(if next { "Autoplay is on" } else { "Autoplay is off" }));
        self.as_mut().save_prefs();
        if next {
            self.maybe_seed_autoplay(false);
        }
    }

    pub fn play_catalog_album(self: Pin<&mut Self>, album_json: &QString, shuffle: bool) {
        let Ok(alb) = serde_json::from_str::<Album>(&album_json.to_string()) else {
            return;
        };
        if alb.source == TrackSource::Local || alb.catalog_id.is_none() {
            let id = QString::from(&alb.id);
            self.play_album(&id, shuffle);
            return;
        }
        let cid = alb.catalog_id.clone().unwrap_or_default();
        let Access { dt, ut, sf, tx } = self.access();
        if dt.is_empty() {
            return;
        }
        self.set_status_message(QString::from(&say("Playing %1…", &[&alb.title])));
        runtime().spawn(async move {
            let client = AppleMusicClient::new();
            match client.fetch_album_detail(&dt, &ut, &sf, &cid).await {
                Ok((_, tracks)) if !tracks.is_empty() => {
                    let _ = tx.send(BgEvent::CatalogPlayReady { tracks, shuffle, from: String::new() });
                }
                _ => {
                    let _ = tx.send(BgEvent::Status("No songs to play were found".into()));
                }
            }
        });
    }

    pub fn play_catalog_playlist(self: Pin<&mut Self>, playlist_json: &QString, shuffle: bool) {
        let Ok(pl) = serde_json::from_str::<Playlist>(&playlist_json.to_string()) else {
            return;
        };
        if pl.source == TrackSource::Local {
            let id = QString::from(&pl.id);
            self.play_playlist(&id, shuffle);
            return;
        }
        let cid = pl.id.strip_prefix("am_pl_").unwrap_or(&pl.id).to_string();
        let Access { dt, ut, sf, tx } = self.access();
        if dt.is_empty() {
            return;
        }
        self.set_status_message(QString::from(&say("Playing %1…", &[&pl.name])));
        runtime().spawn(async move {
            let client = AppleMusicClient::new();
            match client.fetch_playlist_detail(&dt, &ut, &sf, &cid).await {
                Ok((list, tracks)) if !tracks.is_empty() => {
                    let _ = tx.send(BgEvent::CatalogPlayReady { tracks, shuffle, from: list.name });
                }
                _ => {
                    let _ = tx.send(BgEvent::Status("No songs to play were found".into()));
                }
            }
        });
    }
}

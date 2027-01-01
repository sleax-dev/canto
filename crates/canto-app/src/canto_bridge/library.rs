//! The stored library: songs, playlists, favorites, pins and smart playlists.

use super::*;

impl qobject::CantoBackend {
    pub(super) fn cache_catalog_tracks(mut self: Pin<&mut Self>, new_tracks: &[Track]) {
        let mut rust = self.as_mut().rust_mut();
        for t in new_tracks {
            if !rust.catalog_tracks.iter().any(|e| e.id == t.id) {
                rust.catalog_tracks.push(t.clone());
            }
        }
        if rust.catalog_tracks.len() > 600 {
            let excess = rust.catalog_tracks.len() - 600;
            rust.catalog_tracks.drain(0..excess);
        }
    }

    pub(super) fn refresh_library_props(mut self: Pin<&mut Self>) {
        let (tracks_json, albums_json, playlists_json, local_cnt) = {
            let rust = self.rust();
            let albums = LibraryDb::build_albums(&rust.tracks);
            let lc = rust.tracks.iter().filter(|t| t.source == TrackSource::Local).count() as i32;
            (
                serde_json::to_string(&rust.tracks).unwrap_or_else(|_| "[]".into()),
                serde_json::to_string(&albums).unwrap_or_else(|_| "[]".into()),
                serde_json::to_string(&rust.playlists).unwrap_or_else(|_| "[]".into()),
                lc,
            )
        };
        self.as_mut().set_tracks_json(QString::from(&tracks_json));
        self.as_mut().set_albums_json(QString::from(&albums_json));
        self.as_mut().set_playlists_json(QString::from(&playlists_json));
        self.as_mut().set_local_track_count(local_cnt);
    }

    pub(super) fn find_track(&self, track_id: &str) -> Option<Track> {
        let rust = self.rust();
        rust.tracks.iter().chain(rust.catalog_tracks.iter()).find(|t| t.id == track_id).cloned()
    }

    pub fn add_catalog_to_library(mut self: Pin<&mut Self>, kind: &QString, catalog_id: &QString) {
        let k = kind.to_string();
        let cid = catalog_id.to_string().trim_start_matches("am_alb_").trim_start_matches("am_").to_string();
        let (dt, ut, signed, tx) = {
            let rust = self.rust();
            (
                rust.apple_session.developer_token.clone(),
                rust.apple_session.music_user_token.clone(),
                rust.apple_session.signed_in,
                rust.bg_tx.clone(),
            )
        };
        if !signed || ut.is_empty() {
            self.set_status_message(QString::from("Sign in with your Apple Account to add to your library"));
            return;
        }
        self.as_mut().set_status_message(QString::from("Adding to your Apple Music library…"));
        runtime().spawn(async move {
            let client = AppleMusicClient::new();
            match client.add_to_library(&dt, &ut, &k, &cid).await {
                Ok(_) => {
                    let _ = tx.send(BgEvent::Status("Added to your library".into()));
                    // Apple needs a moment before the library lists it
                    tokio::time::sleep(std::time::Duration::from_secs(4)).await;
                    load_library(&client, &dt, &ut, &tx, true).await;
                }
                Err(e) => {
                    let _ = tx.send({
                        tracing::warn!("add to library: {e}");
                        BgEvent::Status("Could not be added, try again".into())
                    });
                }
            }
        });
    }

    pub fn toggle_favorite(mut self: Pin<&mut Self>, track_id: &QString) {
        let id = track_id.to_string();
        let (row, apple_id, on) = {
            let mut guard = self.as_mut().rust_mut();
            let rust = &mut *guard;
            let shown =
                rust.tracks.iter().chain(&rust.catalog_tracks).chain(&rust.current_track).find(|t| t.id == id).cloned();
            let Some(mut shown) = shown else { return };
            // The stored row can carry Apple's other id for the same song
            let stored =
                rust.tracks.iter().find(|t| t.id == id || (shown.apple_id.is_some() && t.apple_id == shown.apple_id));
            match stored {
                Some(t) => (t.id.clone(), t.apple_id.clone(), !t.is_favorite),
                None => {
                    shown.is_favorite = false;
                    if let Some(db) = rust.db.as_mut() {
                        let _ = db.upsert_tracks(std::slice::from_ref(&shown));
                    }
                    let found = (shown.id.clone(), shown.apple_id.clone(), true);
                    rust.tracks.insert(0, shown);
                    found
                }
            }
        };
        self.as_mut().apply_favorite(&row, on);
        self.as_mut().set_status_message(QString::from(if on {
            "Added to favorites"
        } else {
            "Removed from favorites"
        }));

        let (dt, ut, tx) = {
            let r = self.rust();
            (r.apple_session.developer_token.clone(), r.apple_session.music_user_token.clone(), r.bg_tx.clone())
        };
        let Some(song) = apple_id.filter(|a| !a.is_empty() && a.bytes().all(|b| b.is_ascii_digit())) else { return };
        if dt.is_empty() || ut.is_empty() {
            return;
        }
        runtime().spawn(async move {
            if let Err(e) = AppleMusicClient::new().set_favorite(&dt, &ut, &song, on).await {
                tracing::warn!("favorite {song}: {e}");
                let _ = tx.send(BgEvent::FavoriteRejected { track_id: row, on: !on });
            }
        });
    }

    pub(super) fn apply_favorite(mut self: Pin<&mut Self>, row: &str, on: bool) {
        let current = {
            let mut guard = self.as_mut().rust_mut();
            let rust = &mut *guard;
            if let Some(db) = rust.db.as_ref() {
                let _ = db.set_favorite(row, on);
            }
            let apple = rust.tracks.iter().find(|t| t.id == row).and_then(|t| t.apple_id.clone());
            let same = |t: &Track| t.id == row || (apple.is_some() && t.apple_id == apple);
            for t in rust.tracks.iter_mut().chain(&mut rust.catalog_tracks).filter(|t| same(t)) {
                t.is_favorite = on;
            }
            rust.current_track.as_mut().filter(|t| same(t)).map(|t| {
                t.is_favorite = on;
                serde_json::to_string(t).unwrap_or_else(|_| "{}".into())
            })
        };
        if let Some(json) = current {
            self.as_mut().set_current_track_json(QString::from(&json));
        }
        self.refresh_library_props();
    }

    pub(super) fn store_playlist(mut self: Pin<&mut Self>, pl: Playlist) {
        {
            let mut rust = self.as_mut().rust_mut();
            if let Some(db) = rust.db.as_ref() {
                let _ = db.upsert_playlist(&pl);
            }
            rust.playlists.push(pl);
        }
        self.refresh_library_props();
    }

    pub(super) fn forget_playlist(mut self: Pin<&mut Self>, id: &str) {
        {
            let mut rust = self.as_mut().rust_mut();
            rust.playlists.retain(|p| p.id != id);
            if let Some(db) = rust.db.as_ref() {
                let _ = db.delete_playlist(id);
            }
        }
        self.refresh_library_props();
    }

    /// Signed in, the list is made at Apple and so appears on every device; otherwise here
    pub fn create_playlist(self: Pin<&mut Self>, name: &QString) {
        let clean = name.to_string().trim().to_string();
        if clean.is_empty() {
            return;
        }
        if let Some((dt, ut)) = self.apple_tokens() {
            let tx = self.rust().bg_tx.clone();
            runtime().spawn(async move {
                let _ = tx.send(match AppleMusicClient::new().create_playlist(&dt, &ut, &clean).await {
                    Ok(pl) => BgEvent::PlaylistCreated(pl),
                    Err(e) => {
                        tracing::warn!("create playlist: {e}");
                        BgEvent::Status("The playlist could not be created in Apple Music, try again".into())
                    }
                });
            });
            return;
        }
        let pl = Playlist {
            id: format!(
                "pl_{}",
                std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map(|d| d.as_millis()).unwrap_or(0)
            ),
            name: clean,
            description: String::new(),
            artwork_url: String::new(),
            track_ids: Vec::new(),
            palette: Vec::new(),
            is_smart: false,
            source: TrackSource::Local,
            can_edit: true,
        };
        self.store_playlist(pl);
    }

    pub fn add_to_playlist(mut self: Pin<&mut Self>, playlist_id: &QString, track_id: &QString) {
        let pid = playlist_id.to_string();
        let tid = track_id.to_string();
        let at_apple = self.rust().playlists.iter().any(|p| p.id == pid && p.source == TrackSource::AppleMusic);
        if at_apple {
            let song = self.as_ref().find_track(&tid).and_then(|t| t.apple_id).filter(|a| !a.is_empty());
            let (Some(song), Some((dt, ut))) = (song, self.apple_tokens()) else {
                self.set_status_message(QString::from("Local files cannot be added to an Apple Music playlist"));
                return;
            };
            let tx = self.rust().bg_tx.clone();
            runtime().spawn(async move {
                let list = pid.trim_start_matches("am_pl_");
                let msg = match AppleMusicClient::new().add_to_playlist(&dt, &ut, list, &song).await {
                    Ok(()) => "Added to the playlist",
                    Err(e) => {
                        tracing::warn!("add to playlist: {e}");
                        "Could not be added to the playlist, try again"
                    }
                };
                let _ = tx.send(BgEvent::Status(msg.into()));
            });
            return;
        }
        let found = self.as_ref().find_track(&tid);
        {
            let mut rust = self.as_mut().rust_mut();
            if let Some(t) = found {
                if !rust.tracks.iter().any(|x| x.id == t.id) {
                    if let Some(db) = rust.db.as_mut() {
                        let _ = db.upsert_tracks(std::slice::from_ref(&t));
                    }
                    rust.tracks.insert(0, t);
                }
            }
            if let Some(pl) = rust.playlists.iter_mut().find(|p| p.id == pid) {
                if !pl.track_ids.contains(&tid) {
                    pl.track_ids.push(tid);
                }
                let updated = pl.clone();
                if let Some(db) = rust.db.as_ref() {
                    let _ = db.upsert_playlist(&updated);
                }
            }
        }
        self.as_mut().refresh_library_props();
        self.set_status_message(QString::from("Added to the playlist"));
    }

    pub fn delete_playlist(mut self: Pin<&mut Self>, playlist_id: &QString) {
        let pid = playlist_id.to_string();
        let Some(pl) = self.rust().playlists.iter().find(|p| p.id == pid).cloned() else { return };
        if pl.source == TrackSource::Local {
            self.as_mut().forget_playlist(&pid);
            self.set_status_message(QString::from("Playlist deleted"));
            return;
        }
        let Some((dt, ut)) = self.apple_tokens() else { return };
        let tx = self.rust().bg_tx.clone();
        runtime().spawn(async move {
            let list = pid.trim_start_matches("am_pl_");
            let _ = tx.send(match AppleMusicClient::new().delete_playlist(&dt, &ut, list).await {
                Ok(()) => BgEvent::PlaylistDeleted(pid),
                Err(e) => {
                    tracing::warn!("delete playlist: {e}");
                    BgEvent::Status("The playlist could not be deleted, try again".into())
                }
            });
        });
    }

    pub fn scan_folder(self: Pin<&mut Self>, path: &QString) {
        let raw = path.to_string();
        let cleaned = raw.strip_prefix("file://").unwrap_or(&raw).to_string();
        let dir = PathBuf::from(&cleaned);
        if !dir.exists() {
            self.set_status_message(QString::from("Folder not found"));
            return;
        }
        let art_dir = {
            let rust = self.rust();
            if let Some(db) = rust.db.as_ref() {
                let _ = db.add_scan_folder(&dir);
                db.artwork_cache_dir()
            } else {
                PathBuf::from("/tmp/canto-art")
            }
        };
        let tx = self.rust().bg_tx.clone();
        self.set_status_message(QString::from(&say("Scanning %1…", &[&dir.to_string_lossy()])));
        std::thread::spawn(move || {
            let found = scan_music_directory(&dir, &art_dir);
            let n = found.len();
            let _ = tx.send(BgEvent::ScannedLocal(found, say("%1 songs added", &[&n.to_string()])));
        });
    }

    pub fn sync_apple_library(self: Pin<&mut Self>) {
        let Access { dt, ut, sf, tx } = self.access();
        if dt.is_empty() || ut.is_empty() {
            self.set_status_message(QString::from("Sign in with your Apple Account first"));
            return;
        }
        self.set_status_message(QString::from("Syncing your Apple Music library…"));
        runtime().spawn(async move {
            let client = AppleMusicClient::new();
            let resolved_sf = client.fetch_storefront(&dt, &ut).await.unwrap_or(sf);
            if let Ok((name, art)) = client.fetch_profile(&dt, &ut).await {
                let _ = tx.send(BgEvent::Profile(name, art));
            }
            load_library(&client, &dt, &ut, &tx, false).await;
            let recommendations = client.fetch_recommendations(&dt, &ut, &resolved_sf).await.unwrap_or_default();
            if let Ok(recent) = client.fetch_recent_played_tracks(&dt, &ut, &resolved_sf).await {
                let _ = tx.send(BgEvent::RecentPlayedReady(recent));
            }
            if let Ok(charts) = client.fetch_charts(&dt, &resolved_sf).await {
                let _ = tx.send(BgEvent::ChartsReady(charts));
            }
            let _ = tx.send(BgEvent::AppleSynced { storefront: resolved_sf, recommendations });
        });
    }

    pub fn refresh_apple_library(self: Pin<&mut Self>) {
        let (dt, ut, tx) = {
            let r = self.rust();
            (r.apple_session.developer_token.clone(), r.apple_session.music_user_token.clone(), r.bg_tx.clone())
        };
        if !dt.is_empty() && !ut.is_empty() {
            runtime().spawn(async move { load_library(&AppleMusicClient::new(), &dt, &ut, &tx, true).await });
        }
    }

    pub fn remove_scan_folder(mut self: Pin<&mut Self>, folder: &QString) {
        let folder = folder.to_string();
        let left = {
            let mut guard = self.as_mut().rust_mut();
            let rust = &mut *guard;
            let Some(db) = rust.db.as_ref() else { return };
            let left = db.remove_scan_folder(&folder).unwrap_or_default();
            if let Ok(all) = db.list_tracks() {
                rust.tracks = all;
            }
            left
        };
        self.as_mut().set_scan_folders_json(QString::from(&serde_json::to_string(&left).unwrap_or_default()));
        self.refresh_library_props();
    }

    pub fn toggle_pin(mut self: Pin<&mut Self>, pin_json: &QString) {
        let Ok(item) = serde_json::from_str::<PinnedItem>(&pin_json.to_string()) else {
            return;
        };
        let (status_msg, pins_str) = {
            let mut rust = self.as_mut().rust_mut();
            let msg = if let Some(pos) = rust.pins.iter().position(|p| p.id == item.id) {
                rust.pins.remove(pos);
                say("Unpinned: %1", &[&item.title])
            } else {
                rust.pins.insert(0, item.clone());
                rust.pins.truncate(6);
                say("Pinned: %1", &[&item.title])
            };
            if let Some(db) = rust.db.as_ref() {
                let _ = db.save_pins(&rust.pins);
            }
            let s = serde_json::to_string(&rust.pins).unwrap_or_else(|_| "[]".into());
            (msg, s)
        };
        self.as_mut().set_pins_json(QString::from(&pins_str));
        self.set_status_message(QString::from(&status_msg));
    }

    pub fn remove_pin(mut self: Pin<&mut Self>, pin_id: &QString) {
        let pid = pin_id.to_string();
        let pins_str = {
            let mut rust = self.as_mut().rust_mut();
            rust.pins.retain(|p| p.id != pid);
            if let Some(db) = rust.db.as_ref() {
                let _ = db.save_pins(&rust.pins);
            }
            serde_json::to_string(&rust.pins).unwrap_or_else(|_| "[]".into())
        };
        self.as_mut().set_pins_json(QString::from(&pins_str));
    }

    pub fn open_smart_playlist(mut self: Pin<&mut Self>, smart_id: &QString) {
        let sid = smart_id.to_string();
        let detail_json = {
            let rust = self.rust();
            let Some(sp) = rust.smart_playlists.iter().find(|s| s.id == sid) else {
                return;
            };
            // Combine local library + cached catalog tracks without duplicates
            let mut pool = rust.tracks.clone();
            for ct in &rust.catalog_tracks {
                if !pool.iter().any(|e| e.id == ct.id) {
                    pool.push(ct.clone());
                }
            }
            let matched = sp.evaluate(&pool);
            let art = matched.first().map(|t| t.artwork_url.clone()).unwrap_or_default();
            let pl = Playlist {
                id: sp.id.clone(),
                name: sp.name.clone(),
                description: String::new(),
                artwork_url: art,
                track_ids: matched.iter().map(|t| t.id.clone()).collect(),
                palette: Vec::new(),
                is_smart: true,
                source: TrackSource::Local,
                can_edit: false,
            };
            serde_json::to_string(&serde_json::json!({
                "loading": false,
                "playlist": pl,
                "tracks": matched,
            }))
            .unwrap_or_else(|_| "{}".into())
        };
        self.as_mut().set_active_playlist_detail_json(QString::from(&detail_json));
    }

    pub fn save_smart_playlist(mut self: Pin<&mut Self>, smart_json: &QString) {
        let Ok(mut sp) = serde_json::from_str::<SmartPlaylist>(&smart_json.to_string()) else {
            return;
        };
        if sp.name.trim().is_empty() {
            return;
        }
        if sp.id.trim().is_empty() {
            let ts =
                std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map(|d| d.as_millis()).unwrap_or(0);
            sp.id = format!("smart_{ts}");
        }
        if sp.accent_color.trim().is_empty() {
            sp.accent_color = "#FA2D48".into();
        }
        let name = sp.name.clone();
        let json_str = {
            let mut rust = self.as_mut().rust_mut();
            if let Some(pos) = rust.smart_playlists.iter().position(|e| e.id == sp.id) {
                rust.smart_playlists[pos] = sp;
            } else {
                rust.smart_playlists.push(sp);
            }
            if let Some(db) = rust.db.as_ref() {
                let _ = db.save_smart_playlists(&rust.smart_playlists);
            }
            serde_json::to_string(&rust.smart_playlists).unwrap_or_else(|_| "[]".into())
        };
        self.as_mut().set_smart_playlists_json(QString::from(&json_str));
        self.set_status_message(QString::from(&say("Smart playlist saved: %1", &[&name])));
    }

    pub fn delete_smart_playlist(mut self: Pin<&mut Self>, smart_id: &QString) {
        let sid = smart_id.to_string();
        let json_str = {
            let mut rust = self.as_mut().rust_mut();
            rust.smart_playlists.retain(|s| s.id != sid);
            if let Some(db) = rust.db.as_ref() {
                let _ = db.save_smart_playlists(&rust.smart_playlists);
            }
            serde_json::to_string(&rust.smart_playlists).unwrap_or_else(|_| "[]".into())
        };
        self.as_mut().set_smart_playlists_json(QString::from(&json_str));
        self.set_status_message(QString::from("Smart playlist deleted"));
    }

    pub fn update_track_metadata(mut self: Pin<&mut Self>, patch_json: &QString) {
        let Ok(patch) = serde_json::from_str::<TrackMetadataPatch>(&patch_json.to_string()) else {
            return;
        };
        // Open album / playlist pages hold their own snapshot of the rows
        let album_page = patch_detail_rows(&self.active_album_detail_json().to_string(), &patch);
        self.as_mut().set_active_album_detail_json(QString::from(&album_page));
        let list_page = patch_detail_rows(&self.active_playlist_detail_json().to_string(), &patch);
        self.as_mut().set_active_playlist_detail_json(QString::from(&list_page));
        let (file_path_opt, updated_cur_json) = {
            let mut rust = self.as_mut().rust_mut();
            if let Some(db) = rust.db.as_ref() {
                let _ = db.update_track_metadata(&patch);
            }
            let mut fp = None;
            let apply_patch = |t: &mut Track| {
                if !patch.title.trim().is_empty() {
                    t.title = patch.title.trim().to_string();
                }
                if !patch.artist.trim().is_empty() {
                    t.artist = patch.artist.trim().to_string();
                }
                if !patch.album.trim().is_empty() {
                    t.album = patch.album.trim().to_string();
                }
                t.genre = patch.genre.trim().to_string();
                if patch.year > 0 {
                    t.year = patch.year;
                }
            };
            if let Some(t) = rust.tracks.iter_mut().find(|x| x.id == patch.track_id) {
                apply_patch(t);
                fp = t.file_path.clone();
            }
            if let Some(t) = rust.catalog_tracks.iter_mut().find(|x| x.id == patch.track_id) {
                apply_patch(t);
                if fp.is_none() {
                    fp = t.file_path.clone();
                }
            }
            let mut cur_s = None;
            if let Some(cur) = rust.current_track.as_mut() {
                if cur.id == patch.track_id {
                    if !patch.title.trim().is_empty() {
                        cur.title = patch.title.trim().to_string();
                    }
                    if !patch.artist.trim().is_empty() {
                        cur.artist = patch.artist.trim().to_string();
                    }
                    if !patch.album.trim().is_empty() {
                        cur.album = patch.album.trim().to_string();
                    }
                    cur.genre = patch.genre.trim().to_string();
                    if patch.year > 0 {
                        cur.year = patch.year;
                    }
                    cur_s = serde_json::to_string(cur).ok();
                }
            }
            (fp, cur_s)
        };

        if let Some(cur_s) = updated_cur_json {
            self.as_mut().set_current_track_json(QString::from(&cur_s));
        }
        self.as_mut().refresh_library_props();

        if let Some(fp) = file_path_opt {
            match write_track_tags(&fp, &patch.title, &patch.artist, &patch.album, &patch.genre, patch.year) {
                Ok(()) => self.set_status_message(QString::from("Song info and file tags updated")),
                Err(e) => {
                    tracing::warn!("file tags: {e}");
                    self.set_status_message(QString::from("Song info updated, but the file could not be changed"));
                }
            }
        } else {
            self.set_status_message(QString::from("Song info updated"));
        }
    }
}

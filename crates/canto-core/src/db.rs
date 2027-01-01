use std::collections::{HashMap, HashSet};
use std::path::{Path, PathBuf};

use anyhow::Result;
use directories::ProjectDirs;
use rusqlite::{params, Connection};

use crate::models::{
    default_smart_playlists, Album, AppSettings, AppleSession, EqState, PinnedItem, PlayerPrefs, Playlist,
    SmartPlaylist, Track, TrackMetadataPatch, TrackSource,
};

pub struct LibraryDb {
    conn: Connection,
    cache_dir: PathBuf,
}

impl LibraryDb {
    pub fn open_default() -> Result<Self> {
        // CANTO_HOME keeps a trial apart from the real library on every system
        let (data_dir, cache_dir) = match std::env::var_os("CANTO_HOME").map(PathBuf::from) {
            Some(home) => (home.join("data"), home.join("cache")),
            None => {
                let dirs = ProjectDirs::from("com", "sleax", "canto")
                    .ok_or_else(|| anyhow::anyhow!("Cannot find the folders for data and cache"))?;
                (dirs.data_dir().to_path_buf(), dirs.cache_dir().to_path_buf())
            }
        };
        std::fs::create_dir_all(&data_dir)?;
        std::fs::create_dir_all(cache_dir.join("artwork"))?;

        let db_path = data_dir.join("canto.db");
        let conn = Connection::open(db_path)?;
        let db = Self { conn, cache_dir };
        db.init_schema()?;
        Ok(db)
    }

    pub fn artwork_cache_dir(&self) -> PathBuf {
        self.cache_dir.join("artwork")
    }

    fn init_schema(&self) -> Result<()> {
        self.conn.execute_batch(
            r##"
            PRAGMA journal_mode = WAL;
            CREATE TABLE IF NOT EXISTS tracks (
                id TEXT PRIMARY KEY,
                title TEXT NOT NULL,
                artist TEXT NOT NULL,
                album TEXT NOT NULL,
                album_id TEXT NOT NULL,
                track_number INTEGER NOT NULL DEFAULT 0,
                disc_number INTEGER NOT NULL DEFAULT 1,
                duration_ms INTEGER NOT NULL DEFAULT 0,
                year INTEGER NOT NULL DEFAULT 0,
                genre TEXT NOT NULL DEFAULT '',
                artwork_url TEXT NOT NULL DEFAULT '',
                source TEXT NOT NULL,
                file_path TEXT,
                apple_id TEXT,
                quality_badge TEXT NOT NULL DEFAULT '',
                is_lossless INTEGER NOT NULL DEFAULT 0,
                is_hi_res INTEGER NOT NULL DEFAULT 0,
                is_explicit INTEGER NOT NULL DEFAULT 0,
                is_favorite INTEGER NOT NULL DEFAULT 0,
                palette_json TEXT NOT NULL DEFAULT '["#8C1D35","#2B1824","#D93855","#141118"]',
                added_at INTEGER NOT NULL DEFAULT (strftime('%s','now'))
            );

            CREATE TABLE IF NOT EXISTS playlists (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                description TEXT NOT NULL DEFAULT '',
                artwork_url TEXT NOT NULL DEFAULT '',
                track_ids_json TEXT NOT NULL DEFAULT '[]',
                is_smart INTEGER NOT NULL DEFAULT 0,
                source TEXT NOT NULL DEFAULT 'local'
            );

            CREATE TABLE IF NOT EXISTS kv (
                key TEXT PRIMARY KEY,
                value TEXT NOT NULL
            );

            CREATE TABLE IF NOT EXISTS pages (
                key TEXT PRIMARY KEY,
                json TEXT NOT NULL,
                used_at INTEGER NOT NULL
            );

            -- What was listened to on this computer, for the listening summary
            CREATE TABLE IF NOT EXISTS plays (
                id INTEGER PRIMARY KEY,
                at INTEGER NOT NULL,
                ms INTEGER NOT NULL,
                title TEXT NOT NULL,
                artist TEXT NOT NULL,
                album TEXT NOT NULL,
                track_json TEXT NOT NULL
            );
            CREATE INDEX IF NOT EXISTS plays_at ON plays (at);
            "##,
        )?;
        // Databases made before this column existed; fails harmlessly when it is there
        let _ = self.conn.execute("ALTER TABLE playlists ADD COLUMN can_edit INTEGER NOT NULL DEFAULT 0", []);
        Ok(())
    }

    pub fn upsert_tracks(&mut self, tracks: &[Track]) -> Result<usize> {
        let tx = self.conn.transaction()?;
        let mut count = 0usize;
        {
            let mut stmt = tx.prepare(
                r#"
                INSERT INTO tracks (
                    id, title, artist, album, album_id, track_number, disc_number,
                    duration_ms, year, genre, artwork_url, source, file_path, apple_id,
                    quality_badge, is_lossless, is_hi_res, is_explicit, is_favorite, palette_json
                ) VALUES (?1,?2,?3,?4,?5,?6,?7,?8,?9,?10,?11,?12,?13,?14,?15,?16,?17,?18,?19,?20)
                ON CONFLICT(id) DO UPDATE SET
                    title=excluded.title,
                    artist=excluded.artist,
                    album=excluded.album,
                    album_id=excluded.album_id,
                    track_number=excluded.track_number,
                    disc_number=excluded.disc_number,
                    duration_ms=excluded.duration_ms,
                    year=excluded.year,
                    genre=excluded.genre,
                    artwork_url=excluded.artwork_url,
                    file_path=excluded.file_path,
                    apple_id=excluded.apple_id,
                    quality_badge=excluded.quality_badge,
                    is_lossless=excluded.is_lossless,
                    is_hi_res=excluded.is_hi_res,
                    is_explicit=excluded.is_explicit,
                    palette_json=excluded.palette_json
                "#,
            )?;
            for t in tracks {
                let source_str = match t.source {
                    TrackSource::Local => "local",
                    TrackSource::AppleMusic => "apple_music",
                };
                let palette_json = serde_json::to_string(&t.palette)?;
                stmt.execute(params![
                    t.id,
                    t.title,
                    t.artist,
                    t.album,
                    t.album_id,
                    t.track_number,
                    t.disc_number,
                    t.duration_ms as i64,
                    t.year,
                    t.genre,
                    t.artwork_url,
                    source_str,
                    t.file_path,
                    t.apple_id,
                    t.quality_badge,
                    t.is_lossless as i32,
                    t.is_hi_res as i32,
                    t.is_explicit as i32,
                    t.is_favorite as i32,
                    palette_json,
                ])?;
                count += 1;
            }
        }
        tx.commit()?;
        Ok(count)
    }

    pub fn list_tracks(&self) -> Result<Vec<Track>> {
        let mut stmt = self.conn.prepare(
            r#"
            SELECT id, title, artist, album, album_id, track_number, disc_number,
                   duration_ms, year, genre, artwork_url, source, file_path, apple_id,
                   quality_badge, is_lossless, is_hi_res, is_explicit, is_favorite, palette_json
            FROM tracks
            ORDER BY added_at DESC, album ASC, disc_number ASC, track_number ASC, title ASC
            "#,
        )?;
        let rows = stmt.query_map([], |row| {
            let source_raw: String = row.get(11)?;
            let source = if source_raw == "apple_music" { TrackSource::AppleMusic } else { TrackSource::Local };
            let palette_json: String = row.get(19)?;
            let palette: [String; 4] = serde_json::from_str(&palette_json)
                .unwrap_or_else(|_| ["#8C1D35".into(), "#2B1824".into(), "#D93855".into(), "#141118".into()]);
            Ok(Track {
                id: row.get(0)?,
                title: row.get(1)?,
                artist: row.get(2)?,
                album: row.get(3)?,
                album_id: row.get(4)?,
                track_number: row.get::<_, i64>(5)? as u32,
                disc_number: row.get::<_, i64>(6)? as u32,
                duration_ms: row.get::<_, i64>(7)? as u64,
                year: row.get::<_, i64>(8)? as u32,
                genre: row.get(9)?,
                artwork_url: row.get(10)?,
                source,
                file_path: row.get(12)?,
                apple_id: row.get(13)?,
                preview_url: None,
                artist_id: None,
                quality_badge: row.get(14)?,
                is_lossless: row.get::<_, i32>(15)? != 0,
                is_hi_res: row.get::<_, i32>(16)? != 0,
                is_atmos: false,
                is_explicit: row.get::<_, i32>(17)? != 0,
                is_favorite: row.get::<_, i32>(18)? != 0,
                palette,
                queued: String::new(),
            })
        })?;
        let mut out = Vec::new();
        for r in rows {
            out.push(r?);
        }
        Ok(out)
    }

    pub fn build_albums(tracks: &[Track]) -> Vec<Album> {
        let mut map: HashMap<String, Album> = HashMap::new();
        let mut order: Vec<String> = Vec::new();
        for t in tracks {
            if let Some(a) = map.get_mut(&t.album_id) {
                a.track_count += 1;
                if a.artwork_url.is_empty() && !t.artwork_url.is_empty() {
                    a.artwork_url = t.artwork_url.clone();
                }
                if t.is_hi_res {
                    a.is_hi_res = true;
                    a.quality_badge = t.quality_badge.clone();
                }
            } else {
                order.push(t.album_id.clone());
                map.insert(
                    t.album_id.clone(),
                    Album {
                        id: t.album_id.clone(),
                        title: t.album.clone(),
                        artist: t.artist.clone(),
                        year: t.year,
                        genre: t.genre.clone(),
                        artwork_url: t.artwork_url.clone(),
                        track_count: 1,
                        quality_badge: t.quality_badge.clone(),
                        is_lossless: t.is_lossless,
                        is_hi_res: t.is_hi_res,
                        is_atmos: t.is_atmos,
                        source: t.source.clone(),
                        editorial_note: String::new(),
                        record_label: String::new(),
                        catalog_id: None,
                        artist_id: t.artist_id.clone(),
                        palette: t.palette.clone(),
                    },
                );
            }
        }
        order.into_iter().filter_map(|id| map.remove(&id)).collect()
    }

    pub fn set_favorite(&self, track_id: &str, on: bool) -> Result<()> {
        self.conn.execute("UPDATE tracks SET is_favorite = ?1 WHERE id = ?2", params![on as i32, track_id])?;
        Ok(())
    }

    /// Store songs from the Apple library, newest first. The same song has one id there and another
    /// in the catalog, so a song that is already stored keeps its row. Returns the row ids in order.
    fn upsert_apple_tracks(&mut self, tracks: &[Track]) -> Result<Vec<String>> {
        let mut known: HashMap<String, String> = {
            let mut stmt = self
                .conn
                .prepare("SELECT apple_id, id FROM tracks WHERE apple_id IS NOT NULL AND source = 'apple_music'")?;
            let rows = stmt.query_map([], |r| Ok((r.get(0)?, r.get(1)?)))?;
            rows.collect::<rusqlite::Result<_>>()?
        };
        let mut rows = tracks.to_vec();
        let mut added = Vec::new();
        for t in &mut rows {
            if let Some(apple) = t.apple_id.clone() {
                t.id = known
                    .entry(apple)
                    .or_insert_with(|| {
                        added.push(t.id.clone());
                        t.id.clone()
                    })
                    .clone();
            }
        }
        self.upsert_tracks(&rows)?;
        // Lists are shown by added_at, so Apple's order is kept there
        for (i, id) in added.iter().enumerate() {
            self.conn.execute("UPDATE tracks SET added_at = added_at - ?1 WHERE id = ?2", params![i as i64, id])?;
        }
        Ok(rows.into_iter().map(|t| t.id).collect())
    }

    fn seen_at_apple(&self, key: &str) -> Vec<String> {
        self.get_kv(key).and_then(|s| serde_json::from_str(&s).ok()).unwrap_or_default()
    }

    /// Make the stored library match Apple's. Songs and stars made only on this computer stay:
    /// something is removed only if Apple had it at the last sync and no longer does.
    /// None means Apple could not be read.
    pub fn sync_apple_library(&mut self, songs: Option<&[Track]>, favorites: Option<&[Track]>) -> Result<()> {
        let song_ids = songs.map(|s| self.upsert_apple_tracks(s)).transpose()?;
        let star_ids = favorites.map(|f| self.upsert_apple_tracks(f)).transpose()?;
        if let Some(now) = &star_ids {
            let now_set: HashSet<&String> = now.iter().collect();
            for id in self.seen_at_apple("apple_favorites").iter().filter(|id| !now_set.contains(id)) {
                self.set_favorite(id, false)?;
            }
            for id in now {
                self.set_favorite(id, true)?;
            }
            self.set_kv("apple_favorites", &serde_json::to_string(now)?)?;
        }
        if let (Some(songs), Some(stars)) = (song_ids, star_ids) {
            let now: HashSet<String> = songs.into_iter().chain(stars).collect();
            for id in self.seen_at_apple("apple_library").iter().filter(|id| !now.contains(*id)) {
                // Still starred here, or in a list kept on this computer: not ours to remove
                self.conn.execute(
                    "DELETE FROM tracks WHERE id = ?1 AND is_favorite = 0 AND NOT EXISTS (
                        SELECT 1 FROM playlists WHERE source = 'local' AND instr(track_ids_json, '\"' || ?1 || '\"') > 0)",
                    params![id],
                )?;
            }
            self.set_kv("apple_library", &serde_json::to_string(&now)?)?;
        }
        Ok(())
    }

    /// A song counts once it was heard long enough; returns the row that `add_listened` extends
    pub fn add_play(&self, track: &Track, at: i64, ms: i64) -> Result<i64> {
        let json = serde_json::to_string(track)?;
        self.conn.execute(
            "INSERT INTO plays (at, ms, title, artist, album, track_json) VALUES (?1, ?2, ?3, ?4, ?5, ?6)",
            params![at, ms, track.title, track.artist, track.album, json],
        )?;
        Ok(self.conn.last_insert_rowid())
    }

    pub fn add_listened(&self, play: i64, ms: i64) -> Result<()> {
        self.conn.execute("UPDATE plays SET ms = ms + ?2 WHERE id = ?1", params![play, ms])?;
        Ok(())
    }

    pub fn forget_plays(&self) -> Result<()> {
        self.conn.execute("DELETE FROM plays", [])?;
        Ok(())
    }

    /// The listening summary of a month ("2027-01"), a year ("2027") or of everything ("")
    pub fn listening(&self, period: &str) -> Result<serde_json::Value> {
        struct Row {
            day: String,
            ms: i64,
            title: String,
            artist: String,
            album: String,
            json: String,
        }
        let mut stmt = self.conn.prepare(
            "SELECT strftime('%Y-%m-%d', at, 'unixepoch', 'localtime') AS day, ms, title, artist, album, track_json
             FROM plays WHERE substr(day, 1, length(?1)) = ?1 ORDER BY at DESC",
        )?;
        let rows: Vec<Row> = stmt
            .query_map(params![period], |r| {
                Ok(Row {
                    day: r.get(0)?,
                    ms: r.get(1)?,
                    title: r.get(2)?,
                    artist: r.get(3)?,
                    album: r.get(4)?,
                    json: r.get(5)?,
                })
            })?
            .collect::<rusqlite::Result<_>>()?;

        // Most listened first; the newest row of a group stands for it
        let top = |key: &dyn Fn(&Row) -> String, take: usize| {
            let mut groups: HashMap<String, (usize, i64, i64)> = HashMap::new();
            for (i, r) in rows.iter().enumerate() {
                let g = groups.entry(key(r).to_lowercase()).or_insert((i, 0, 0));
                g.1 += 1;
                g.2 += r.ms;
            }
            let count = groups.len();
            let mut list: Vec<_> = groups.into_values().collect();
            list.sort_by_key(|(first, plays, ms)| (std::cmp::Reverse((*ms, *plays)), *first));
            let out: Vec<serde_json::Value> = list
                .into_iter()
                .take(take)
                .filter_map(|(first, plays, ms)| {
                    let track: serde_json::Value = serde_json::from_str(&rows[first].json).ok()?;
                    Some(serde_json::json!({ "track": track, "plays": plays, "minutes": ms / 60_000 }))
                })
                .collect();
            (count, out)
        };
        let (songs, top_songs) = top(&|r| format!("{}|{}", r.title, r.artist), 25);
        let (artists, top_artists) = top(&|r| r.artist.clone(), 12);
        let (albums, top_albums) = top(&|r| format!("{}|{}", r.album, r.artist), 12);

        // Days of a month, months of a year, years of everything
        let width = [4, 7, 10][(period.len() + 1) / 4];
        let mut bars: std::collections::BTreeMap<&str, i64> = Default::default();
        for r in &rows {
            *bars.entry(&r.day[..width]).or_default() += r.ms;
        }
        let bars: Vec<_> =
            bars.into_iter().map(|(at, ms)| serde_json::json!({ "at": at, "minutes": ms / 60_000 })).collect();
        Ok(serde_json::json!({
            "period": period,
            "minutes": rows.iter().map(|r| r.ms).sum::<i64>() / 60_000,
            "plays": rows.len(),
            "songs": songs, "artists": artists, "albums": albums,
            "streak": self.listening_streak()?,
            "bars": bars,
            "topSongs": top_songs, "topArtists": top_artists, "topAlbums": top_albums,
        }))
    }

    /// Days in a row with music, up to today or yesterday
    fn listening_streak(&self) -> Result<i64> {
        let mut stmt = self.conn.prepare(
            "SELECT DISTINCT CAST(julianday('now', 'localtime', 'start of day')
                 - julianday(at, 'unixepoch', 'localtime', 'start of day') AS INTEGER) AS ago
             FROM plays ORDER BY ago",
        )?;
        let days: Vec<i64> = stmt.query_map([], |r| r.get(0))?.collect::<rusqlite::Result<_>>()?;
        let first = days.first().copied().unwrap_or(2);
        if first > 1 {
            return Ok(0);
        }
        Ok(days.iter().zip(first..).take_while(|(day, want)| *day == want).count() as i64)
    }

    pub fn delete_tracks(&self, ids: &[String]) -> Result<()> {
        ids.iter().try_for_each(|id| self.conn.execute("DELETE FROM tracks WHERE id = ?1", params![id]).map(|_| ()))?;
        Ok(())
    }

    /// Replace the stored Apple playlists, so ones deleted at Apple disappear here too
    pub fn replace_apple_playlists(&self, playlists: &[Playlist]) -> Result<()> {
        self.conn.execute("DELETE FROM playlists WHERE source = 'apple_music'", [])?;
        playlists.iter().try_for_each(|p| self.upsert_playlist(p))
    }

    pub fn list_playlists(&self) -> Result<Vec<Playlist>> {
        let mut stmt = self.conn.prepare(
            "SELECT id, name, description, artwork_url, track_ids_json, is_smart, source, can_edit FROM playlists ORDER BY name ASC",
        )?;
        let rows = stmt.query_map([], |r| {
            let ids_json: String = r.get(4)?;
            let src: String = r.get(6)?;
            Ok(Playlist {
                id: r.get(0)?,
                name: r.get(1)?,
                description: r.get(2)?,
                artwork_url: r.get(3)?,
                track_ids: serde_json::from_str(&ids_json).unwrap_or_default(),
                is_smart: r.get::<_, i32>(5)? != 0,
                source: if src == "apple_music" { TrackSource::AppleMusic } else { TrackSource::Local },
                palette: Vec::new(),
                can_edit: r.get::<_, i32>(7)? != 0,
            })
        })?;
        let mut out = Vec::new();
        for r in rows {
            out.push(r?);
        }
        Ok(out)
    }

    pub fn upsert_playlist(&self, playlist: &Playlist) -> Result<()> {
        let src = match playlist.source {
            TrackSource::Local => "local",
            TrackSource::AppleMusic => "apple_music",
        };
        self.conn.execute(
            r#"
            INSERT INTO playlists (id, name, description, artwork_url, track_ids_json, is_smart, source, can_edit)
            VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8)
            ON CONFLICT(id) DO UPDATE SET
                name=excluded.name,
                description=excluded.description,
                artwork_url=excluded.artwork_url,
                track_ids_json=excluded.track_ids_json,
                can_edit=excluded.can_edit
            "#,
            params![
                playlist.id,
                playlist.name,
                playlist.description,
                playlist.artwork_url,
                serde_json::to_string(&playlist.track_ids)?,
                playlist.is_smart as i32,
                src,
                playlist.can_edit as i32,
            ],
        )?;
        Ok(())
    }

    pub fn get_kv(&self, key: &str) -> Option<String> {
        self.conn.query_row("SELECT value FROM kv WHERE key = ?1", params![key], |r| r.get(0)).ok()
    }

    pub fn set_kv(&self, key: &str, value: &str) -> Result<()> {
        self.conn.execute(
            "INSERT INTO kv (key, value) VALUES (?1, ?2) ON CONFLICT(key) DO UPDATE SET value=excluded.value",
            params![key, value],
        )?;
        Ok(())
    }

    /// A new file name each time, so the interface does not show the old picture from its cache
    pub fn new_profile_photo_path(&self) -> Option<PathBuf> {
        let now = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).ok()?.as_millis();
        Some(Path::new(self.conn.path()?).parent()?.join(format!("profile-{now}.png")))
    }

    /// Removes a picture made by `new_profile_photo_path`, and nothing outside this library's folder:
    /// a copied database still names the files of the original.
    pub fn remove_profile_photo(&self, photo: &Path) {
        let ours = self.conn.path().and_then(|p| Path::new(p).parent()) == photo.parent()
            && photo.file_name().is_some_and(|n| n.to_string_lossy().starts_with("profile-"));
        if ours {
            let _ = std::fs::remove_file(photo);
        }
    }

    /// A page as it was shown last, so it opens at once while the current version is fetched
    pub fn cached_page(&self, key: &str) -> Option<String> {
        self.conn.query_row("SELECT json FROM pages WHERE key = ?1", params![key], |r| r.get(0)).ok()
    }

    pub fn cache_page(&self, key: &str, json: &str) -> Result<()> {
        self.conn.execute(
            "INSERT INTO pages (key, json, used_at) VALUES (?1, ?2, strftime('%s','now'))
             ON CONFLICT(key) DO UPDATE SET json = excluded.json, used_at = excluded.used_at",
            params![key, json],
        )?;
        self.conn.execute(
            "DELETE FROM pages WHERE key NOT IN (SELECT key FROM pages ORDER BY used_at DESC LIMIT 150)",
            [],
        )?;
        Ok(())
    }

    /// Pages belong to the account they were loaded for
    pub fn forget_pages(&self) -> Result<()> {
        self.conn.execute("DELETE FROM pages", [])?;
        Ok(())
    }

    pub fn load_apple_session(&self) -> AppleSession {
        self.get_kv("apple_session").and_then(|s| serde_json::from_str(&s).ok()).unwrap_or_default()
    }

    pub fn save_apple_session(&self, session: &AppleSession) -> Result<()> {
        self.set_kv("apple_session", &serde_json::to_string(session)?)
    }

    pub fn load_eq(&self) -> EqState {
        self.get_kv("eq_state").and_then(|s| serde_json::from_str(&s).ok()).unwrap_or_default()
    }

    pub fn save_eq(&self, eq: &EqState) -> Result<()> {
        self.set_kv("eq_state", &serde_json::to_string(eq)?)
    }

    pub fn load_scan_folders(&self) -> Vec<String> {
        self.get_kv("scan_folders").and_then(|s| serde_json::from_str(&s).ok()).unwrap_or_default()
    }

    pub fn add_scan_folder(&self, folder: &Path) -> Result<Vec<String>> {
        let mut folders = self.load_scan_folders();
        let f = folder.to_string_lossy().to_string();
        if !folders.contains(&f) {
            folders.push(f);
            self.set_kv("scan_folders", &serde_json::to_string(&folders)?)?;
        }
        Ok(folders)
    }

    /// Forget a folder and the songs in it; the files stay. Returns the folders left.
    pub fn remove_scan_folder(&self, folder: &str) -> Result<Vec<String>> {
        let mut folders = self.load_scan_folders();
        folders.retain(|f| f != folder);
        self.set_kv("scan_folders", &serde_json::to_string(&folders)?)?;
        let inside = format!("{}/", folder.trim_end_matches('/'));
        self.conn.execute(
            "DELETE FROM tracks WHERE source = 'local' AND substr(file_path, 1, length(?1)) = ?1",
            params![inside],
        )?;
        Ok(folders)
    }

    pub fn load_pins(&self) -> Vec<PinnedItem> {
        self.get_kv("music_pins").and_then(|s| serde_json::from_str(&s).ok()).unwrap_or_default()
    }

    pub fn save_pins(&self, pins: &[PinnedItem]) -> Result<()> {
        self.set_kv("music_pins", &serde_json::to_string(pins)?)
    }

    pub fn load_smart_playlists(&self) -> Vec<SmartPlaylist> {
        self.get_kv("smart_playlists")
            .and_then(|s| serde_json::from_str(&s).ok())
            .unwrap_or_else(default_smart_playlists)
    }

    pub fn save_smart_playlists(&self, lists: &[SmartPlaylist]) -> Result<()> {
        self.set_kv("smart_playlists", &serde_json::to_string(lists)?)
    }

    pub fn load_settings(&self) -> AppSettings {
        self.get_kv("app_settings").and_then(|s| serde_json::from_str(&s).ok()).unwrap_or_default()
    }

    pub fn save_settings(&self, settings: &AppSettings) -> Result<()> {
        self.set_kv("app_settings", &serde_json::to_string(settings)?)
    }

    pub fn load_player_prefs(&self) -> PlayerPrefs {
        self.get_kv("player_prefs").and_then(|s| serde_json::from_str(&s).ok()).unwrap_or_default()
    }

    pub fn save_player_prefs(&self, prefs: &PlayerPrefs) -> Result<()> {
        self.set_kv("player_prefs", &serde_json::to_string(prefs)?)
    }

    pub fn delete_playlist(&self, id: &str) -> Result<()> {
        self.conn.execute("DELETE FROM playlists WHERE id = ?1", params![id])?;
        Ok(())
    }

    pub fn load_last_track(&self) -> Option<Track> {
        self.get_kv("last_played_track").and_then(|s| serde_json::from_str(&s).ok())
    }

    pub fn save_last_track(&self, track: &Track) -> Result<()> {
        self.set_kv("last_played_track", &serde_json::to_string(track)?)
    }

    pub fn update_track_metadata(&self, patch: &TrackMetadataPatch) -> Result<()> {
        self.conn.execute(
            "UPDATE tracks SET title = ?1, artist = ?2, album = ?3, genre = ?4, year = ?5 WHERE id = ?6",
            params![
                patch.title.trim(),
                patch.artist.trim(),
                patch.album.trim(),
                patch.genre.trim(),
                patch.year,
                patch.track_id,
            ],
        )?;
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn song(id: &str, apple: &str) -> Track {
        serde_json::from_value(serde_json::json!({
            "id": id, "title": id, "artist": "a", "album": "b", "albumId": "c", "trackNumber": 1,
            "discNumber": 1, "durationMs": 1, "year": 2027, "genre": "", "artworkUrl": "",
            "source": "apple_music", "filePath": null, "appleId": apple, "previewUrl": null,
            "artistId": null, "qualityBadge": "", "isLossless": false, "isHiRes": false,
            "isAtmos": false, "isExplicit": false, "isFavorite": false,
            "palette": ["#000000", "#000000", "#000000", "#000000"]
        }))
        .unwrap()
    }

    #[test]
    fn listening_summary_counts_what_was_heard() {
        let db = LibraryDb { conn: Connection::open_in_memory().unwrap(), cache_dir: PathBuf::new() };
        db.init_schema().unwrap();
        let now = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_secs() as i64;
        let (mut a, mut b) = (song("am_1", "1"), song("am_2", "2"));
        (a.title, a.artist) = ("A".into(), "X".into());
        (b.title, b.artist) = ("B".into(), "Y".into());
        let play = db.add_play(&a, now, 60_000).unwrap();
        db.add_listened(play, 120_000).unwrap();
        db.add_play(&b, now - 86_400, 60_000).unwrap();
        db.add_play(&b, now - 86_400, 60_000).unwrap();
        db.add_play(&b, now - 3 * 86_400, 30_000).unwrap();
        let all = db.listening("").unwrap();
        assert_eq!(
            (all["minutes"].as_i64(), all["plays"].as_i64(), all["songs"].as_i64()),
            (Some(5), Some(4), Some(2))
        );
        assert_eq!(all["topSongs"][0]["track"]["title"], "A", "three minutes beat two and a half");
        assert_eq!(all["topArtists"][1]["plays"], 3);
        assert_eq!(all["streak"], 2);
        assert_eq!(db.listening("1999").unwrap()["plays"], 0);
        db.forget_plays().unwrap();
        assert_eq!(db.listening("").unwrap()["plays"], 0);
    }

    #[test]
    fn removes_only_its_own_profile_photo() {
        let root = std::env::temp_dir().join(format!("canto-photo-{}", std::process::id()));
        let (mine, other) = (root.join("mine"), root.join("other"));
        for dir in [&mine, &other] {
            std::fs::create_dir_all(dir).unwrap();
            std::fs::write(dir.join("profile-1.png"), b"x").unwrap();
        }
        let conn = Connection::open(mine.join("canto.db")).unwrap();
        let db = LibraryDb { conn, cache_dir: PathBuf::new() };
        db.remove_profile_photo(&other.join("profile-1.png"));
        assert!(other.join("profile-1.png").exists());
        db.remove_profile_photo(&mine.join("profile-1.png"));
        assert!(!mine.join("profile-1.png").exists());
        drop(db); // Windows keeps the folder while the file in it is open
        std::fs::remove_dir_all(root).unwrap();
    }

    #[test]
    fn apple_favorites_follow_apple_and_keep_local_stars() {
        let mut db = LibraryDb { conn: Connection::open_in_memory().unwrap(), cache_dir: PathBuf::new() };
        db.init_schema().unwrap();
        let stars = |db: &LibraryDb| -> Vec<String> {
            db.list_tracks().unwrap().into_iter().filter(|t| t.is_favorite).map(|t| t.id).collect()
        };
        // Starred here from the catalog; Apple later reports the same song under its library id
        db.upsert_tracks(&[song("am_1", "1"), song("am_9", "9")]).unwrap();
        db.set_favorite("am_1", true).unwrap();
        db.set_favorite("am_9", true).unwrap();
        db.sync_apple_library(
            Some(&[song("am_i.s", "5")]),
            Some(&[song("am_i.x", "1"), song("am_i.y", "2"), song("am_i.z", "3")]),
        )
        .unwrap();
        let mut all = stars(&db);
        assert_eq!(all.iter().filter(|i| i.starts_with("am_i")).collect::<Vec<_>>(), ["am_i.y", "am_i.z"]);
        all.sort();
        assert_eq!(all, ["am_1", "am_9", "am_i.y", "am_i.z"]);
        // Removed at Apple: gone here. Never at Apple: stays
        db.sync_apple_library(None, Some(&[song("am_i.y", "2")])).unwrap();
        let mut all = stars(&db);
        all.sort();
        assert_eq!(all, ["am_9", "am_i.y"]);
        // Apple could not be read: nothing is lost. Read and gone: removed, except what a local list uses
        assert_eq!(db.list_tracks().unwrap().len(), 5);
        let list = Playlist {
            id: "pl_1".into(),
            name: "x".into(),
            description: String::new(),
            artwork_url: String::new(),
            track_ids: vec!["am_i.z".into()],
            is_smart: false,
            source: TrackSource::Local,
            palette: Vec::new(),
            can_edit: true,
        };
        db.upsert_playlist(&list).unwrap();
        db.sync_apple_library(Some(&[]), Some(&[song("am_i.y", "2")])).unwrap();
        let mut left: Vec<_> = db.list_tracks().unwrap().into_iter().map(|t| t.id).collect();
        left.sort();
        assert_eq!(left, ["am_9", "am_i.y", "am_i.z"]);
        // Replacing Apple's lists leaves the local one alone
        db.replace_apple_playlists(&[]).unwrap();
        assert!(db.list_playlists().unwrap()[0].can_edit);
    }
}

use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
#[serde(rename_all = "snake_case")]
pub enum TrackSource {
    Local,
    AppleMusic,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Track {
    pub id: String,
    pub title: String,
    pub artist: String,
    pub album: String,
    pub album_id: String,
    pub track_number: u32,
    pub disc_number: u32,
    pub duration_ms: u64,
    pub year: u32,
    pub genre: String,
    pub artwork_url: String,
    pub source: TrackSource,
    /// Local filesystem path for `TrackSource::Local`
    pub file_path: Option<String>,
    /// Apple Music catalog or library ID for `TrackSource::AppleMusic`
    pub apple_id: Option<String>,
    /// Optional 30s Apple Music preview AAC URL for unauthenticated instant playback
    #[serde(default)]
    pub preview_url: Option<String>,
    /// Optional Apple Music artist catalog ID for artist page navigation
    #[serde(default)]
    pub artist_id: Option<String>,
    /// Human-readable quality badge e.g. "24-bit/96kHz FLAC", "ALAC Lossless", "AAC 256k"
    pub quality_badge: String,
    pub is_lossless: bool,
    pub is_hi_res: bool,
    #[serde(default)]
    pub is_atmos: bool,
    pub is_explicit: bool,
    pub is_favorite: bool,
    /// Dominant accent colors extracted or assigned for ambient mesh gradient
    pub palette: [String; 4],
    /// Why it is in the queue: "user" (added by hand), "auto" (Autoplay), or empty (what is being played)
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub queued: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Album {
    pub id: String,
    pub title: String,
    pub artist: String,
    pub year: u32,
    pub genre: String,
    pub artwork_url: String,
    pub track_count: usize,
    pub quality_badge: String,
    pub is_lossless: bool,
    pub is_hi_res: bool,
    #[serde(default)]
    pub is_atmos: bool,
    pub source: TrackSource,
    pub editorial_note: String,
    #[serde(default)]
    pub record_label: String,
    #[serde(default)]
    pub catalog_id: Option<String>,
    #[serde(default)]
    pub artist_id: Option<String>,
    pub palette: [String; 4],
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct CatalogCharts {
    pub storefront: String,
    pub top_songs: Vec<Track>,
    pub top_albums: Vec<Album>,
    pub top_playlists: Vec<Playlist>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct HomeShelf {
    pub id: String,
    pub title: String,
    /// Apple shows this one as large cards
    pub hero: bool,
    /// Albums, playlists and stations in Apple's order, each with a `kind`
    pub items: Vec<serde_json::Value>,
}

/// An artist in search results
#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ArtistRef {
    pub id: String,
    pub name: String,
    pub artwork_url: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ArtistDetail {
    /// Wide picture for the top of the page; the portrait where there is none
    #[serde(default)]
    pub hero_url: String,
    pub id: String,
    pub name: String,
    pub genre: String,
    pub artwork_url: String,
    pub editorial_bio: String,
    pub palette: [String; 4],
    pub top_songs: Vec<Track>,
    pub albums: Vec<Album>,
    /// The newest release and its date (yyyy-mm-dd)
    #[serde(default)]
    pub latest: Option<Album>,
    #[serde(default)]
    pub latest_date: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Playlist {
    pub id: String,
    pub name: String,
    pub description: String,
    pub artwork_url: String,
    pub track_ids: Vec<String>,
    pub is_smart: bool,
    pub source: TrackSource,
    /// Artwork colors from Apple; empty for local lists
    #[serde(default)]
    pub palette: Vec<String>,
    /// Made by the user: songs can be added and the list can be deleted
    #[serde(default)]
    pub can_edit: bool,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct LyricWord {
    pub start_ms: u64,
    pub end_ms: u64,
    pub text: String,
    #[serde(default)]
    pub trailing_space: bool,
}

#[derive(Debug, Clone, Default, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct LyricLine {
    pub time_ms: u64,
    #[serde(default)]
    pub end_ms: u64,
    pub text: String,
    #[serde(default)]
    pub words: Vec<LyricWord>,
    #[serde(default)]
    pub is_duet: bool,
    /// Backing vocals sung with this line, shown smaller underneath
    #[serde(default)]
    pub bg_words: Vec<LyricWord>,
}

#[derive(Debug, Clone, Default, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct LyricsResult {
    pub synced: bool,
    pub lines: Vec<LyricLine>,
    pub plain: String,
    pub source_label: String,
    #[serde(default)]
    pub songwriters: Vec<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct EqBand {
    pub freq_hz: f32,
    pub label: String,
    pub gain_db: f32,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct EqState {
    pub enabled: bool,
    pub preset: String,
    pub bands: Vec<EqBand>,
}

impl Default for EqState {
    fn default() -> Self {
        let freqs = [
            (32.0, "32"),
            (64.0, "64"),
            (125.0, "125"),
            (250.0, "250"),
            (500.0, "500"),
            (1000.0, "1K"),
            (2000.0, "2K"),
            (4000.0, "4K"),
            (8000.0, "8K"),
            (16000.0, "16K"),
        ];
        Self {
            enabled: false,
            preset: "Flat".to_string(),
            bands: freqs.into_iter().map(|(f, l)| EqBand { freq_hz: f, label: l.to_string(), gain_db: 0.0 }).collect(),
        }
    }
}

impl EqState {
    pub fn preset_gains(name: &str) -> Option<[f32; 10]> {
        match name {
            "Flat" => Some([0.0; 10]),
            "Acoustic" => Some([4.5, 4.0, 3.2, 1.0, 2.0, 2.0, 3.2, 3.8, 3.0, 2.0]),
            "Bass Booster" => Some([6.0, 5.2, 4.0, 2.4, 0.8, 0.0, 0.0, 0.0, 0.0, 0.0]),
            "Electronic" => Some([4.8, 4.0, 1.5, 0.0, -1.8, 1.8, 1.0, 1.5, 4.0, 4.8]),
            "Hip-Hop" => Some([5.2, 4.5, 1.5, 2.8, -1.0, -0.8, 1.5, -0.5, 2.0, 3.0]),
            "Late Night" => Some([3.2, 2.8, 2.0, 1.2, 0.5, 0.5, 1.2, 2.0, 2.8, 2.0]),
            "Pop" => Some([-1.2, -0.8, 0.5, 2.2, 3.8, 3.5, 1.8, 0.0, -1.0, -1.2]),
            "Rock" => Some([4.5, 3.5, 2.8, 1.0, -0.5, -0.8, 0.5, 2.2, 3.5, 4.2]),
            "Vocal Booster" => Some([-1.5, -2.5, -2.0, 1.0, 3.8, 4.5, 3.5, 1.8, 0.0, -1.5]),
            _ => None,
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct AppleSession {
    pub signed_in: bool,
    pub storefront: String,
    pub developer_token: String,
    pub music_user_token: String,
    pub display_name: String,
}

impl Default for AppleSession {
    fn default() -> Self {
        Self {
            signed_in: false,
            storefront: "tr".to_string(),
            developer_token: String::new(),
            music_user_token: String::new(),
            display_name: String::new(),
        }
    }
}

pub fn default_palette_for_seed(seed: &str) -> [String; 4] {
    // background, secondary text, text on that background, depth: the same order Apple's artwork uses
    let palettes: [[&str; 4]; 6] = [
        ["#7A2238", "#E8B4C0", "#FBE9ED", "#141118"],
        ["#1B4965", "#A9CDE0", "#E8F3F9", "#101620"],
        ["#7C3A16", "#EBC3A6", "#FBEEE4", "#17110F"],
        ["#1B5E4A", "#A6DCC8", "#E6F6F0", "#0F1816"],
        ["#5A2A52", "#DDB5D4", "#F7EAF4", "#141019"],
        ["#6B4E1B", "#E5CFA0", "#FAF2E0", "#171410"],
    ];
    let hash = seed.bytes().fold(0usize, |acc, b| acc.wrapping_mul(31).wrapping_add(b as usize));
    let p = palettes[hash % palettes.len()];
    [p[0].to_string(), p[1].to_string(), p[2].to_string(), p[3].to_string()]
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct PinnedItem {
    pub id: String,
    /// "album" | "playlist" | "artist"
    pub kind: String,
    pub title: String,
    pub subtitle: String,
    pub artwork_url: String,
    /// Serialized Album / Playlist JSON or raw artist catalog ID
    pub payload_json: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct SmartRule {
    /// "artist" | "title" | "album" | "genre" | "source" | "quality" | "favorite" | "year" | "duration"
    pub field: String,
    /// "contains" | "equals" | "is_true" | "gte" | "lte"
    pub op: String,
    pub value: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct SmartPlaylist {
    pub id: String,
    pub name: String,
    pub match_all: bool,
    pub rules: Vec<SmartRule>,
    pub accent_color: String,
}

impl SmartPlaylist {
    pub fn matches_track(&self, t: &Track) -> bool {
        if self.rules.is_empty() {
            return true;
        }
        let eval_rule = |r: &SmartRule| -> bool {
            let val_l = r.value.trim().to_lowercase();
            match r.field.as_str() {
                "artist" => match_text(&t.artist, &r.op, &val_l),
                "title" => match_text(&t.title, &r.op, &val_l),
                "album" => match_text(&t.album, &r.op, &val_l),
                "genre" => match_text(&t.genre, &r.op, &val_l),
                "source" => {
                    let s = match t.source {
                        TrackSource::Local => "local",
                        TrackSource::AppleMusic => "apple",
                    };
                    match_text(s, &r.op, &val_l)
                }
                "quality" => {
                    let q = if t.is_hi_res {
                        "hi-res"
                    } else if t.is_lossless {
                        "lossless"
                    } else {
                        "aac"
                    };
                    match_text(q, &r.op, &val_l) || match_text(&t.quality_badge, &r.op, &val_l)
                }
                "favorite" => t.is_favorite,
                "year" => {
                    let target = val_l.parse::<u32>().unwrap_or(0);
                    match r.op.as_str() {
                        "gte" => t.year >= target,
                        "lte" => t.year > 0 && t.year <= target,
                        _ => t.year == target,
                    }
                }
                "duration" => {
                    let target_ms = val_l.parse::<u64>().unwrap_or(0) * 1000;
                    match r.op.as_str() {
                        "gte" => t.duration_ms >= target_ms,
                        "lte" => t.duration_ms > 0 && t.duration_ms <= target_ms,
                        _ => t.duration_ms == target_ms,
                    }
                }
                _ => false,
            }
        };

        if self.match_all {
            self.rules.iter().all(eval_rule)
        } else {
            self.rules.iter().any(eval_rule)
        }
    }

    pub fn evaluate(&self, tracks: &[Track]) -> Vec<Track> {
        tracks.iter().filter(|t| self.matches_track(t)).cloned().collect()
    }
}

fn match_text(haystack: &str, op: &str, needle_lower: &str) -> bool {
    let h = haystack.to_lowercase();
    match op {
        "equals" => h == needle_lower,
        "not_contains" => !h.contains(needle_lower),
        _ => h.contains(needle_lower),
    }
}

pub fn default_smart_playlists() -> Vec<SmartPlaylist> {
    vec![
        SmartPlaylist {
            id: "smart_hires".into(),
            name: "Hi-Res & Lossless".into(),
            match_all: false,
            rules: vec![
                SmartRule { field: "quality".into(), op: "contains".into(), value: "hi-res".into() },
                SmartRule { field: "quality".into(), op: "contains".into(), value: "lossless".into() },
            ],
            accent_color: "#F5C556".into(),
        },
        SmartPlaylist {
            id: "smart_favorites".into(),
            name: "Favorites".into(),
            match_all: true,
            rules: vec![SmartRule { field: "favorite".into(), op: "is_true".into(), value: "true".into() }],
            accent_color: "#FA2D48".into(),
        },
        SmartPlaylist {
            id: "smart_recent_years".into(),
            name: "2024 and Later".into(),
            match_all: true,
            rules: vec![SmartRule { field: "year".into(), op: "gte".into(), value: "2024".into() }],
            accent_color: "#3B82F6".into(),
        },
        SmartPlaylist {
            id: "smart_short".into(),
            name: "Quick Songs (under 3 min)".into(),
            match_all: true,
            rules: vec![SmartRule { field: "duration".into(), op: "lte".into(), value: "180".into() }],
            accent_color: "#10B981".into(),
        },
    ]
}

/// Missing fields take their default, so a new setting never invalidates a stored record
#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", default)]
pub struct AppSettings {
    /// "system", "en" or "tr"
    pub language: String,
    /// "system", "dark" or "light"
    pub appearance: String,
    /// "top" or "bottom"
    pub player_position: String,
    pub window_blur: bool,
    pub close_to_tray: bool,
    /// "slow", "normal" or "fast"
    pub scroll_speed: String,
    /// "small", "normal" or "large"
    pub lyrics_size: String,
    pub auto_update: bool,
    pub discord_rpc_enabled: bool,
    /// Discord's member list shows the artist, as Spotify does; otherwise the song
    pub discord_show_artist: bool,
    pub discord_buttons: bool,
    pub listenbrainz_enabled: bool,
    pub listenbrainz_token: String,
    pub lastfm_enabled: bool,
    pub lastfm_api_key: String,
    pub lastfm_api_secret: String,
    pub lastfm_session_key: String,
    /// Name of the highlight color, see `Theme.qml`
    pub accent: String,
    /// What colors the window: "page" (the open page), "song" (also the playing song) or "off"
    pub window_color: String,
    /// The cover in the full player: "cover", "immersive" or "vinyl"
    pub player_style: String,
    pub sidebar_compact: bool,
    /// Albums as a "grid" with names, or as a "wall" of covers without gaps
    pub albums_view: String,
    /// Size of a cover in the wall
    pub wall_size: u32,
    /// Newest first
    pub recent_searches: Vec<String>,
    /// Songs fade out and in instead of ending abruptly
    pub smooth_transitions: bool,
    /// Where added music files are copied to; empty means "Canto" in the music folder
    pub offline_folder: String,
    /// Only the keys the user changed: action to key sequence
    pub shortcuts: std::collections::BTreeMap<String, String>,
    /// The welcome dialog was answered once
    pub onboarded: bool,
}

/// A folder of playlists, kept at Apple
#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct PlaylistFolder {
    pub id: String,
    pub name: String,
    /// Empty at the top level
    pub parent: String,
    /// Ids of the playlists directly inside
    pub lists: Vec<String>,
}

impl Default for AppSettings {
    fn default() -> Self {
        Self {
            language: "system".into(),
            appearance: "system".into(),
            player_position: "top".into(),
            window_blur: true,
            close_to_tray: true,
            scroll_speed: "normal".into(),
            lyrics_size: "normal".into(),
            auto_update: true,
            discord_rpc_enabled: true,
            discord_show_artist: false,
            discord_buttons: true,
            listenbrainz_enabled: false,
            listenbrainz_token: String::new(),
            lastfm_enabled: false,
            lastfm_api_key: String::new(),
            lastfm_api_secret: String::new(),
            lastfm_session_key: String::new(),
            accent: "blue".into(),
            window_color: "page".into(),
            player_style: "cover".into(),
            sidebar_compact: false,
            albums_view: "grid".into(),
            wall_size: 140,
            recent_searches: Vec::new(),
            smooth_transitions: false,
            offline_folder: String::new(),
            shortcuts: Default::default(),
            onboarded: false,
        }
    }
}

/// Ears hear ratios, not amounts: halfway along the line should sound half as loud, and its
/// beginning should be a whisper. The cube is what PulseAudio, PipeWire and KDE use too.
pub fn gain_of(level: f64) -> f64 {
    level.clamp(0.0, 1.0).powi(3)
}

pub fn level_of(gain: f64) -> f64 {
    (gain.clamp(0.0, 1.0).cbrt() * 100.0).round() / 100.0
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", default)]
pub struct PlayerPrefs {
    /// Amplitude, as in the first versions, so an update changes nobody's loudness
    pub volume: f64,
    /// Level of the volume line before the sound was switched off
    pub unmute_to: f64,
    pub shuffle: bool,
    pub autoplay: bool,
    pub repeat: i32,
    pub reduced_motion: bool,
}

impl Default for PlayerPrefs {
    fn default() -> Self {
        Self { volume: 0.6, unmute_to: 0.85, shuffle: false, autoplay: true, repeat: 0, reduced_motion: false }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct TrackMetadataPatch {
    pub track_id: String,
    pub title: String,
    pub artist: String,
    pub album: String,
    pub genre: String,
    pub year: u32,
}

#[cfg(test)]
mod tests {
    use super::*;

    fn sample_track(id: &str, artist: &str, genre: &str, year: u32, hi_res: bool, fav: bool) -> Track {
        Track {
            id: id.into(),
            title: format!("Song {id}"),
            artist: artist.into(),
            album: "Test Album".into(),
            album_id: "alb_1".into(),
            track_number: 1,
            disc_number: 1,
            duration_ms: 150_000,
            year,
            genre: genre.into(),
            artwork_url: String::new(),
            source: TrackSource::Local,
            file_path: None,
            apple_id: None,
            preview_url: None,
            artist_id: None,
            quality_badge: if hi_res { "24-bit/96kHz FLAC".into() } else { "AAC 256k".into() },
            is_lossless: hi_res,
            is_hi_res: hi_res,
            is_atmos: false,
            is_explicit: false,
            is_favorite: fav,
            palette: default_palette_for_seed(id),
            queued: String::new(),
        }
    }

    #[test]
    fn smart_playlist_evaluates_rules_correctly() {
        let tracks = vec![
            sample_track("1", "Tarkan", "Pop", 2025, true, true),
            sample_track("2", "Mabel Matiz", "Pop", 2022, false, false),
            sample_track("3", "BLOK3", "Hip-Hop", 2026, true, false),
        ];

        let defaults = default_smart_playlists();
        let hires = defaults.iter().find(|s| s.id == "smart_hires").unwrap();
        assert_eq!(hires.evaluate(&tracks).len(), 2);

        let favs = defaults.iter().find(|s| s.id == "smart_favorites").unwrap();
        assert_eq!(favs.evaluate(&tracks).len(), 1);
        assert_eq!(favs.evaluate(&tracks)[0].artist, "Tarkan");

        let recent = defaults.iter().find(|s| s.id == "smart_recent_years").unwrap();
        assert_eq!(recent.evaluate(&tracks).len(), 2);
    }

    #[test]
    fn volume_line_follows_the_ear() {
        let db = |level: f64| 20.0 * gain_of(level).log10();
        assert_eq!((gain_of(0.0), gain_of(1.0)), (0.0, 1.0));
        assert!((db(0.5) + 18.06).abs() < 0.1);
        assert!(db(0.05) < -70.0, "the beginning of the line can hardly be heard");
        for percent in 0..=100 {
            let level = f64::from(percent) / 100.0;
            assert_eq!(level_of(gain_of(level)), level, "saving and loading keeps the level");
        }
    }

    #[test]
    fn player_prefs_survive_a_partial_record() {
        let p: PlayerPrefs = serde_json::from_str(r#"{"volume":0.2,"gone":1}"#).unwrap();
        assert_eq!(p.volume, 0.2);
        assert!(p.autoplay, "missing fields fall back to defaults");
    }
}

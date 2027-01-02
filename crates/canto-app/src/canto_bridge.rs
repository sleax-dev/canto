#[cxx_qt::bridge]
pub mod qobject {
    unsafe extern "C++" {
        include!("cxx-qt-lib/qstring.h");
        type QString = cxx_qt_lib::QString;
    }

    extern "RustQt" {
        #[qobject]
        #[qml_element]
        #[qproperty(bool, is_playing, cxx_name = "isPlaying")]
        #[qproperty(i64, position_ms, cxx_name = "positionMs")]
        #[qproperty(i64, duration_ms, cxx_name = "durationMs")]
        #[qproperty(f64, volume)]
        #[qproperty(f64, gain)]
        #[qproperty(bool, shuffle_enabled, cxx_name = "shuffleEnabled")]
        #[qproperty(bool, autoplay_enabled, cxx_name = "autoplayEnabled")]
        #[qproperty(i32, repeat_mode, cxx_name = "repeatMode")]
        #[qproperty(bool, reduced_motion, cxx_name = "reducedMotion")]
        #[qproperty(QString, playback_engine, cxx_name = "playbackEngine")]
        #[qproperty(QString, current_track_json, cxx_name = "currentTrackJson")]
        #[qproperty(QString, tracks_json, cxx_name = "tracksJson")]
        #[qproperty(QString, albums_json, cxx_name = "albumsJson")]
        #[qproperty(QString, playlists_json, cxx_name = "playlistsJson")]
        #[qproperty(QString, queue_json, cxx_name = "queueJson")]
        #[qproperty(QString, history_json, cxx_name = "historyJson")]
        #[qproperty(QString, lyrics_json, cxx_name = "lyricsJson")]
        #[qproperty(QString, eq_state_json, cxx_name = "eqStateJson")]
        #[qproperty(QString, search_results_json, cxx_name = "searchResultsJson")]
        #[qproperty(QString, charts_json, cxx_name = "chartsJson")]
        #[qproperty(QString, recommendations_json, cxx_name = "recommendationsJson")]
        #[qproperty(QString, recent_played_json, cxx_name = "recentPlayedJson")]
        #[qproperty(QString, active_album_detail_json, cxx_name = "activeAlbumDetailJson")]
        #[qproperty(QString, active_playlist_detail_json, cxx_name = "activePlaylistDetailJson")]
        #[qproperty(QString, active_artist_detail_json, cxx_name = "activeArtistDetailJson")]
        #[qproperty(bool, apple_signed_in, cxx_name = "appleSignedIn")]
        #[qproperty(QString, apple_storefront, cxx_name = "appleStorefront")]
        #[qproperty(QString, apple_dev_token, cxx_name = "appleDevToken")]
        #[qproperty(QString, apple_user_token, cxx_name = "appleUserToken")]
        #[qproperty(QString, apple_authorize_url, cxx_name = "appleAuthorizeUrl")]
        #[qproperty(QString, apple_command_json, cxx_name = "appleCommandJson")]
        /// The song Apple's player should have ready, or "null"
        #[qproperty(QString, apple_next_json, cxx_name = "appleNextJson")]
        /// Sound is really coming out; `isPlaying` is already true while a song still loads
        #[qproperty(bool, audible)]
        #[qproperty(QString, status_message, cxx_name = "statusMessage")]
        #[qproperty(QString, active_audio_badge, cxx_name = "activeAudioBadge")]
        #[qproperty(i32, local_track_count, cxx_name = "localTrackCount")]
        #[qproperty(QString, pins_json, cxx_name = "pinsJson")]
        #[qproperty(QString, smart_playlists_json, cxx_name = "smartPlaylistsJson")]
        #[qproperty(QString, settings_json, cxx_name = "settingsJson")]
        #[qproperty(bool, window_blur, cxx_name = "windowBlur")]
        /// A browser's Widevine was found; without it Apple's full songs cannot play
        #[qproperty(bool, drm_ready, cxx_name = "drmReady")]
        #[qproperty(bool, autostart)]
        /// Opens Apple Music links; `linksAvailable` is false where the desktop cannot choose
        #[qproperty(bool, open_links, cxx_name = "openLinks")]
        #[qproperty(bool, links_available, cxx_name = "linksAvailable")]
        #[qproperty(QString, scan_folders_json, cxx_name = "scanFoldersJson")]
        #[qproperty(QString, update_json, cxx_name = "updateJson")]
        #[qproperty(QString, release_notes, cxx_name = "releaseNotes")]
        /// First start of a new version
        #[qproperty(bool, just_updated, cxx_name = "justUpdated")]
        #[qproperty(QString, web_pages_json, cxx_name = "webPagesJson")]
        #[qproperty(QString, link_target_json, cxx_name = "linkTargetJson")]
        #[qproperty(bool, explicit_blocked, cxx_name = "explicitBlocked")]
        #[qproperty(QString, profile_json, cxx_name = "profileJson")]
        #[qproperty(QString, detail_shelves_json, cxx_name = "detailShelvesJson")]
        #[qproperty(QString, folders_json, cxx_name = "foldersJson")]
        #[qproperty(QString, credits_json, cxx_name = "creditsJson")]
        #[qproperty(QString, see_all_json, cxx_name = "seeAllJson")]
        #[qproperty(QString, offline_folder, cxx_name = "offlineFolder")]
        /// Album or playlist the queue came from
        #[qproperty(QString, queue_title, cxx_name = "queueTitle")]
        #[qproperty(QString, listening_json, cxx_name = "listeningJson")]
        /// The sleep timer's "at the end of this song"
        #[qproperty(bool, stop_after_song, cxx_name = "stopAfterSong")]
        #[namespace = "canto"]
        type CantoBackend = super::CantoBackendRust;

        #[qinvokable]
        #[cxx_name = "pollTick"]
        fn poll_tick(self: Pin<&mut Self>);

        #[qinvokable]
        #[cxx_name = "playTrackListJson"]
        fn play_track_list_json(self: Pin<&mut Self>, tracks_json: &QString, start_index: i32, shuffle: bool);

        #[qinvokable]
        #[cxx_name = "playCatalogAlbum"]
        fn play_catalog_album(self: Pin<&mut Self>, album_json: &QString, shuffle: bool);

        #[qinvokable]
        #[cxx_name = "playCatalogPlaylist"]
        fn play_catalog_playlist(self: Pin<&mut Self>, playlist_json: &QString, shuffle: bool);

        #[qinvokable]
        #[cxx_name = "toggleAutoplay"]
        fn toggle_autoplay(self: Pin<&mut Self>);

        #[qinvokable]
        #[cxx_name = "reportApplePlaybackError"]
        fn report_apple_playback_error(self: Pin<&mut Self>, message: &QString);

        #[qinvokable]
        #[cxx_name = "openAlbumDetail"]
        fn open_album_detail(self: Pin<&mut Self>, album_json: &QString);

        #[qinvokable]
        #[cxx_name = "openPlaylistDetail"]
        fn open_playlist_detail(self: Pin<&mut Self>, playlist_json: &QString);

        #[qinvokable]
        #[cxx_name = "openArtistDetail"]
        fn open_artist_detail(self: Pin<&mut Self>, artist_id: &QString);

        #[qinvokable]
        #[cxx_name = "addCatalogToLibrary"]
        fn add_catalog_to_library(self: Pin<&mut Self>, kind: &QString, catalog_id: &QString);

        #[qinvokable]
        #[cxx_name = "togglePlayPause"]
        fn toggle_play_pause(self: Pin<&mut Self>);

        #[qinvokable]
        #[cxx_name = "nextTrack"]
        fn next_track(self: Pin<&mut Self>);

        #[qinvokable]
        #[cxx_name = "previousTrack"]
        fn previous_track(self: Pin<&mut Self>);

        #[qinvokable]
        #[cxx_name = "seekTo"]
        fn seek_to(self: Pin<&mut Self>, ms: i64);

        #[qinvokable]
        #[cxx_name = "setVolumeLevel"]
        fn set_volume_level(self: Pin<&mut Self>, value: f64);

        #[qinvokable]
        #[cxx_name = "toggleMute"]
        fn toggle_mute(self: Pin<&mut Self>);

        #[qinvokable]
        #[cxx_name = "toggleShuffle"]
        fn toggle_shuffle(self: Pin<&mut Self>);

        #[qinvokable]
        #[cxx_name = "cycleRepeat"]
        fn cycle_repeat(self: Pin<&mut Self>);

        #[qinvokable]
        #[cxx_name = "addToQueue"]
        fn add_to_queue(self: Pin<&mut Self>, track_id: &QString);

        #[qinvokable]
        #[cxx_name = "playNext"]
        fn play_next(self: Pin<&mut Self>, track_id: &QString);

        #[qinvokable]
        #[cxx_name = "playQueueIndex"]
        fn play_queue_index(self: Pin<&mut Self>, index: i32);

        #[qinvokable]
        #[cxx_name = "removeQueueIndex"]
        fn remove_queue_index(self: Pin<&mut Self>, index: i32);

        #[qinvokable]
        #[cxx_name = "clearQueue"]
        fn clear_queue(self: Pin<&mut Self>);

        #[qinvokable]
        #[cxx_name = "toggleFavorite"]
        fn toggle_favorite(self: Pin<&mut Self>, track_id: &QString);

        #[qinvokable]
        #[cxx_name = "createPlaylist"]
        fn create_playlist(self: Pin<&mut Self>, name: &QString);

        #[qinvokable]
        #[cxx_name = "addToPlaylist"]
        fn add_to_playlist(self: Pin<&mut Self>, playlist_id: &QString, track_id: &QString);

        #[qinvokable]
        #[cxx_name = "scanFolder"]
        fn scan_folder(self: Pin<&mut Self>, path: &QString);

        #[qinvokable]
        #[cxx_name = "search"]
        fn search(self: Pin<&mut Self>, query: &QString);

        #[qinvokable]
        #[cxx_name = "setEqEnabled"]
        fn set_eq_enabled(self: Pin<&mut Self>, enabled: bool);

        #[qinvokable]
        #[cxx_name = "setEqBand"]
        fn set_eq_band(self: Pin<&mut Self>, index: i32, gain_db: f64);

        #[qinvokable]
        #[cxx_name = "applyEqPreset"]
        fn apply_eq_preset(self: Pin<&mut Self>, name: &QString);

        #[qinvokable]
        #[cxx_name = "toggleReducedMotion"]
        fn toggle_reduced_motion(self: Pin<&mut Self>);

        /// MusicKit moved to another item of the running station
        #[qinvokable]
        #[cxx_name = "reportRadioItem"]
        fn report_radio_item(self: Pin<&mut Self>, id: &QString, title: &QString, artist: &QString, artwork: &QString);

        /// Load an Apple editorial page ("new", "radio", "search", "room/123") into webPagesJson
        #[qinvokable]
        #[cxx_name = "loadWebPage"]
        fn load_web_page(self: Pin<&mut Self>, path: &QString);

        /// Open a music.apple.com link; the result arrives through linkTargetJson
        #[qinvokable]
        #[cxx_name = "openAppleLink"]
        fn open_apple_link(self: Pin<&mut Self>, url: &QString);

        /// Open the artist page of a song or album ("song" | "album" + catalog id)
        #[qinvokable]
        #[cxx_name = "openArtistOf"]
        fn open_artist_of(self: Pin<&mut Self>, kind: &QString, id: &QString);

        #[qinvokable]
        #[cxx_name = "newProfilePhotoPath"]
        fn new_profile_photo_path(&self) -> QString;

        #[qinvokable]
        #[cxx_name = "saveProfile"]
        fn save_profile(self: Pin<&mut Self>, name: &QString, photo: &QString);

        #[qinvokable]
        #[cxx_name = "changeAutostart"]
        fn change_autostart(self: Pin<&mut Self>, on: bool);

        #[qinvokable]
        #[cxx_name = "changeOpenLinks"]
        fn change_open_links(self: Pin<&mut Self>, on: bool);

        #[qinvokable]
        #[cxx_name = "removeScanFolder"]
        fn remove_scan_folder(self: Pin<&mut Self>, folder: &QString);

        /// Look for a new version. Asked by hand it always answers, otherwise only with good news.
        #[qinvokable]
        #[cxx_name = "checkForUpdate"]
        fn check_for_update(self: Pin<&mut Self>, by_hand: bool);

        #[qinvokable]
        #[cxx_name = "installUpdate"]
        fn install_update(self: Pin<&mut Self>);

        /// Starts Canto again as soon as this process has quit
        #[qinvokable]
        #[cxx_name = "restartApp"]
        fn restart_app(self: Pin<&mut Self>);

        /// Load an album, playlist or artist ahead of a likely click
        #[qinvokable]
        #[cxx_name = "prefetch"]
        fn prefetch(self: Pin<&mut Self>, kind: &QString, id: &QString);

        #[qinvokable]
        #[cxx_name = "finishOnboarding"]
        fn finish_onboarding(self: Pin<&mut Self>);

        #[qinvokable]
        #[cxx_name = "ensureLyrics"]
        fn ensure_lyrics(self: Pin<&mut Self>);

        #[qinvokable]
        #[cxx_name = "deletePlaylist"]
        fn delete_playlist(self: Pin<&mut Self>, playlist_id: &QString);

        #[qinvokable]
        #[cxx_name = "prepareAppleSignIn"]
        fn prepare_apple_sign_in(self: Pin<&mut Self>);

        #[qinvokable]
        #[cxx_name = "completeAppleSignIn"]
        fn complete_apple_sign_in(
            self: Pin<&mut Self>,
            dev_token: &QString,
            user_token: &QString,
            storefront: &QString,
        );

        #[qinvokable]
        #[cxx_name = "moveQueueItem"]
        fn move_queue_item(self: Pin<&mut Self>, from: i32, to: i32);

        /// Loudness of this moment; the volume the user set stays as it is
        #[qinvokable]
        #[cxx_name = "setOutputLevel"]
        fn set_output_level(&self, level: f64);

        #[qinvokable]
        #[cxx_name = "editPlaylist"]
        fn edit_playlist(
            self: Pin<&mut Self>,
            playlist_id: &QString,
            name: &QString,
            shown: &QString,
            wanted: &QString,
        );

        #[qinvokable]
        #[cxx_name = "removeFromPlaylist"]
        fn remove_from_playlist(self: Pin<&mut Self>, playlist_id: &QString, track_id: &QString);

        #[qinvokable]
        #[cxx_name = "deleteFromLibrary"]
        fn delete_from_library(self: Pin<&mut Self>, track_ids: &QString);

        #[qinvokable]
        #[cxx_name = "createFolder"]
        fn create_folder(self: Pin<&mut Self>, name: &QString);

        #[qinvokable]
        #[cxx_name = "moveToFolder"]
        fn move_to_folder(self: Pin<&mut Self>, playlist_id: &QString, folder_id: &QString);

        #[qinvokable]
        #[cxx_name = "deleteFolder"]
        fn delete_folder(self: Pin<&mut Self>, folder_id: &QString);

        #[qinvokable]
        #[cxx_name = "importFiles"]
        fn import_files(self: Pin<&mut Self>, urls: &QString);

        #[qinvokable]
        #[cxx_name = "loadCredits"]
        fn load_credits(self: Pin<&mut Self>, song_id: &QString);

        /// Where a cover picture goes when the user saves it
        #[qinvokable]
        #[cxx_name = "saveCover"]
        fn save_cover(self: Pin<&mut Self>, url: &QString, file: &QString);

        #[qinvokable]
        #[cxx_name = "loadListening"]
        fn load_listening(self: Pin<&mut Self>, period: &QString);

        #[qinvokable]
        #[cxx_name = "forgetListening"]
        fn forget_listening(self: Pin<&mut Self>);

        #[qinvokable]
        #[cxx_name = "loadAll"]
        fn load_all(self: Pin<&mut Self>, key: &QString);

        #[qinvokable]
        #[cxx_name = "signOutApple"]
        fn sign_out_apple(self: Pin<&mut Self>);

        #[qinvokable]
        #[cxx_name = "syncAppleLibrary"]
        fn sync_apple_library(self: Pin<&mut Self>);

        /// Only songs, playlists and stars, without a message
        #[qinvokable]
        #[cxx_name = "refreshAppleLibrary"]
        fn refresh_apple_library(self: Pin<&mut Self>);

        #[qinvokable]
        #[cxx_name = "reportApplePlaybackState"]
        fn report_apple_playback_state(self: Pin<&mut Self>, playing: bool, pos_ms: i64, dur_ms: i64, audible: bool);

        #[qinvokable]
        #[cxx_name = "reportAppleAdvanced"]
        fn report_apple_advanced(self: Pin<&mut Self>, id: &QString);

        /// The sleep timer's "at the end of this song", on or off
        #[qinvokable]
        #[cxx_name = "stopAfterThisSong"]
        fn stop_after_this_song(self: Pin<&mut Self>, on: bool);

        #[qinvokable]
        #[cxx_name = "reportAppleTrackEnded"]
        fn report_apple_track_ended(self: Pin<&mut Self>);

        #[qinvokable]
        #[cxx_name = "togglePin"]
        fn toggle_pin(self: Pin<&mut Self>, pin_json: &QString);

        #[qinvokable]
        #[cxx_name = "removePin"]
        fn remove_pin(self: Pin<&mut Self>, pin_id: &QString);

        #[qinvokable]
        #[cxx_name = "openSmartPlaylist"]
        fn open_smart_playlist(self: Pin<&mut Self>, smart_id: &QString);

        #[qinvokable]
        #[cxx_name = "saveSmartPlaylist"]
        fn save_smart_playlist(self: Pin<&mut Self>, smart_json: &QString);

        #[qinvokable]
        #[cxx_name = "deleteSmartPlaylist"]
        fn delete_smart_playlist(self: Pin<&mut Self>, smart_id: &QString);

        #[qinvokable]
        #[cxx_name = "saveSettings"]
        fn save_settings(self: Pin<&mut Self>, settings_json: &QString);

        #[qinvokable]
        #[cxx_name = "updateTrackMetadata"]
        fn update_track_metadata(self: Pin<&mut Self>, patch_json: &QString);
    }
}

mod account;
mod events;
mod library;
mod pages;
mod playback;
mod settings;

use core::pin::Pin;
use std::path::PathBuf;
use std::sync::mpsc::{self, Receiver, Sender};
use std::sync::OnceLock;

use cxx_qt::CxxQtType;
use cxx_qt_lib::QString;

use crate::discord_rpc::{DiscordRpcBridge, PresencePayload};
use crate::media_keys::{OsMediaAction, OsMediaBridge};
use crate::{system, updater};
use canto_apple::{
    album_stub, fetch_synced_lyrics, listen_start, parse_apple_link, playlist_stub, scrobble_completed,
    scrobble_now_playing, AppleLink, AppleMusicClient, SearchResults, WebPage,
};
use canto_audio::LocalAudioEngine;
use canto_core::{
    copy_music_into, default_smart_playlists, file_path, gain_of, level_of, scan_music_directory, write_track_tags,
    Album, AppSettings, AppleSession, ArtistDetail, CatalogCharts, EqState, HomeShelf, LibraryDb, LyricsResult,
    PinnedItem, PlayerPrefs, Playlist, PlaylistFolder, SmartPlaylist, Track, TrackMetadataPatch, TrackSource,
};

fn runtime() -> &'static tokio::runtime::Runtime {
    static RT: OnceLock<tokio::runtime::Runtime> = OnceLock::new();
    RT.get_or_init(|| {
        tokio::runtime::Builder::new_multi_thread()
            .enable_all()
            .worker_threads(3)
            .build()
            .expect("create canto tokio runtime")
    })
}

#[allow(dead_code)]
enum BgEvent {
    ScannedLocal(Vec<Track>, String),
    LyricsReady {
        track_id: String,
        lyrics: LyricsResult,
    },
    /// Detail fetch failed: stop the skeleton loader
    /// The id that could not be loaded, and what to say about it
    DetailFailed(String, String),
    SearchFailed(String),
    AppleAuthUrlReady {
        dev_token: String,
        authorize_url: String,
    },
    ChartsReady(CatalogCharts),
    RecommendationsReady(Vec<HomeShelf>),
    RecentPlayedReady(Vec<Track>),
    AutoplayTracksReady {
        seed_id: String,
        tracks: Vec<Track>,
        play_immediately: bool,
    },
    CatalogPlayReady {
        tracks: Vec<Track>,
        shuffle: bool,
        /// Name of the playlist; empty for an album
        from: String,
    },
    AlbumDetailReady {
        album: Album,
        tracks: Vec<Track>,
    },
    PlaylistDetailReady {
        playlist: Playlist,
        tracks: Vec<Track>,
    },
    ArtistDetailReady(Box<ArtistDetail>),
    PreviewBytesReady {
        track_id: String,
        bytes: Vec<u8>,
    },
    /// None: could not be read, keep what is stored
    Library {
        /// User token it was read with. A result for an account that has signed out since is dropped.
        account: String,
        quiet: bool,
        tracks: Option<Vec<Track>>,
        playlists: Option<Vec<Playlist>>,
        favorites: Option<Vec<Track>>,
    },
    /// Apple did not take the star: put it back
    FavoriteRejected {
        track_id: String,
        on: bool,
    },
    PlaylistCreated(Playlist),
    /// A friend's song and the moment it started
    ListenAlong(Option<Track>, u64),
    PlaylistDeleted(String),
    /// New name and order of a playlist, saved at Apple
    PlaylistChanged {
        id: String,
        name: Option<String>,
        order: Vec<String>,
    },
    /// Songs Apple has deleted from the library, and how many it did not
    SongsDeleted(Vec<String>, usize),
    /// None: could not be read, keep what is stored
    Folders {
        account: String,
        folders: Vec<PlaylistFolder>,
    },
    /// What a changed folder should say, before the folders are read again
    FoldersChanged(&'static str),
    Credits(String, Vec<serde_json::Value>),
    SeeAll {
        key: String,
        found: Option<(Vec<Track>, Vec<serde_json::Value>)>,
    },
    UpdateFound(Option<updater::Update>, bool),
    UpdateProgress(u8),
    UpdateInstalled,
    UpdateFailed(&'static str),
    /// Rows under the open album or artist
    DetailShelves(String, Vec<HomeShelf>),
    AppleSynced {
        storefront: String,
        recommendations: Vec<HomeShelf>,
    },
    AppleSearchReady(String, SearchResults),
    Profile(String, String),
    /// The artist behind a clicked name (None: lookup failed)
    LinkArtist(Option<String>),
    /// Full catalog data for the song a station is playing
    RadioTrack(Track),
    /// Neither the song nor its preview can be played
    PreviewUnavailable(String),
    WebPageReady {
        path: String,
        page: Option<WebPage>,
    },
    /// The album behind a /song/ link (None: lookup failed)
    LinkSongAlbum {
        song_id: String,
        album_id: Option<String>,
    },
    Status(String),
}

static PENDING_LINKS: std::sync::Mutex<Vec<String>> = std::sync::Mutex::new(Vec::new());

/// Called from canto_init.cpp with a link from the command line or from a second instance
///
/// # Safety
/// `url` must be a valid NUL-terminated string.
#[no_mangle]
pub unsafe extern "C" fn canto_on_link(url: *const std::ffi::c_char) {
    let s = std::ffi::CStr::from_ptr(url).to_string_lossy().into_owned();
    if let Ok(mut q) = PENDING_LINKS.lock() {
        q.push(s);
    }
}

/// Developer token, user token, storefront, and where results go
struct Access {
    dt: String,
    ut: String,
    sf: String,
    tx: Sender<BgEvent>,
}

#[derive(Debug, Clone, Copy)]
enum DetailKind {
    Album,
    Playlist,
    Artist,
}

async fn load_detail(kind: DetailKind, id: &str, dt: &str, ut: &str, sf: &str, tx: &std::sync::mpsc::Sender<BgEvent>) {
    let client = AppleMusicClient::new();
    let (found, sorry) = match kind {
        DetailKind::Album => {
            load_shelves("albums", dt, sf, id, tx);
            let found = client.fetch_album_detail(dt, ut, sf, id).await;
            (found.map(|(album, tracks)| BgEvent::AlbumDetailReady { album, tracks }), "The album could not be loaded")
        }
        DetailKind::Playlist => {
            let found = client.fetch_playlist_detail(dt, ut, sf, id).await;
            (
                found.map(|(playlist, tracks)| BgEvent::PlaylistDetailReady { playlist, tracks }),
                "The playlist could not be loaded",
            )
        }
        DetailKind::Artist => {
            load_shelves("artists", dt, sf, id, tx);
            (
                client.fetch_artist_detail(dt, ut, sf, id).await.map(|a| BgEvent::ArtistDetailReady(Box::new(a))),
                "The artist could not be loaded",
            )
        }
    };
    let _ = tx.send(found.unwrap_or_else(|e| {
        tracing::warn!("{kind:?} {id}: {e}");
        BgEvent::DetailFailed(id.to_string(), sorry.to_string())
    }));
}

/// Beside the page itself, so the songs never wait for these rows
fn load_shelves(kind: &'static str, dt: &str, sf: &str, id: &str, tx: &std::sync::mpsc::Sender<BgEvent>) {
    let (dt, sf, id, tx) = (dt.to_string(), sf.to_string(), id.to_string(), tx.clone());
    runtime().spawn(async move {
        match AppleMusicClient::new().fetch_detail_shelves(&dt, &sf, kind, &id).await {
            Ok(shelves) => {
                let _ = tx.send(BgEvent::DetailShelves(id, shelves));
            }
            Err(e) => tracing::warn!("rows under {kind} {id}: {e}"),
        }
    });
}

async fn load_folders(client: &AppleMusicClient, dt: &str, ut: &str, tx: &std::sync::mpsc::Sender<BgEvent>) {
    match client.fetch_playlist_folders(dt, ut).await {
        Ok(folders) => {
            let _ = tx.send(BgEvent::Folders { account: ut.to_string(), folders });
        }
        Err(e) => tracing::warn!("playlist folders: {e}"),
    }
}

/// Where added music files go: inside the music folder unless the user chose another place
fn offline_folder(settings: &AppSettings) -> PathBuf {
    if !settings.offline_folder.is_empty() {
        return PathBuf::from(&settings.offline_folder);
    }
    let dirs = directories::UserDirs::new();
    let music = dirs.as_ref().map(|d| d.audio_dir().map_or_else(|| d.home_dir().join("Music"), PathBuf::from));
    music.unwrap_or_default().join("Canto")
}

/// Ids go into request addresses, so nothing but Apple's own alphabet
fn plain_id(id: &str) -> bool {
    !id.is_empty() && id.bytes().all(|b| b.is_ascii_alphanumeric() || b"._-".contains(&b))
}

async fn load_library(
    client: &AppleMusicClient,
    dt: &str,
    ut: &str,
    tx: &std::sync::mpsc::Sender<BgEvent>,
    quiet: bool,
) {
    let (songs, lists) = tokio::join!(client.fetch_library_songs(dt, ut), client.fetch_library_playlists(dt, ut));
    let (playlists, favorites) = match lists {
        Ok((lists, Some(id))) => (Some(lists), client.fetch_library_playlist_tracks(dt, ut, &id).await.ok()),
        Ok((lists, None)) => (Some(lists), Some(Vec::new())),
        Err(e) => {
            tracing::warn!("Apple playlists: {e}");
            (None, None)
        }
    };
    load_folders(client, dt, ut, tx).await;
    let _ = tx.send(BgEvent::Library { account: ut.to_string(), quiet, tracks: songs.ok(), playlists, favorites });
}

fn presence(
    t: &Track,
    settings: &AppSettings,
    storefront: &str,
    position_ms: u64,
    duration_ms: u64,
) -> PresencePayload {
    PresencePayload {
        title: t.title.clone(),
        artist: t.artist.clone(),
        album: t.album.clone(),
        artwork_url: t.artwork_url.clone(),
        quality_badge: t.quality_badge.clone(),
        song_id: t.apple_id.clone().unwrap_or_default(),
        storefront: storefront.to_string(),
        show_artist: settings.discord_show_artist,
        buttons: settings.discord_buttons,
        position_ms,
        duration_ms: if duration_ms > 0 { duration_ms } else { t.duration_ms },
        playing: true,
    }
}

/// Apple's name and photo, replaced by what the user chose in Canto
fn profile_json(db: Option<&LibraryDb>, apple: &(String, String)) -> String {
    let own: (String, String) =
        db.and_then(|d| d.get_kv("own_profile")).and_then(|s| serde_json::from_str(&s).ok()).unwrap_or_default();
    let pick = |own: &String, apple: &String| if own.is_empty() { apple.clone() } else { own.clone() };
    serde_json::json!({
        "name": pick(&own.0, &apple.0),
        "artworkUrl": pick(&own.1, &apple.1),
        "ownName": own.0,
        "ownPhoto": own.1,
        "appleName": apple.0,
    })
    .to_string()
}

/// A message with values in it. The interface translates the text first and fills them in after.
fn say(text: &str, values: &[&str]) -> String {
    serde_json::json!({ "text": text, "values": values }).to_string()
}

fn unix_ms() -> u64 {
    std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map_or(0, |d| d.as_millis() as u64)
}

/// Shown until MusicKit says what the station is playing
fn radio_placeholder() -> Track {
    Track {
        id: String::new(),
        title: "Radyo".into(),
        artist: "Apple Music".into(),
        album: String::new(),
        album_id: String::new(),
        track_number: 0,
        disc_number: 0,
        duration_ms: 0,
        year: 0,
        genre: String::new(),
        artwork_url: String::new(),
        source: TrackSource::AppleMusic,
        file_path: None,
        apple_id: None,
        preview_url: None,
        artist_id: None,
        quality_badge: String::new(),
        is_lossless: false,
        is_hi_res: false,
        is_atmos: false,
        is_explicit: false,
        is_favorite: false,
        palette: canto_core::default_palette_for_seed("radyo"),
        queued: String::new(),
    }
}

pub struct CantoBackendRust {
    is_playing: bool,
    position_ms: i64,
    duration_ms: i64,
    /// Where the volume line stands, 0 to 1
    volume: f64,
    /// What that makes of the sound's amplitude
    gain: f64,
    /// The level to come back to from silence
    unmute_to: f64,
    shuffle_enabled: bool,
    autoplay_enabled: bool,
    repeat_mode: i32,
    reduced_motion: bool,
    playback_engine: QString,
    current_track_json: QString,
    tracks_json: QString,
    albums_json: QString,
    playlists_json: QString,
    queue_json: QString,
    history_json: QString,
    lyrics_json: QString,
    eq_state_json: QString,
    search_results_json: QString,
    charts_json: QString,
    recommendations_json: QString,
    recent_played_json: QString,
    active_album_detail_json: QString,
    active_playlist_detail_json: QString,
    active_artist_detail_json: QString,
    apple_signed_in: bool,
    apple_storefront: QString,
    apple_dev_token: QString,
    apple_user_token: QString,
    apple_authorize_url: QString,
    apple_command_json: QString,
    apple_next_json: QString,
    audible: bool,
    status_message: QString,
    active_audio_badge: QString,
    local_track_count: i32,
    pins_json: QString,
    smart_playlists_json: QString,
    settings_json: QString,
    web_pages_json: QString,
    link_target_json: QString,
    explicit_blocked: bool,
    profile_json: QString,
    detail_shelves_json: QString,
    folders_json: QString,
    credits_json: QString,
    see_all_json: QString,
    offline_folder: QString,
    queue_title: QString,
    listening_json: QString,
    /// The row of the listening history that the playing song extends
    current_play: Option<i64>,
    /// When the playing song began, so skipping ahead does not count as listening
    song_began: u64,
    stop_after_song: bool,
    /// Name and photo at Apple
    apple_profile: (String, String),
    /// Joining a friend: when their song started (unix seconds)
    join_start: Option<u64>,
    /// Where the next song to start begins; used up by it
    start_at: i64,
    /// Apple's player has already moved on to the song that is being shown
    already_playing: bool,
    saved_at_ms: u64,
    checked_leftovers: bool,
    started: u64,
    web_pages: serde_json::Map<String, serde_json::Value>,
    radio_active: bool,
    volume_changed: Option<std::time::Instant>,
    window_blur: bool,
    drm_ready: bool,
    autostart: bool,
    open_links: bool,
    links_available: bool,
    scan_folders_json: QString,
    update_json: QString,
    release_notes: QString,
    just_updated: bool,
    update: Option<updater::Update>,
    /// When updates were last looked for
    update_checked: u64,

    db: Option<LibraryDb>,
    audio: LocalAudioEngine,
    tracks: Vec<Track>,
    catalog_tracks: Vec<Track>,
    playlists: Vec<Playlist>,
    pins: Vec<PinnedItem>,
    smart_playlists: Vec<SmartPlaylist>,
    settings: AppSettings,
    scrobbled_current: bool,
    discord_rpc: DiscordRpcBridge,
    autoplay_in_flight_seed: String,
    queue: Vec<Track>,
    queue_index: usize,
    history: Vec<Track>,
    current_track: Option<Track>,
    restored_not_started: bool,
    lyrics_track_id: String,
    /// Lyrics of the last songs and of the next one, as the interface takes them
    lyrics_ready: std::collections::VecDeque<(String, String)>,
    search_query: String,
    detail_request: String,
    detail_from_cache: bool,
    /// When each page was last asked for
    fetched_at: std::collections::HashMap<String, u64>,
    /// Web pages fetched since the start; older ones are shown but fetched again
    fresh_pages: std::collections::HashSet<String>,
    eq_state: EqState,
    apple_session: AppleSession,
    cmd_seq: u64,
    bg_tx: Sender<BgEvent>,
    bg_rx: Receiver<BgEvent>,
    media_bridge: OsMediaBridge,
    media_rx: Receiver<OsMediaAction>,
}

impl Default for CantoBackendRust {
    fn default() -> Self {
        let (bg_tx, bg_rx) = mpsc::channel();
        let (media_tx, media_rx) = mpsc::channel();
        let mut media_bridge = OsMediaBridge::new(media_tx);
        let db = LibraryDb::open_default().ok();
        let audio = LocalAudioEngine::new();

        let tracks = db.as_ref().and_then(|d| d.list_tracks().ok()).unwrap_or_default();
        let playlists = db.as_ref().and_then(|d| d.list_playlists().ok()).unwrap_or_default();
        let eq_state = db.as_ref().map(|d| d.load_eq()).unwrap_or_default();
        let apple_session = db.as_ref().map(|d| d.load_apple_session()).unwrap_or_default();
        let pins = db.as_ref().map(|d| d.load_pins()).unwrap_or_default();
        let smart_playlists = db.as_ref().map(|d| d.load_smart_playlists()).unwrap_or_else(default_smart_playlists);
        let settings = db.as_ref().map(|d| d.load_settings()).unwrap_or_default();
        let prefs = db.as_ref().map(|d| d.load_player_prefs()).unwrap_or_default();
        audio.set_volume(prefs.volume as f32);
        media_bridge.update_volume(level_of(prefs.volume));
        let discord_rpc = DiscordRpcBridge::new(settings.discord_rpc_enabled);

        audio.set_eq_enabled(eq_state.enabled);
        let mut gains = [0.0f32; 10];
        for (i, b) in eq_state.bands.iter().take(10).enumerate() {
            gains[i] = b.gain_db;
        }
        audio.set_eq_gains(gains);

        // Background startup: fetch MusicKit web dev token -> load live Apple Music Top Charts immediately!
        {
            let tx_tok = bg_tx.clone();
            let sf =
                if apple_session.storefront.is_empty() { "tr".to_string() } else { apple_session.storefront.clone() };
            let existing_ut = apple_session.music_user_token.clone();
            let signed_in = apple_session.signed_in;
            runtime().spawn(async move {
                let client = AppleMusicClient::new();
                if let Ok(tok) = client.fetch_web_developer_token().await {
                    let url = AppleMusicClient::build_authorize_url(&tok);
                    let _ = tx_tok.send(BgEvent::AppleAuthUrlReady { dev_token: tok.clone(), authorize_url: url });
                    if let Ok(charts) = client.fetch_charts(&tok, &sf).await {
                        let _ = tx_tok.send(BgEvent::ChartsReady(charts));
                    }
                    if signed_in && !existing_ut.is_empty() {
                        if let Ok((name, art)) = client.fetch_profile(&tok, &existing_ut).await {
                            let _ = tx_tok.send(BgEvent::Profile(name, art));
                        }
                        let home = async {
                            if let Ok(recs) = client.fetch_recommendations(&tok, &existing_ut, &sf).await {
                                let _ = tx_tok.send(BgEvent::RecommendationsReady(recs));
                            }
                            if let Ok(recent) = client.fetch_recent_played_tracks(&tok, &existing_ut, &sf).await {
                                let _ = tx_tok.send(BgEvent::RecentPlayedReady(recent));
                            }
                        };
                        tokio::join!(home, load_library(&client, &tok, &existing_ut, &tx_tok, true));
                    }
                }
            });
        }

        // Background scan of ~/Music + saved folders
        if let Some(d) = &db {
            let art_dir = d.artwork_cache_dir();
            let tx = bg_tx.clone();
            let existing_folders = d.load_scan_folders();
            std::thread::spawn(move || {
                let mut dirs_to_scan: Vec<PathBuf> = existing_folders.into_iter().map(PathBuf::from).collect();
                if let Some(user_dirs) = directories::UserDirs::new() {
                    if let Some(music_dir) = user_dirs.audio_dir() {
                        let p = music_dir.to_path_buf();
                        if !dirs_to_scan.contains(&p) {
                            dirs_to_scan.push(p);
                        }
                    }
                }
                let mut found = Vec::new();
                for folder in &dirs_to_scan {
                    found.extend(scan_music_directory(folder, &art_dir));
                }
                if !found.is_empty() {
                    let count = found.len();
                    let _ = tx.send(BgEvent::ScannedLocal(found, say("%1 local songs scanned", &[&count.to_string()])));
                }
            });
        }

        let albums = LibraryDb::build_albums(&tracks);
        let local_count = tracks.iter().filter(|t| t.source == TrackSource::Local).count() as i32;

        let tracks_json = serde_json::to_string(&tracks).unwrap_or_else(|_| "[]".into());
        let albums_json = serde_json::to_string(&albums).unwrap_or_else(|_| "[]".into());
        let playlists_json = serde_json::to_string(&playlists).unwrap_or_else(|_| "[]".into());
        let eq_state_json = serde_json::to_string(&eq_state).unwrap_or_else(|_| "{}".into());
        let pins_json = serde_json::to_string(&pins).unwrap_or_else(|_| "[]".into());
        let smart_playlists_json = serde_json::to_string(&smart_playlists).unwrap_or_else(|_| "[]".into());
        let settings_json = serde_json::to_string(&settings).unwrap_or_else(|_| "{}".into());

        let last_track = db.as_ref().and_then(|d| d.load_last_track());
        let kept = |key: &str| db.as_ref().and_then(|d| d.get_kv(key));
        let kept_page = |key: &str| db.as_ref().and_then(|d| d.cached_page(key));
        let last_id = last_track.as_ref().map(|t| t.id.clone()).unwrap_or_default();
        let last_position = kept("last_position")
            .and_then(|s| serde_json::from_str::<(String, i64)>(&s).ok())
            .filter(|(id, _)| *id == last_id)
            .map_or(0, |(_, ms)| ms);
        // Current song first, then what was to follow
        let last_queue: Vec<Track> = kept("last_queue")
            .and_then(|s| serde_json::from_str::<Vec<Track>>(&s).ok())
            .filter(|q| q.first().is_some_and(|t| t.id == last_id))
            .unwrap_or_default();
        let links = system::open_links();
        let folders_json =
            db.as_ref().and_then(|d| serde_json::to_string(&d.load_scan_folders()).ok()).unwrap_or_else(|| "[]".into());
        let just_updated = kept("last_version").is_some_and(|v| v != updater::CURRENT);
        if let Some(d) = db.as_ref() {
            let _ = d.set_kv("last_version", updater::CURRENT);
        }
        let own_profile_json = profile_json(db.as_ref(), &Default::default());
        let last_track_json =
            last_track.as_ref().and_then(|t| serde_json::to_string(t).ok()).unwrap_or_else(|| "{}".into());
        let last_dur_ms = last_track.as_ref().map(|t| t.duration_ms as i64).unwrap_or(0);
        let last_engine = last_track
            .as_ref()
            .map(|t| if t.source == TrackSource::AppleMusic { "apple" } else { "local" })
            .unwrap_or("local");

        Self {
            is_playing: false,
            position_ms: last_position,
            duration_ms: last_dur_ms,
            volume: level_of(prefs.volume),
            gain: prefs.volume,
            unmute_to: prefs.unmute_to,
            shuffle_enabled: prefs.shuffle,
            autoplay_enabled: prefs.autoplay,
            repeat_mode: prefs.repeat,
            reduced_motion: prefs.reduced_motion,
            playback_engine: QString::from(last_engine),
            current_track_json: QString::from(&last_track_json),
            tracks_json: QString::from(&tracks_json),
            albums_json: QString::from(&albums_json),
            playlists_json: QString::from(&playlists_json),
            queue_json: QString::from(
                &serde_json::to_string(last_queue.get(1..).unwrap_or_default()).unwrap_or_else(|_| "[]".into()),
            ),
            history_json: QString::from("[]"),
            lyrics_json: QString::from("{\"synced\":false,\"lines\":[],\"plain\":\"\",\"sourceLabel\":\"\"}"),
            eq_state_json: QString::from(&eq_state_json),
            search_results_json: QString::from("{\"query\":\"\",\"tracks\":[],\"albums\":[],\"playlists\":[]}"),
            charts_json: QString::from(&kept_page("charts").unwrap_or_else(|| {
                "{\"storefront\":\"tr\",\"topSongs\":[],\"topAlbums\":[],\"topPlaylists\":[]}".into()
            })),
            recommendations_json: QString::from(&kept_page("home").unwrap_or_else(|| "[]".into())),
            recent_played_json: QString::from("[]"),
            active_album_detail_json: QString::from("{\"loading\":false,\"album\":{},\"tracks\":[]}"),
            active_playlist_detail_json: QString::from("{\"loading\":false,\"playlist\":{},\"tracks\":[]}"),
            active_artist_detail_json: QString::from("{\"loading\":false,\"artist\":{}}"),
            apple_signed_in: apple_session.signed_in,
            apple_storefront: QString::from(&apple_session.storefront),
            apple_dev_token: QString::from(&apple_session.developer_token),
            apple_user_token: QString::from(&apple_session.music_user_token),
            apple_authorize_url: QString::from(""),
            apple_command_json: QString::from("{}"),
            apple_next_json: QString::from("null"),
            audible: false,
            status_message: QString::from(""),
            active_audio_badge: QString::from("Rust Hi-Res Audio"),
            local_track_count: local_count,
            pins_json: QString::from(&pins_json),
            smart_playlists_json: QString::from(&smart_playlists_json),
            settings_json: QString::from(&settings_json),
            window_blur: std::env::var_os("CANTO_WINDOW_BLUR").is_some(),
            drm_ready: std::env::var_os("CANTO_DRM").is_some(),
            autostart: system::autostart(),
            open_links: links == Some(true),
            links_available: links.is_some(),
            scan_folders_json: QString::from(&folders_json),
            update_json: QString::from("{\"status\":\"idle\"}"),
            release_notes: QString::from(&updater::release_notes()),
            just_updated,
            update: None,
            update_checked: 0,
            web_pages_json: QString::from("{}"),
            link_target_json: QString::from("{}"),
            explicit_blocked: false,
            profile_json: QString::from(&own_profile_json),
            detail_shelves_json: QString::from("{}"),
            folders_json: QString::from(&kept("playlist_folders").unwrap_or_else(|| "[]".into())),
            credits_json: QString::from("{}"),
            see_all_json: QString::from("{}"),
            offline_folder: QString::from(&*offline_folder(&settings).to_string_lossy()),
            queue_title: QString::from(&kept("queue_title").unwrap_or_default()),
            listening_json: QString::from("{}"),
            current_play: None,
            song_began: 0,
            stop_after_song: false,
            apple_profile: Default::default(),
            join_start: None,
            start_at: 0,
            already_playing: false,
            saved_at_ms: 0,
            checked_leftovers: false,
            started: unix_ms(),
            web_pages: serde_json::Map::new(),
            radio_active: false,
            volume_changed: None,
            db,
            audio,
            tracks,
            catalog_tracks: Vec::new(),
            playlists,
            pins,
            smart_playlists,
            settings,
            scrobbled_current: false,
            discord_rpc,
            autoplay_in_flight_seed: String::new(),
            queue: last_queue,
            queue_index: 0,
            history: Vec::new(),
            current_track: last_track.clone(),
            restored_not_started: last_track.is_some(),
            lyrics_track_id: String::new(),
            lyrics_ready: Default::default(),
            search_query: String::new(),
            detail_request: String::new(),
            detail_from_cache: false,
            fetched_at: Default::default(),
            fresh_pages: Default::default(),
            eq_state,
            apple_session,
            cmd_seq: 0,
            bg_tx,
            bg_rx,
            media_bridge,
            media_rx,
        }
    }
}

/// What Apple's player needs to start a song without asking the catalog first
fn song_facts(t: &Track) -> serde_json::Value {
    serde_json::json!({
        "id": t.apple_id, "title": t.title, "artist": t.artist, "album": t.album,
        "ms": t.duration_ms, "art": t.artwork_url, "explicit": t.is_explicit,
    })
}

/// The queue after the playing song: first what the user added, then the album or list, then Autoplay
fn user_part(upcoming: &[Track]) -> usize {
    upcoming.iter().take_while(|t| t.queued == "user").count()
}

fn move_item<T>(items: &mut [T], from: i32, to: i32) {
    let (from, to) = (from as usize, to as usize);
    if from >= items.len() || to >= items.len() {
        return; // also what a negative number turns into
    }
    if from < to {
        items[from..=to].rotate_left(1);
    } else {
        items[to..=from].rotate_right(1);
    }
}

fn simple_shuffle<T>(slice: &mut [T]) {
    let mut seed = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|d| d.as_nanos() as u64)
        .unwrap_or(0x9e3779b97f4a7c15);
    for i in (1..slice.len()).rev() {
        seed = seed.wrapping_mul(6364136223846793005).wrapping_add(1);
        let j = (seed >> 33) as usize % (i + 1);
        slice.swap(i, j);
    }
}

fn patch_detail_rows(json: &str, patch: &TrackMetadataPatch) -> String {
    let Ok(mut page) = serde_json::from_str::<serde_json::Value>(json) else {
        return json.to_string();
    };
    for row in page["tracks"].as_array_mut().into_iter().flatten() {
        if row["id"] == patch.track_id.as_str() {
            for (key, value) in [("title", &patch.title), ("artist", &patch.artist), ("album", &patch.album)] {
                if !value.trim().is_empty() {
                    row[key] = value.trim().into();
                }
            }
        }
    }
    page.to_string()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn moving_in_the_queue() {
        let moved = |from, to| {
            let mut v = vec!['a', 'b', 'c', 'd'];
            move_item(&mut v, from, to);
            v.into_iter().collect::<String>()
        };
        assert_eq!((moved(0, 2), moved(3, 1), moved(2, 2)), ("bcad".into(), "adbc".into(), "abcd".into()));
        assert_eq!((moved(-1, 2), moved(0, 9)), ("abcd".into(), "abcd".to_string()));
    }

    #[test]
    fn patching_metadata_updates_only_the_matching_row() {
        let patch = TrackMetadataPatch {
            track_id: "a".into(),
            title: " Yeni ".into(),
            artist: String::new(),
            album: String::new(),
            genre: String::new(),
            year: 0,
        };
        let out =
            patch_detail_rows(r#"{"tracks":[{"id":"a","title":"x","artist":"s"},{"id":"b","title":"y"}]}"#, &patch);
        let v: serde_json::Value = serde_json::from_str(&out).unwrap();
        assert_eq!(v["tracks"][0]["title"], "Yeni");
        assert_eq!(v["tracks"][0]["artist"], "s");
        assert_eq!(v["tracks"][1]["title"], "y");
    }
}

pub mod api;
pub mod lyrics;
pub mod scrobbler;
pub mod web;

pub use api::{set_turkish, AppleMusicClient, SearchResults};
pub use lyrics::{fetch_synced_lyrics, parse_apple_ttml, parse_lrc};
pub use scrobbler::{scrobble_completed, scrobble_now_playing};
pub use web::{album_stub, listen_start, parse_apple_link, playlist_stub, AppleLink, WebPage};

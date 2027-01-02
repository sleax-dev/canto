use std::sync::mpsc::Sender;
use std::time::Duration;

use souvlaki::{MediaControlEvent, MediaControls, MediaMetadata, MediaPlayback, PlatformConfig};

#[derive(Debug, Clone)]
pub enum OsMediaAction {
    Play,
    Pause,
    Toggle,
    Next,
    Previous,
    Stop,
    Volume(f64),
}

#[cfg(windows)]
extern "C" {
    fn canto_media_window() -> *mut std::ffi::c_void;
}

pub struct OsMediaBridge {
    controls: Option<MediaControls>,
}

impl OsMediaBridge {
    pub fn new(tx: Sender<OsMediaAction>) -> Self {
        #[cfg(windows)]
        // SAFETY: called on the interface thread while the application exists
        let hwnd = Some(unsafe { canto_media_window() });
        #[cfg(not(windows))]
        let hwnd = None;
        let config = PlatformConfig { dbus_name: "canto", display_name: "Canto", hwnd };
        let mut controls = match MediaControls::new(config) {
            Ok(c) => Some(c),
            Err(e) => {
                tracing::warn!("OS media controls unavailable: {e:?}");
                None
            }
        };

        if let Some(c) = controls.as_mut() {
            let _ = c.attach(move |event: MediaControlEvent| {
                let act = match event {
                    MediaControlEvent::Play => Some(OsMediaAction::Play),
                    MediaControlEvent::Pause => Some(OsMediaAction::Pause),
                    MediaControlEvent::Toggle => Some(OsMediaAction::Toggle),
                    MediaControlEvent::Next => Some(OsMediaAction::Next),
                    MediaControlEvent::Previous => Some(OsMediaAction::Previous),
                    MediaControlEvent::Stop => Some(OsMediaAction::Stop),
                    MediaControlEvent::SetVolume(level) => Some(OsMediaAction::Volume(level)),
                    _ => None,
                };
                if let Some(a) = act {
                    let _ = tx.send(a);
                }
            });
        }

        Self { controls }
    }

    pub fn update_metadata(&mut self, title: &str, artist: &str, album: &str, cover_url: &str, duration_ms: u64) {
        // Windows wants the path of a local picture the way it writes paths itself
        #[cfg(windows)]
        let own = canto_core::file_path(cover_url).map(|p| format!("file://{}", p.display()));
        #[cfg(windows)]
        let cover_url = own.as_deref().unwrap_or(cover_url);
        if let Some(c) = self.controls.as_mut() {
            let _ = c.set_metadata(MediaMetadata {
                title: Some(title),
                artist: Some(artist),
                album: Some(album),
                cover_url: if cover_url.is_empty() { None } else { Some(cover_url) },
                duration: if duration_ms > 0 { Some(Duration::from_millis(duration_ms)) } else { None },
            });
        }
    }

    /// Windows has its own mixer for this
    pub fn update_volume(&mut self, _level: f64) {
        #[cfg(target_os = "linux")]
        if let Some(c) = self.controls.as_mut() {
            let _ = c.set_volume(_level);
        }
    }

    pub fn update_playback(&mut self, playing: bool) {
        if let Some(c) = self.controls.as_mut() {
            let state = if playing {
                MediaPlayback::Playing { progress: None }
            } else {
                MediaPlayback::Paused { progress: None }
            };
            let _ = c.set_playback(state);
        }
    }
}

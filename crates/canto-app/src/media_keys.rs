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
}

pub struct OsMediaBridge {
    controls: Option<MediaControls>,
}

impl OsMediaBridge {
    pub fn new(tx: Sender<OsMediaAction>) -> Self {
        let config = PlatformConfig { dbus_name: "canto", display_name: "Canto", hwnd: None };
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

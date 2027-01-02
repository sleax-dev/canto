//! Settings, language, updates and what Canto sets up on the desktop.

use super::*;

impl qobject::CantoBackend {
    pub(super) fn save_prefs(self: Pin<&mut Self>) {
        let prefs = PlayerPrefs {
            volume: *self.as_ref().gain(),
            unmute_to: self.rust().unmute_to,
            shuffle: *self.as_ref().shuffle_enabled(),
            autoplay: *self.as_ref().autoplay_enabled(),
            repeat: *self.as_ref().repeat_mode(),
            reduced_motion: *self.as_ref().reduced_motion(),
        };
        if let Some(db) = self.rust().db.as_ref() {
            let _ = db.save_player_prefs(&prefs);
        }
    }

    pub fn toggle_reduced_motion(mut self: Pin<&mut Self>) {
        let next = !*self.as_ref().reduced_motion();
        self.as_mut().set_reduced_motion(next);
        self.save_prefs();
    }

    pub fn change_autostart(mut self: Pin<&mut Self>, on: bool) {
        if let Err(e) = system::set_autostart(on) {
            tracing::warn!("start at login: {e}");
            self.as_mut().set_status_message(QString::from("This setting could not be changed"));
        }
        self.set_autostart(system::autostart());
    }

    pub fn change_open_links(mut self: Pin<&mut Self>, on: bool) {
        if let Err(e) = system::set_open_links(on) {
            tracing::warn!("open links: {e}");
            self.as_mut().set_status_message(QString::from("This setting could not be changed"));
        }
        self.set_open_links(system::open_links() == Some(true));
    }

    pub(super) fn show_update(mut self: Pin<&mut Self>, status: &str, progress: u8, message: &str) {
        let mut json = self
            .rust()
            .update
            .as_ref()
            .and_then(|u| serde_json::to_value(u).ok())
            .unwrap_or_else(|| serde_json::json!({}));
        json["status"] = status.into();
        json["progress"] = progress.into();
        json["message"] = message.into();
        self.as_mut().set_update_json(QString::from(&json.to_string()));
    }

    pub fn check_for_update(mut self: Pin<&mut Self>, by_hand: bool) {
        self.as_mut().rust_mut().update_checked = unix_ms();
        if by_hand {
            self.as_mut().show_update("checking", 0, "");
        }
        let tx = self.rust().bg_tx.clone();
        runtime().spawn(async move {
            let _ = match updater::check().await {
                Ok(found) => tx.send(BgEvent::UpdateFound(found, by_hand)),
                Err(e) => {
                    tracing::info!("update check: {e}");
                    if !by_hand {
                        return;
                    }
                    tx.send(BgEvent::UpdateFailed(updater::reason(&e)))
                }
            };
        });
    }

    pub fn install_update(mut self: Pin<&mut Self>) {
        let Some(update) = self.rust().update.clone().filter(|u| u.can_install) else { return };
        self.as_mut().show_update("downloading", 0, "");
        let tx = self.rust().bg_tx.clone();
        runtime().spawn(async move {
            let progress = tx.clone();
            let done = updater::install(&update, move |p| {
                let _ = progress.send(BgEvent::UpdateProgress(p));
            });
            let _ = tx.send(match done.await {
                Ok(()) => BgEvent::UpdateInstalled,
                Err(e) => {
                    tracing::warn!("update: {e}");
                    BgEvent::UpdateFailed("The update could not be installed")
                }
            });
        });
    }

    pub fn restart_app(self: Pin<&mut Self>) {
        if let Err(e) = system::start_after_exit() {
            tracing::warn!("restart: {e}");
        }
    }

    pub fn save_settings(mut self: Pin<&mut Self>, settings_json: &QString) {
        let Ok(mut next) = serde_json::from_str::<AppSettings>(&settings_json.to_string()) else {
            return;
        };
        next.onboarded = self.rust().settings.onboarded;
        let other_language = next.language != self.rust().settings.language;
        let out_str = {
            let pos = *self.as_ref().position_ms() as u64;
            let dur = *self.as_ref().duration_ms() as u64;
            let playing = *self.as_ref().is_playing();
            let mut rust = self.as_mut().rust_mut();
            let rpc_en = next.discord_rpc_enabled;
            rust.discord_rpc.set_enabled(rpc_en);
            if rpc_en && playing {
                if let Some(cur) = rust.current_track.as_ref() {
                    rust.discord_rpc.update(presence(cur, &next, &rust.apple_session.storefront, pos, dur));
                }
            }
            rust.settings = next;
            if let Some(db) = rust.db.as_ref() {
                let _ = db.save_settings(&rust.settings);
            }
            serde_json::to_string(&rust.settings).unwrap_or_else(|_| "{}".into())
        };
        self.as_mut().set_settings_json(QString::from(&out_str));
        let folder = offline_folder(&self.rust().settings);
        self.as_mut().set_offline_folder(QString::from(&*folder.to_string_lossy()));
        if other_language {
            self.change_language();
        }
    }

    /// Apple answers in the language of the interface, so what it sent before is fetched again
    pub(super) fn change_language(mut self: Pin<&mut Self>) {
        crate::apply_language(&self.rust().settings.language);
        if let Some(db) = self.rust().db.as_ref() {
            let _ = db.forget_pages();
        }
        let paths: Vec<String> = {
            let mut rust = self.as_mut().rust_mut();
            rust.fetched_at.clear();
            rust.fresh_pages.clear();
            std::mem::take(&mut rust.web_pages).into_iter().map(|(path, _)| path).collect()
        };
        for path in paths {
            self.as_mut().load_web_page(&QString::from(&path));
        }
        let Some((dt, ut, sf)) = self.catalog_access() else { return };
        let tx = self.rust().bg_tx.clone();
        runtime().spawn(async move {
            let client = AppleMusicClient::new();
            if let Ok(charts) = client.fetch_charts(&dt, &sf).await {
                let _ = tx.send(BgEvent::ChartsReady(charts));
            }
            if let Ok(recs) = client.fetch_recommendations(&dt, &ut, &sf).await {
                let _ = tx.send(BgEvent::RecommendationsReady(recs));
            }
        });
    }
}

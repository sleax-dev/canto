//! Signing in and out, and the name and photo shown in Canto.

use super::*;

impl qobject::CantoBackend {
    /// What every request to Apple needs. Tokens are empty before the start has finished or signed out.
    pub(super) fn access(&self) -> Access {
        let r = self.rust();
        Access {
            dt: r.apple_session.developer_token.clone(),
            ut: r.apple_session.music_user_token.clone(),
            sf: r.apple_session.storefront.clone(),
            tx: r.bg_tx.clone(),
        }
    }

    /// Developer token, user token (may be empty) and storefront
    pub(super) fn catalog_access(&self) -> Option<(String, String, String)> {
        let a = &self.rust().apple_session;
        (!a.developer_token.is_empty())
            .then(|| (a.developer_token.clone(), a.music_user_token.clone(), a.storefront.clone()))
    }

    /// Tokens for writing to the Apple library; None when signed out
    pub(super) fn apple_tokens(&self) -> Option<(String, String)> {
        let a = &self.rust().apple_session;
        (!a.developer_token.is_empty() && !a.music_user_token.is_empty())
            .then(|| (a.developer_token.clone(), a.music_user_token.clone()))
    }

    /// The address of Apple's sign-in page; empty until the developer token is there
    pub fn prepare_apple_sign_in(self: Pin<&mut Self>) {
        if !self.apple_authorize_url().is_empty() {
            return;
        }
        let tx = self.rust().bg_tx.clone();
        runtime().spawn(async move {
            let event = match AppleMusicClient::new().fetch_web_developer_token().await {
                Ok(dev_token) => BgEvent::AppleAuthUrlReady {
                    authorize_url: AppleMusicClient::build_authorize_url(&dev_token),
                    dev_token,
                },
                Err(e) => {
                    tracing::warn!("developer token: {e}");
                    BgEvent::Status("Apple Music is not reachable. Check your connection".into())
                }
            };
            let _ = tx.send(event);
        });
    }

    pub fn complete_apple_sign_in(
        mut self: Pin<&mut Self>,
        dev_token: &QString,
        user_token: &QString,
        storefront: &QString,
    ) {
        let dt = dev_token.to_string().trim().to_string();
        let ut = user_token.to_string().trim().to_string();
        let sf = storefront.to_string().trim().to_string();
        let sf_clean = if sf.is_empty() { "tr".to_string() } else { sf };

        {
            let mut rust = self.as_mut().rust_mut();
            rust.apple_session = AppleSession {
                signed_in: !ut.is_empty() && !dt.is_empty(),
                storefront: sf_clean.clone(),
                developer_token: dt.clone(),
                music_user_token: ut.clone(),
                display_name: "Apple Music".to_string(),
            };
            if let Some(db) = rust.db.as_ref() {
                let _ = db.save_apple_session(&rust.apple_session);
            }
        }
        let signed = !ut.is_empty() && !dt.is_empty();
        self.as_mut().set_apple_signed_in(signed);
        self.as_mut().set_apple_dev_token(QString::from(&dt));
        self.as_mut().set_apple_user_token(QString::from(&ut));
        self.as_mut().set_apple_storefront(QString::from(&sf_clean));

        if signed {
            self.sync_apple_library();
        }
    }

    /// Takes everything out that came from an account
    pub(super) fn clear_apple_library(&self) {
        let _ = self.rust().bg_tx.send(BgEvent::Library {
            account: String::new(),
            quiet: true,
            tracks: Some(Vec::new()),
            playlists: Some(Vec::new()),
            favorites: Some(Vec::new()),
        });
    }

    pub fn sign_out_apple(mut self: Pin<&mut Self>) {
        let dev_keep = self.rust().apple_session.developer_token.clone();
        {
            let mut rust = self.as_mut().rust_mut();
            rust.apple_session = AppleSession { developer_token: dev_keep, ..Default::default() };
            if let Some(db) = rust.db.as_ref() {
                let _ = db.save_apple_session(&rust.apple_session);
            }
        }
        // The next account must not start with this one's library
        if let Some(db) = self.rust().db.as_ref() {
            let _ = db.forget_pages();
        }
        self.as_mut().rust_mut().fetched_at.clear();
        self.clear_apple_library();
        self.as_mut().rust_mut().apple_profile = Default::default();
        self.as_mut().save_profile(&QString::from(""), &QString::from(""));
        self.as_mut().set_recent_played_json(QString::from("[]"));
        self.as_mut().set_apple_signed_in(false);
        self.as_mut().set_apple_user_token(QString::from(""));
        self.as_mut().set_recommendations_json(QString::from("[]"));
        self.as_mut().set_folders_json(QString::from("[]"));
        if let Some(db) = self.rust().db.as_ref() {
            let _ = db.set_kv("playlist_folders", "[]");
        }
        self.as_mut().forget_apple_playback();
        self.set_status_message(QString::from("Signed out of your Apple Account"));
    }

    pub(super) fn refresh_profile(mut self: Pin<&mut Self>) {
        let json = profile_json(self.rust().db.as_ref(), &self.rust().apple_profile);
        self.as_mut().set_profile_json(QString::from(&json));
    }

    /// Where the interface should write the cropped picture
    pub fn new_profile_photo_path(&self) -> QString {
        let path = self.rust().db.as_ref().and_then(|d| d.new_profile_photo_path());
        QString::from(&path.map(|p| p.to_string_lossy().into_owned()).unwrap_or_default())
    }

    /// Only for this computer; empty means Apple's own
    pub fn save_profile(mut self: Pin<&mut Self>, name: &QString, photo: &QString) {
        let name: String = name.to_string().trim().chars().take(60).collect();
        let photo = photo.to_string();
        if let Some(db) = self.rust().db.as_ref() {
            let old: (String, String) =
                db.get_kv("own_profile").and_then(|s| serde_json::from_str(&s).ok()).unwrap_or_default();
            let _ = db.set_kv("own_profile", &serde_json::json!([name, photo]).to_string());
            if let Some(file) = file_path(&old.1).filter(|_| old.1 != photo) {
                db.remove_profile_photo(&file);
            }
        }
        self.as_mut().refresh_profile();
    }

    pub fn finish_onboarding(mut self: Pin<&mut Self>) {
        let json = {
            let mut rust = self.as_mut().rust_mut();
            rust.settings.onboarded = true;
            if let Some(db) = rust.db.as_ref() {
                let _ = db.save_settings(&rust.settings);
            }
            serde_json::to_string(&rust.settings).unwrap_or_else(|_| "{}".into())
        };
        self.as_mut().set_settings_json(QString::from(&json));
    }
}

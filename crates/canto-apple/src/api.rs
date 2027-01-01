use anyhow::{bail, Result};
use std::sync::atomic::{AtomicBool, Ordering};

use base64::Engine;
use reqwest::header::{HeaderMap, HeaderValue, AUTHORIZATION, ORIGIN, REFERER};
use serde_json::Value;

use canto_core::{
    default_palette_for_seed, Album, ArtistDetail, ArtistRef, CatalogCharts, HomeShelf, Playlist, PlaylistFolder,
    Track, TrackSource,
};

const AMP_API_BASE: &str = "https://amp-api.music.apple.com";
/// Apple's name for the top level of the playlists
const ROOT_FOLDER: &str = "p.playlistsroot";

#[derive(Debug, Default)]
pub struct SearchResults {
    /// Songs, artists, albums and playlists mixed, each with a `kind`
    pub top: Vec<Value>,
    pub tracks: Vec<Track>,
    pub albums: Vec<Album>,
    pub playlists: Vec<Playlist>,
    pub artists: Vec<ArtistRef>,
}

/// Turkish names where the storefront offers them; elsewhere its own default language
static TURKISH: AtomicBool = AtomicBool::new(false);

/// The language of the interface; Apple's titles follow it where the country's store has it
pub fn set_turkish(on: bool) {
    TURKISH.store(on, Ordering::Relaxed);
}

pub(crate) fn lang(storefront: &str) -> &'static str {
    match (storefront, TURKISH.load(Ordering::Relaxed)) {
        ("tr", true) => "l=tr",
        ("tr", false) => "l=en-GB",
        _ => "l=",
    }
}

pub struct AppleMusicClient {
    http: reqwest::Client,
    /// Where the library lives; only tests change it
    base: String,
}

fn connect() -> reqwest::Client {
    reqwest::Client::builder()
        .user_agent(
            "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0.0.0 Safari/537.36",
        )
        .pool_idle_timeout(std::time::Duration::from_secs(300))
        .http2_keep_alive_interval(std::time::Duration::from_secs(30)) // notices a connection that died in standby
        .connect_timeout(std::time::Duration::from_secs(10))
        .read_timeout(std::time::Duration::from_secs(20))
        .build()
        .expect("build reqwest client")
}

impl AppleMusicClient {
    /// Every request shares the same connections: a new one for each would cost a handshake every time
    pub fn new() -> Self {
        static SHARED: std::sync::LazyLock<reqwest::Client> = std::sync::LazyLock::new(connect);
        // Each test has a runtime of its own, and connections belong to the runtime that opened them
        let http = if cfg!(test) { connect() } else { SHARED.clone() };
        Self { http, base: AMP_API_BASE.into() }
    }

    pub async fn fetch_web_developer_token(&self) -> Result<String> {
        let html = self.http.get("https://music.apple.com/us/new").send().await?.error_for_status()?.text().await?;

        let mut js_paths: Vec<String> = Vec::new();
        for chunk in html.split("src=\"").skip(1) {
            if let Some(end) = chunk.find('"') {
                let path = &chunk[..end];
                if path.contains("/assets/index") && path.ends_with(".js") {
                    js_paths.push(path.to_string());
                }
            }
        }
        for chunk in html.split("href=\"").skip(1) {
            if let Some(end) = chunk.find('"') {
                let path = &chunk[..end];
                if path.contains("/assets/index") && path.ends_with(".js") && !js_paths.contains(&path.to_string()) {
                    js_paths.push(path.to_string());
                }
            }
        }

        for path in js_paths {
            let full_url = if path.starts_with("http") { path } else { format!("https://music.apple.com{path}") };
            if let Ok(resp) = self.http.get(&full_url).send().await {
                if let Ok(js) = resp.text().await {
                    if let Some(tok) = extract_es256_jwt(&js) {
                        return Ok(tok);
                    }
                }
            }
        }
        bail!("Could not locate MusicKit web developer token")
    }

    pub fn build_authorize_url(dev_token: &str) -> String {
        let third_party = serde_json::json!({
            "thirdPartyIconURL": "",
            "thirdPartyName": "Canto",
            "thirdPartyParameters": {},
            "thirdPartyToken": dev_token,
        });
        let encoded_a = base64::engine::general_purpose::STANDARD.encode(third_party.to_string().as_bytes());
        format!(
            "https://authorize.music.apple.com/woa?app=music&p=subscribe&a={}&referrer={}",
            urlencoding::encode(&encoded_a),
            urlencoding::encode("https://music.apple.com/"),
        )
    }

    fn build_headers(&self, dev_token: &str, user_token: &str) -> Result<HeaderMap> {
        let mut h = HeaderMap::new();
        h.insert(AUTHORIZATION, HeaderValue::from_str(&format!("Bearer {}", dev_token.trim()))?);
        if !user_token.trim().is_empty() {
            h.insert("Music-User-Token", HeaderValue::from_str(user_token.trim())?);
        }
        h.insert(ORIGIN, HeaderValue::from_static("https://music.apple.com"));
        h.insert(REFERER, HeaderValue::from_static("https://music.apple.com/"));
        Ok(h)
    }

    pub async fn download_preview_bytes(&self, url: &str) -> Result<Vec<u8>> {
        let bytes = self.http.get(url).send().await?.error_for_status()?.bytes().await?;
        Ok(bytes.to_vec())
    }

    pub(crate) async fn get_text(&self, url: &str) -> Result<String> {
        Ok(self.http.get(url).send().await?.error_for_status()?.text().await?)
    }

    /// Name and photo of the signed-in account; both can be empty
    pub async fn fetch_profile(&self, dev: &str, user: &str) -> Result<(String, String)> {
        let resp: Value = self
            .http
            .get(format!("{AMP_API_BASE}/v1/me/social/profile"))
            .headers(self.build_headers(dev, user)?)
            .send()
            .await?
            .error_for_status()?
            .json()
            .await?;
        let a = &resp["data"][0]["attributes"];
        Ok((a["name"].as_str().unwrap_or("").to_string(), resolve_artwork_url(&a["artwork"], 120)))
    }

    /// Look up catalog songs by id, in the order given
    pub async fn fetch_songs(
        &self,
        dev_token: &str,
        user_token: &str,
        storefront: &str,
        ids: &[String],
    ) -> Result<Vec<Track>> {
        let headers = self.build_headers(dev_token, user_token)?;
        let url = format!(
            "{AMP_API_BASE}/v1/catalog/{storefront}/songs?include=artists&{}&ids={}",
            lang(storefront),
            ids.join(",")
        );
        let resp: Value = self.http.get(url).headers(headers).send().await?.error_for_status()?.json().await?;
        Ok(resp["data"].as_array().map(|a| a.iter().filter_map(parse_apple_track).collect()).unwrap_or_default())
    }

    /// First artist of a catalog song or album (`kind` is "songs" or "albums")
    pub async fn fetch_artist_id_of(&self, dev_token: &str, storefront: &str, kind: &str, id: &str) -> Result<String> {
        let headers = self.build_headers(dev_token, "")?;
        let url = format!("{AMP_API_BASE}/v1/catalog/{storefront}/{kind}/{id}/artists");
        let resp: Value = self.http.get(url).headers(headers).send().await?.error_for_status()?.json().await?;
        resp["data"][0]["id"].as_str().map(str::to_string).ok_or_else(|| anyhow::anyhow!("No artist"))
    }

    /// Catalog album a song belongs to
    pub async fn fetch_song_album_id(&self, dev_token: &str, storefront: &str, song_id: &str) -> Result<String> {
        let headers = self.build_headers(dev_token, "")?;
        let url = format!("{AMP_API_BASE}/v1/catalog/{storefront}/songs/{song_id}?include=albums");
        let resp: Value = self.http.get(url).headers(headers).send().await?.error_for_status()?.json().await?;
        resp["data"][0]["relationships"]["albums"]["data"][0]["id"]
            .as_str()
            .map(str::to_string)
            .ok_or_else(|| anyhow::anyhow!("Song has no album"))
    }

    /// Fetch live Apple Music Top Charts (songs, albums, editorial playlists) for a storefront
    pub async fn fetch_charts(&self, dev_token: &str, storefront: &str) -> Result<CatalogCharts> {
        if dev_token.trim().is_empty() {
            bail!("Developer token required");
        }
        let headers = self.build_headers(dev_token, "")?;
        let sf = if storefront.is_empty() { "tr" } else { storefront };
        let url = format!(
            "{AMP_API_BASE}/v1/catalog/{sf}/charts?types=songs,albums,playlists&limit=24&include%5Bsongs%5D=artists&include%5Balbums%5D=artists&{}",
            lang(sf)
        );
        let resp: Value = self.http.get(url).headers(headers).send().await?.error_for_status()?.json().await?;

        let mut top_songs = Vec::new();
        if let Some(arr) =
            resp["results"]["songs"].as_array().and_then(|c| c.first()).and_then(|c| c["data"].as_array())
        {
            for item in arr {
                if let Some(t) = parse_apple_track(item) {
                    top_songs.push(t);
                }
            }
        }

        let mut top_albums = Vec::new();
        if let Some(arr) =
            resp["results"]["albums"].as_array().and_then(|c| c.first()).and_then(|c| c["data"].as_array())
        {
            for item in arr {
                if let Some(a) = parse_apple_album(item) {
                    top_albums.push(a);
                }
            }
        }

        let mut top_playlists = Vec::new();
        if let Some(arr) =
            resp["results"]["playlists"].as_array().and_then(|c| c.first()).and_then(|c| c["data"].as_array())
        {
            for item in arr {
                if let Some(p) = parse_apple_playlist(item) {
                    top_playlists.push(p);
                }
            }
        }

        Ok(CatalogCharts { storefront: sf.to_string(), top_songs, top_albums, top_playlists })
    }

    /// Fetch full catalog album detail with complete tracklist
    pub async fn fetch_album_detail(
        &self,
        dev_token: &str,
        user_token: &str,
        storefront: &str,
        album_id: &str,
    ) -> Result<(Album, Vec<Track>)> {
        let headers = self.build_headers(dev_token, user_token)?;
        let raw_id = album_id.strip_prefix("am_alb_").unwrap_or(album_id);
        let sf = if storefront.is_empty() { "tr" } else { storefront };
        let url = format!(
            "{AMP_API_BASE}/v1/catalog/{sf}/albums/{raw_id}?include=tracks,artists&include%5Bsongs%5D=artists&{}",
            lang(sf)
        );
        let resp: Value = self.http.get(url).headers(headers).send().await?.error_for_status()?.json().await?;

        let item = resp["data"].as_array().and_then(|a| a.first()).ok_or_else(|| anyhow::anyhow!("Album not found"))?;
        let album = parse_apple_album(item).ok_or_else(|| anyhow::anyhow!("Failed to parse album"))?;

        let mut tracks = Vec::new();
        if let Some(arr) = item["relationships"]["tracks"]["data"].as_array() {
            for t_item in arr {
                if let Some(mut t) = parse_apple_track(t_item) {
                    t.album_id = album.id.clone();
                    if t.artwork_url.is_empty() {
                        t.artwork_url = album.artwork_url.clone();
                    }
                    tracks.push(t);
                }
            }
        }
        Ok((album, tracks))
    }

    /// Fetch full catalog or library playlist detail with tracklist
    pub async fn fetch_playlist_detail(
        &self,
        dev_token: &str,
        user_token: &str,
        storefront: &str,
        playlist_id: &str,
    ) -> Result<(Playlist, Vec<Track>)> {
        let headers = self.build_headers(dev_token, user_token)?;
        let raw_id = playlist_id.strip_prefix("am_pl_").unwrap_or(playlist_id);
        let sf = if storefront.is_empty() { "tr" } else { storefront };
        let is_lib = raw_id.starts_with("p.");
        let url = if is_lib && !user_token.trim().is_empty() {
            format!("{AMP_API_BASE}/v1/me/library/playlists/{raw_id}?include=tracks&include%5Blibrary-songs%5D=catalog")
        } else {
            format!(
                "{AMP_API_BASE}/v1/catalog/{sf}/playlists/{raw_id}?include=tracks&include%5Bsongs%5D=artists&{}",
                lang(sf)
            )
        };
        let resp: Value = self.http.get(url).headers(headers).send().await?.error_for_status()?.json().await?;

        let item =
            resp["data"].as_array().and_then(|a| a.first()).ok_or_else(|| anyhow::anyhow!("Playlist not found"))?;
        let mut pl = parse_apple_playlist(item).ok_or_else(|| anyhow::anyhow!("Failed to parse playlist"))?;

        let mut tracks = Vec::new();
        if let Some(arr) = item["relationships"]["tracks"]["data"].as_array() {
            for t_item in arr {
                if let Some(t) = parse_apple_track(t_item) {
                    tracks.push(t);
                }
            }
        }
        // The included list stops at 100
        if is_lib && tracks.len() >= 100 {
            tracks = self.fetch_library_playlist_tracks(dev_token, user_token, raw_id).await?;
        }
        pl.track_ids = tracks.iter().map(|t| t.id.clone()).collect();
        Ok((pl, tracks))
    }

    /// Fetch Apple Music Artist page (top songs + albums + bio)
    pub async fn fetch_artist_detail(
        &self,
        dev_token: &str,
        user_token: &str,
        storefront: &str,
        artist_id: &str,
    ) -> Result<ArtistDetail> {
        let headers = self.build_headers(dev_token, user_token)?;
        let sf = if storefront.is_empty() { "tr" } else { storefront };
        let url = format!(
            "{AMP_API_BASE}/v1/catalog/{sf}/artists/{artist_id}?views=top-songs,latest-release&include=albums&extend=editorialArtwork,hero&{}",
            lang(sf)
        );
        let resp: Value = self.http.get(url).headers(headers).send().await?.error_for_status()?.json().await?;

        let item =
            resp["data"].as_array().and_then(|a| a.first()).ok_or_else(|| anyhow::anyhow!("Artist not found"))?;
        let attrs = &item["attributes"];
        let name = attrs["name"].as_str().unwrap_or("Artist").to_string();
        let genre = attrs["genreNames"]
            .as_array()
            .and_then(|g| g.first())
            .and_then(|v| v.as_str())
            .unwrap_or("Music")
            .to_string();
        let artwork_url = resolve_artwork_url(&attrs["artwork"], 800);
        let wide =
            [&attrs["editorialArtwork"]["centeredFullscreenBackground"], &attrs["hero"][0]["content"][0]["artwork"]]
                .into_iter()
                .find_map(|a| a["url"].as_str())
                .map(|url| url.replace("{w}x{h}", "1800x1800").replace("{c}", "bb").replace("{f}", "jpg"));
        let editorial_bio = attrs["editorialNotes"]["standard"]
            .as_str()
            .or_else(|| attrs["editorialNotes"]["short"].as_str())
            .unwrap_or("")
            .to_string();
        let palette = extract_palette(&attrs["artwork"], &name);

        let mut top_songs = Vec::new();
        if let Some(arr) = item["views"]["top-songs"]["data"].as_array() {
            for s in arr.iter().take(12) {
                if let Some(t) = parse_apple_track(s) {
                    top_songs.push(t);
                }
            }
        }

        let mut albums = Vec::new();
        if let Some(arr) = item["relationships"]["albums"]["data"].as_array() {
            for a in arr.iter().take(20) {
                if let Some(alb) = parse_apple_album(a) {
                    albums.push(alb);
                }
            }
        }

        let newest = &item["views"]["latest-release"]["data"][0];
        Ok(ArtistDetail {
            latest: parse_apple_album(newest),
            latest_date: newest["attributes"]["releaseDate"].as_str().unwrap_or_default().to_string(),
            hero_url: wide.unwrap_or_else(|| artwork_url.replace("800x800", "1400x1400")),
            id: artist_id.to_string(),
            name,
            genre,
            artwork_url,
            editorial_bio,
            palette,
            top_songs,
            albums,
        })
    }

    /// The rows Apple shows under an album ("albums") or artist ("artists"), with Apple's own titles
    pub async fn fetch_detail_shelves(
        &self,
        dev_token: &str,
        storefront: &str,
        kind: &str,
        id: &str,
    ) -> Result<Vec<HomeShelf>> {
        let views: &[&str] = if kind == "albums" {
            &["more-by-artist", "other-versions", "you-might-also-like", "appears-on"]
        } else {
            &[
                "full-albums",
                "singles",
                "live-albums",
                "compilation-albums",
                "featured-playlists",
                "appears-on-albums",
                "similar-artists",
            ]
        };
        let sf = if storefront.is_empty() { "tr" } else { storefront };
        let url = format!("{AMP_API_BASE}/v1/catalog/{sf}/{kind}/{id}?views={}&{}", views.join(","), lang(sf));
        let resp: Value = self
            .http
            .get(url)
            .headers(self.build_headers(dev_token, "")?)
            .send()
            .await?
            .error_for_status()?
            .json()
            .await?;
        let found = &resp["data"][0]["views"];
        Ok(views
            .iter()
            .map(|v| HomeShelf {
                id: v.to_string(),
                title: found[v]["attributes"]["title"].as_str().unwrap_or_default().trim_end_matches(':').to_string(),
                hero: false,
                items: found[v]["data"].as_array().into_iter().flatten().filter_map(parse_home_item).collect(),
            })
            .filter(|s| !s.items.is_empty() && !s.title.is_empty())
            .collect())
    }

    /// Fetch personalized Apple Music Home shelves when signed in
    pub async fn fetch_recommendations(
        &self,
        dev_token: &str,
        user_token: &str,
        storefront: &str,
    ) -> Result<Vec<HomeShelf>> {
        if dev_token.trim().is_empty() || user_token.trim().is_empty() {
            bail!("Tokens required for recommendations");
        }
        let sf = if storefront.is_empty() { "tr" } else { storefront };
        let headers = self.build_headers(dev_token, user_token)?;
        let ask = |path: String| {
            let req = self.http.get(format!("{AMP_API_BASE}{path}&{}", lang(sf))).headers(headers.clone());
            async move { req.send().await?.error_for_status()?.json::<Value>().await }
        };
        let (groups, recent) =
            tokio::join!(ask("/v1/me/recommendations?limit=14".into()), ask("/v1/me/recent/played?limit=10".into()));
        let groups = groups?;

        let shelf = |id: &str, title: &str, hero: bool, contents: &Value| HomeShelf {
            id: id.to_string(),
            title: title.to_string(),
            hero,
            items: contents.as_array().into_iter().flatten().filter_map(parse_home_item).collect(),
        };
        let mut shelves = Vec::new();
        // Apple's Home lists the albums, playlists and stations played last, not single songs
        if let Ok(r) = &recent {
            shelves.push(shelf("recent", "Recently Played", false, &r["data"]));
        }
        for g in groups["data"].as_array().into_iter().flatten() {
            let a = &g["attributes"];
            if a["kind"] == "recently-played" && recent.is_ok() {
                continue;
            }
            shelves.push(shelf(
                g["id"].as_str().unwrap_or_default(),
                a["title"]["stringForDisplay"].as_str().unwrap_or("Made for You"),
                a["display"]["kind"].as_str().is_some_and(|k| k.contains("Hero")),
                &g["relationships"]["contents"]["data"],
            ));
        }
        shelves.retain(|s| !s.items.is_empty());
        Ok(shelves)
    }

    /// Add a song or album to user's Apple Music Cloud Library
    pub async fn add_to_library(&self, dev_token: &str, user_token: &str, kind: &str, catalog_id: &str) -> Result<()> {
        if dev_token.trim().is_empty() || user_token.trim().is_empty() {
            bail!("not signed in");
        }
        let headers = self.build_headers(dev_token, user_token)?;
        let param = match kind {
            "album" => "ids[albums]",
            "playlist" => "ids[playlists]",
            _ => "ids[songs]",
        };
        let url = format!("{AMP_API_BASE}/v1/me/library?{param}={catalog_id}");
        self.http.post(url).headers(headers).send().await?.error_for_status()?;
        Ok(())
    }

    /// Fetch authenticated user's storefront (e.g. "tr", "us")
    pub async fn fetch_storefront(&self, dev_token: &str, user_token: &str) -> Result<String> {
        let headers = self.build_headers(dev_token, user_token)?;
        let resp: Value = self
            .http
            .get(format!("{AMP_API_BASE}/v1/me/storefront"))
            .headers(headers)
            .send()
            .await?
            .error_for_status()?
            .json()
            .await?;
        let sf = resp["data"]
            .as_array()
            .and_then(|arr| arr.first())
            .and_then(|item| item["id"].as_str())
            .unwrap_or("tr")
            .to_string();
        Ok(sf)
    }

    /// Search Apple Music catalog tracks & albums (works even before signing in!)
    pub async fn search_catalog(
        &self,
        dev_token: &str,
        user_token: &str,
        storefront: &str,
        term: &str,
    ) -> Result<SearchResults> {
        if dev_token.trim().is_empty() {
            bail!("Apple Music Developer Token is missing");
        }
        let headers = self.build_headers(dev_token, user_token)?;
        let encoded = urlencoding::encode(term.trim());
        let sf = if storefront.is_empty() { "tr" } else { storefront };
        let url = format!(
            "{AMP_API_BASE}/v1/catalog/{sf}/search?term={encoded}&types=songs,albums,playlists,artists&limit=20&with=topResults&include%5Bsongs%5D=artists&include%5Balbums%5D=artists&{}",
            lang(sf)
        );
        let resp: Value = self.http.get(url).headers(headers).send().await?.error_for_status()?.json().await?;

        let mut tracks = Vec::new();
        if let Some(songs) = resp["results"]["songs"]["data"].as_array() {
            for item in songs {
                if let Some(t) = parse_apple_track(item) {
                    tracks.push(t);
                }
            }
        }

        let mut albums = Vec::new();
        if let Some(albs) = resp["results"]["albums"]["data"].as_array() {
            for item in albs {
                if let Some(a) = parse_apple_album(item) {
                    albums.push(a);
                }
            }
        }

        let mut playlists = Vec::new();
        if let Some(pls) = resp["results"]["playlists"]["data"].as_array() {
            for item in pls {
                if let Some(p) = parse_apple_playlist(item) {
                    playlists.push(p);
                }
            }
        }
        let artists = resp["results"]["artists"]["data"]
            .as_array()
            .map(|a| {
                a.iter()
                    .filter_map(|i| {
                        Some(ArtistRef {
                            id: i["id"].as_str()?.to_string(),
                            name: i["attributes"]["name"].as_str()?.to_string(),
                            artwork_url: resolve_artwork_url(&i["attributes"]["artwork"], 600),
                        })
                    })
                    .collect()
            })
            .unwrap_or_default();
        // Apple's own mix of artists, songs, albums and playlists, best match first
        let top = resp["results"]["topResults"]["data"]
            .as_array()
            .into_iter()
            .flatten()
            .filter_map(|i| match i["type"].as_str()? {
                "songs" => {
                    let mut song = serde_json::to_value(parse_apple_track(i)?).ok()?;
                    song["kind"] = "song".into();
                    Some(song)
                }
                _ => parse_home_item(i),
            })
            .take(6)
            .collect();
        Ok(SearchResults { top, tracks, albums, playlists, artists })
    }

    /// Every page of a `/v1/me/library/...` collection (Apple caps a page at 100)
    async fn fetch_library_pages(&self, dev_token: &str, user_token: &str, first_path: &str) -> Result<Vec<Value>> {
        if dev_token.trim().is_empty() || user_token.trim().is_empty() {
            bail!("Apple Music tokens required");
        }
        let headers = self.build_headers(dev_token, user_token)?;
        let mut path = first_path.to_string();
        let mut out = Vec::new();
        // shortcut: 100 pages (10k items) cap, raise if a library is ever larger
        for _ in 0..100 {
            let resp: Value = self
                .http
                .get(format!("{}{path}", self.base))
                .headers(headers.clone())
                .send()
                .await?
                .error_for_status()?
                .json()
                .await?;
            if let Some(arr) = resp["data"].as_array() {
                out.extend(arr.iter().cloned());
            }
            match resp["next"].as_str() {
                Some(next) => path = next_page(first_path, next),
                None => break,
            }
        }
        Ok(out)
    }

    /// Fetch user's cloud library songs
    pub async fn fetch_library_songs(&self, dev_token: &str, user_token: &str) -> Result<Vec<Track>> {
        let items = self
            .fetch_library_pages(
                dev_token,
                user_token,
                "/v1/me/library/songs?limit=100&sort=-dateAdded&include=catalog",
            )
            .await?;
        Ok(items.iter().filter_map(parse_apple_track).collect())
    }

    /// The user's playlists, and the id of the one Apple keeps the favorite songs in
    pub async fn fetch_library_playlists(
        &self,
        dev_token: &str,
        user_token: &str,
    ) -> Result<(Vec<Playlist>, Option<String>)> {
        let items =
            self.fetch_library_pages(dev_token, user_token, "/v1/me/library/playlists?limit=100&extend=tags").await?;
        let (favorites, lists): (Vec<_>, Vec<_>) = items.iter().partition(|p| is_favorites_list(p));
        let id = favorites.first().and_then(|p| p["id"].as_str()).map(str::to_string);
        Ok((lists.into_iter().filter_map(parse_apple_playlist).collect(), id))
    }

    /// Every song of a library playlist, however long it is
    pub async fn fetch_library_playlist_tracks(
        &self,
        dev_token: &str,
        user_token: &str,
        playlist_id: &str,
    ) -> Result<Vec<Track>> {
        let path = format!("/v1/me/library/playlists/{playlist_id}/tracks?limit=100&include=catalog");
        let items = self.fetch_library_pages(dev_token, user_token, &path).await?;
        Ok(items.iter().filter_map(parse_apple_track).collect())
    }

    /// Create an empty playlist in the Apple library
    pub async fn create_playlist(&self, dev_token: &str, user_token: &str, name: &str) -> Result<Playlist> {
        let resp: Value = self
            .http
            .post(format!("{AMP_API_BASE}/v1/me/library/playlists"))
            .headers(self.build_headers(dev_token, user_token)?)
            .json(&serde_json::json!({ "attributes": { "name": name } }))
            .send()
            .await?
            .error_for_status()?
            .json()
            .await?;
        let mut made =
            parse_apple_playlist(&resp["data"][0]).ok_or_else(|| anyhow::anyhow!("Playlist missing in the answer"))?;
        made.can_edit = true;
        Ok(made)
    }

    pub async fn add_to_playlist(
        &self,
        dev_token: &str,
        user_token: &str,
        playlist_id: &str,
        song_id: &str,
    ) -> Result<()> {
        self.http
            .post(format!("{AMP_API_BASE}/v1/me/library/playlists/{playlist_id}/tracks"))
            .headers(self.build_headers(dev_token, user_token)?)
            .json(&serde_json::json!({ "data": [{ "id": song_id, "type": "songs" }] }))
            .send()
            .await?
            .error_for_status()?;
        Ok(())
    }

    pub async fn delete_playlist(&self, dev_token: &str, user_token: &str, playlist_id: &str) -> Result<()> {
        self.http
            .delete(format!("{AMP_API_BASE}/v1/me/library/playlists/{playlist_id}"))
            .headers(self.build_headers(dev_token, user_token)?)
            .send()
            .await?
            .error_for_status()?;
        Ok(())
    }

    async fn write(&self, request: reqwest::RequestBuilder, dev_token: &str, user_token: &str) -> Result<Value> {
        let answer = request.headers(self.build_headers(dev_token, user_token)?).send().await?.error_for_status()?;
        Ok(answer.json().await.unwrap_or_default()) // most answers are empty
    }

    pub async fn delete_library_song(&self, dev_token: &str, user_token: &str, id: &str) -> Result<()> {
        let request = self.http.delete(format!("{}/v1/me/library/songs/{id}", self.base));
        self.write(request, dev_token, user_token).await.map(|_| ())
    }

    /// Takes a song out of a playlist, every time it is in there
    pub async fn remove_from_playlist(&self, dev_token: &str, user_token: &str, list: &str, song: &str) -> Result<()> {
        let url = format!("{}/v1/me/library/playlists/{list}/tracks?ids%5Blibrary-songs%5D={song}&mode=all", self.base);
        self.write(self.http.delete(url), dev_token, user_token).await.map(|_| ())
    }

    pub async fn rename_playlist(&self, dev_token: &str, user_token: &str, list: &str, name: &str) -> Result<()> {
        let request = self
            .http
            .patch(format!("{}/v1/me/library/playlists/{list}", self.base))
            .json(&serde_json::json!({ "attributes": { "name": name } }));
        self.write(request, dev_token, user_token).await.map(|_| ())
    }

    /// Gives a playlist the order the user made. `shown` is what they saw: everything else Apple has
    /// in the list (music videos, songs added elsewhere meanwhile) keeps its place.
    pub async fn arrange_playlist(
        &self,
        dev_token: &str,
        user_token: &str,
        list: &str,
        shown: &[String],
        wanted: &[String],
    ) -> Result<()> {
        let path = format!("/v1/me/library/playlists/{list}/tracks?limit=100");
        let now: Vec<(String, String)> = self
            .fetch_library_pages(dev_token, user_token, &path)
            .await?
            .iter()
            .filter_map(|i| Some((i["id"].as_str()?.to_string(), i["type"].as_str()?.to_string())))
            .collect();
        let data: Vec<Value> = arranged(&now, shown, wanted)
            .into_iter()
            .map(|(id, kind)| serde_json::json!({ "id": id, "type": kind }))
            .collect();
        let request = self
            .http
            .put(format!("{}/v1/me/library/playlists/{list}/tracks", self.base))
            .json(&serde_json::json!({ "data": data }));
        self.write(request, dev_token, user_token).await.map(|_| ())
    }

    /// The folders in the sidebar of Apple's apps, outer ones first
    pub async fn fetch_playlist_folders(&self, dev_token: &str, user_token: &str) -> Result<Vec<PlaylistFolder>> {
        let mut open = vec![(ROOT_FOLDER.to_string(), String::new())];
        let mut out: Vec<PlaylistFolder> = Vec::new();
        // shortcut: 60 folders, raise if anyone ever has more
        while let (Some((id, _)), true) = (open.pop(), out.len() < 60) {
            let path = format!("/v1/me/library/playlist-folders/{id}/children?limit=100");
            for item in self.fetch_library_pages(dev_token, user_token, &path).await? {
                let Some(child) = item["id"].as_str() else { continue };
                if item["type"] == "library-playlist-folders" {
                    let parent = if id == ROOT_FOLDER { String::new() } else { id.clone() };
                    let name = item["attributes"]["name"].as_str().unwrap_or_default().to_string();
                    out.push(PlaylistFolder { id: child.to_string(), name, parent, lists: Vec::new() });
                    open.push((child.to_string(), id.clone()));
                } else if let Some(folder) = out.iter_mut().find(|f| f.id == id) {
                    folder.lists.push(format!("am_pl_{child}"));
                }
            }
        }
        Ok(out)
    }

    pub async fn create_playlist_folder(&self, dev_token: &str, user_token: &str, name: &str) -> Result<()> {
        let request =
            self.http.post(format!("{}/v1/me/library/playlist-folders", self.base)).json(&serde_json::json!({
                "attributes": { "name": name },
                "relationships": { "parent": { "data": [{ "id": ROOT_FOLDER, "type": "library-playlist-folders" }] } }
            }));
        self.write(request, dev_token, user_token).await.map(|_| ())
    }

    /// An empty `folder` is the top level
    pub async fn move_playlist(&self, dev_token: &str, user_token: &str, list: &str, folder: &str) -> Result<()> {
        let folder = if folder.is_empty() { ROOT_FOLDER } else { folder };
        let request = self
            .http
            .put(format!("{}/v1/me/library/playlists/{list}/parent", self.base))
            .json(&serde_json::json!({ "data": [{ "id": folder, "type": "library-playlist-folders" }] }));
        self.write(request, dev_token, user_token).await.map(|_| ())
    }

    pub async fn delete_playlist_folder(&self, dev_token: &str, user_token: &str, id: &str) -> Result<()> {
        let request = self.http.delete(format!("{}/v1/me/library/playlist-folders/{id}", self.base));
        self.write(request, dev_token, user_token).await.map(|_| ())
    }

    /// Who sang, wrote and produced a song, in Apple's groups: `[{title, people: [{name, roles, artworkUrl}]}]`
    pub async fn fetch_credits(&self, dev_token: &str, storefront: &str, song_id: &str) -> Result<Vec<Value>> {
        let sf = if storefront.is_empty() { "tr" } else { storefront };
        let url = format!("{AMP_API_BASE}/v1/catalog/{sf}/songs/{song_id}?include=credits&{}", lang(sf));
        Ok(parse_credits(&self.get_json(&url, dev_token).await?["data"][0]))
    }

    async fn get_json(&self, url: &str, dev_token: &str) -> Result<Value> {
        let headers = self.build_headers(dev_token, "")?;
        Ok(self.http.get(url).headers(headers).send().await?.error_for_status()?.json().await?)
    }

    /// Everything behind a "see all". Keys: `search/{kind}/{words}` and `{artists|albums}/{id}/{view}`.
    pub async fn fetch_all(&self, dev_token: &str, storefront: &str, key: &str) -> Result<(Vec<Track>, Vec<Value>)> {
        let sf = if storefront.is_empty() { "tr" } else { storefront };
        let mut parts = key.splitn(3, '/');
        let (Some(kind), Some(id), Some(rest)) = (parts.next(), parts.next(), parts.next()) else {
            bail!("unknown list {key}")
        };
        let plain = |s: &str| !s.is_empty() && s.bytes().all(|b| b.is_ascii_alphanumeric() || b == b'-');
        let words = urlencoding::encode(rest);
        let mut path = match kind {
            "search" if plain(id) => {
                format!(
                    "/v1/catalog/{sf}/search?term={words}&types={id}&limit=25&include%5Bsongs%5D=artists&{}",
                    lang(sf)
                )
            }
            "artists" | "albums" if plain(id) && plain(rest) => {
                format!("/v1/catalog/{sf}/{kind}/{id}/view/{rest}?limit=100&{}", lang(sf))
            }
            _ => bail!("unknown list {key}"),
        };
        let first = path.clone();
        let (mut tracks, mut items) = (Vec::new(), Vec::new());
        for _ in 0..4 {
            let resp = self.get_json(&format!("{AMP_API_BASE}{path}"), dev_token).await?;
            let page = if kind == "search" { &resp["results"][id] } else { &resp };
            for item in page["data"].as_array().into_iter().flatten() {
                if item["type"] == "songs" {
                    tracks.extend(parse_apple_track(item));
                } else {
                    items.extend(parse_home_item(item));
                }
            }
            match page["next"].as_str() {
                Some(next) => path = next_page(&first, next),
                None => break,
            }
        }
        Ok((tracks, items))
    }

    /// Set or remove Apple's star on a catalog song
    pub async fn set_favorite(&self, dev_token: &str, user_token: &str, song_id: &str, on: bool) -> Result<()> {
        let url = format!("{AMP_API_BASE}/v1/me/favorites?ids%5Bsongs%5D={song_id}");
        let req = if on { self.http.post(url) } else { self.http.delete(url) };
        req.headers(self.build_headers(dev_token, user_token)?)
            .header("Content-Length", "0")
            .send()
            .await?
            .error_for_status()?;
        Ok(())
    }

    /// Fetch user's real Apple Music Recently Played tracks
    pub async fn fetch_recent_played_tracks(
        &self,
        dev_token: &str,
        user_token: &str,
        storefront: &str,
    ) -> Result<Vec<Track>> {
        if dev_token.trim().is_empty() || user_token.trim().is_empty() {
            return Ok(Vec::new());
        }
        let sf = if storefront.is_empty() { "tr" } else { storefront };
        let headers = self.build_headers(dev_token, user_token)?;
        let resp: Value = self
            .http
            .get(format!("{AMP_API_BASE}/v1/me/recent/played/tracks?limit=20&include%5Bsongs%5D=artists&{}", lang(sf)))
            .headers(headers)
            .send()
            .await?
            .error_for_status()?
            .json()
            .await?;

        let mut out = Vec::new();
        if let Some(arr) = resp["data"].as_array() {
            for item in arr {
                if let Some(t) = parse_apple_track(item) {
                    out.push(t);
                }
            }
        }
        Ok(out)
    }

    /// Apple Music's REAL algorithmic Autoplay (Infinity ∞) engine:
    /// 1) Resolve personal song radio station (`GET /v1/catalog/{sf}/songs/{id}/station`)
    /// 2) Fetch algorithmic next tracks (`POST /v1/me/stations/next-tracks/{stationId}`)
    pub async fn fetch_autoplay_tracks(
        &self,
        dev_token: &str,
        user_token: &str,
        storefront: &str,
        seed_song_id: &str,
    ) -> Result<Vec<Track>> {
        if dev_token.trim().is_empty() || user_token.trim().is_empty() || seed_song_id.trim().is_empty() {
            return Ok(Vec::new());
        }
        let sf = if storefront.is_empty() { "tr" } else { storefront };
        let clean_id = seed_song_id.strip_prefix("am_").unwrap_or(seed_song_id);
        let headers = self.build_headers(dev_token, user_token)?;

        // Step 1: resolve station ID for seed song
        let st_resp: Value = self
            .http
            .get(format!("{AMP_API_BASE}/v1/catalog/{sf}/songs/{clean_id}/station?{}", lang(sf)))
            .headers(headers.clone())
            .send()
            .await?
            .error_for_status()?
            .json()
            .await?;

        let station_id = st_resp["data"]
            .as_array()
            .and_then(|a| a.first())
            .and_then(|d| d["id"].as_str())
            .map(|s| s.to_string())
            .unwrap_or_else(|| format!("ra.{clean_id}"));

        // Step 2: fetch next algorithmic tracks from Apple's personal recommendation engine (Apple max limit=10!)
        let next_resp: Value = self
            .http
            .post(format!("{AMP_API_BASE}/v1/me/stations/next-tracks/{station_id}?limit=10&{}", lang(sf)))
            .headers(headers)
            .json(&serde_json::json!({}))
            .send()
            .await?
            .error_for_status()?
            .json()
            .await?;

        let mut out = Vec::new();
        if let Some(arr) = next_resp["data"].as_array() {
            for item in arr {
                if let Some(t) = parse_apple_track(item) {
                    if t.apple_id.as_deref() != Some(clean_id) {
                        out.push(t);
                    }
                }
            }
        }
        Ok(out)
    }

    /// Fetch official Apple Music time-synced TTML lyrics directly from `amp-api`
    pub async fn fetch_apple_lyrics(
        &self,
        dev_token: &str,
        user_token: &str,
        storefront: &str,
        song_id: &str,
    ) -> Result<Option<canto_core::LyricsResult>> {
        if dev_token.trim().is_empty() || user_token.trim().is_empty() || song_id.trim().is_empty() {
            return Ok(None);
        }
        let sf = if storefront.is_empty() { "tr" } else { storefront };
        let clean_id = song_id.strip_prefix("am_").unwrap_or(song_id);
        let headers = self.build_headers(dev_token, user_token)?;

        for kind in ["syllable-lyrics", "lyrics"] {
            let url = format!("{AMP_API_BASE}/v1/catalog/{sf}/songs/{clean_id}/{kind}?{}", lang(sf));
            if let Ok(resp) = self.http.get(&url).headers(headers.clone()).send().await {
                if resp.status().is_success() {
                    if let Ok(j) = resp.json::<Value>().await {
                        if let Some(ttml) =
                            j["data"].as_array().and_then(|a| a.first()).and_then(|d| d["attributes"]["ttml"].as_str())
                        {
                            let parsed = crate::lyrics::parse_apple_ttml(ttml);
                            if !parsed.lines.is_empty() {
                                return Ok(Some(parsed));
                            }
                        }
                    }
                }
            }
        }
        Ok(None)
    }
}

impl Default for AppleMusicClient {
    fn default() -> Self {
        Self::new()
    }
}

fn extract_es256_jwt(js: &str) -> Option<String> {
    for prefix in ["eyJ0eXAiOiJKV1QiLCJhbGciOiJFUzI1NiIs", "eyJhbGciOiJFUzI1NiIs"] {
        let mut search_from = 0;
        while let Some(rel) = js[search_from..].find(prefix) {
            let start = search_from + rel;
            let tail = &js[start..];
            let end = tail
                .find(|c: char| !(c.is_ascii_alphanumeric() || c == '-' || c == '_' || c == '.'))
                .unwrap_or(tail.len());
            let candidate = &tail[..end];
            if candidate.len() > 120 && candidate.matches('.').count() == 2 {
                return Some(candidate.to_string());
            }
            search_from = start + prefix.len();
        }
    }
    None
}

/// Albums and playlists as the detail pages expect them, stations with their link
fn parse_home_item(item: &Value) -> Option<Value> {
    let (kind, mut v) = match item["type"].as_str()? {
        "albums" | "library-albums" => ("album", serde_json::json!(parse_apple_album(item)?)),
        "playlists" | "library-playlists" => ("playlist", serde_json::json!(parse_apple_playlist(item)?)),
        "artists" => {
            let a = &item["attributes"];
            (
                "artist",
                serde_json::json!({ "id": item["id"], "name": a["name"].as_str()?, "artworkUrl": resolve_artwork_url(&a["artwork"], 400) }),
            )
        }
        "stations" => {
            let a = &item["attributes"];
            let name = a["name"].as_str()?;
            let note = a["editorialNotes"]["tagline"].as_str().or_else(|| a["editorialNotes"]["short"].as_str());
            (
                "station",
                serde_json::json!({
                    "id": item["id"],
                    "title": name,
                    "subtitle": note.unwrap_or("Apple Music"),
                    "url": a["url"].as_str().unwrap_or_default(),
                    "artworkUrl": resolve_artwork_url(&a["artwork"], 600),
                    "palette": extract_palette(&a["artwork"], name),
                }),
            )
        }
        _ => return None,
    };
    v["kind"] = kind.into();
    Some(v)
}

fn resolve_artwork_url(artwork: &Value, size: u32) -> String {
    artwork["url"]
        .as_str()
        .map(|u| {
            // "ac" is a cover Apple has put small into a frame, for artists without a photo; "bb" is the cover itself
            u.replace("{w}x{h}ac.", "{w}x{h}bb.")
                .replace("{w}", &size.to_string())
                .replace("{h}", &size.to_string())
                .replace("{c}", "bb")
                .replace("{f}", "jpg")
        })
        .unwrap_or_default()
}

fn extract_palette(artwork: &Value, seed: &str) -> [String; 4] {
    let mut palette = default_palette_for_seed(seed);
    if let Some(b) = artwork["bgColor"].as_str() {
        palette[0] = format!("#{b}");
    }
    if let Some(t2) = artwork["textColor2"].as_str() {
        palette[1] = format!("#{t2}");
    }
    if let Some(t1) = artwork["textColor1"].as_str() {
        palette[2] = format!("#{t1}");
    }
    palette
}

fn parse_audio_traits(attrs: &Value) -> (bool, bool, bool, String) {
    let traits: Vec<&str> =
        attrs["audioTraits"].as_array().map(|a| a.iter().filter_map(|v| v.as_str()).collect()).unwrap_or_default();
    let is_hi_res = traits.contains(&"hi-res-lossless");
    let is_lossless = is_hi_res || traits.contains(&"lossless");
    let is_atmos = traits.iter().any(|t| *t == "atmos" || *t == "spatial");
    let badge = if is_hi_res {
        "Hi-Res Lossless · Apple Music".to_string()
    } else if is_atmos {
        "Dolby Atmos · Apple Music".to_string()
    } else if is_lossless {
        "Lossless · Apple Music".to_string()
    } else {
        "AAC 256 kbps · Apple Music".to_string()
    };
    (is_lossless, is_hi_res, is_atmos, badge)
}

/// `now` in the order of `wanted`. Items the user was not shown stay where they are.
fn arranged(now: &[(String, String)], shown: &[String], wanted: &[String]) -> Vec<(String, String)> {
    let kind_of = |id: &String| now.iter().find(|(i, _)| i == id).map(|(_, k)| k.clone());
    let mut next = wanted.iter().filter_map(|id| Some((id.clone(), kind_of(id)?)));
    let mut out = Vec::new();
    for item in now {
        if shown.contains(&item.0) {
            out.extend(next.next());
        } else {
            out.push(item.clone());
        }
    }
    out.extend(next);
    out
}

fn parse_credits(song: &Value) -> Vec<Value> {
    let groups = song["relationships"]["credits"]["data"].as_array().into_iter().flatten();
    groups
        .filter_map(|g| {
            let people: Vec<Value> = g["relationships"]["credit-artists"]["data"]
                .as_array()?
                .iter()
                .filter_map(|p| {
                    let a = &p["attributes"];
                    let roles: Vec<&str> = a["roleNames"].as_array()?.iter().filter_map(|r| r.as_str()).collect();
                    Some(serde_json::json!({
                        "name": a["name"].as_str()?,
                        "roles": roles.join(", "),
                        "artworkUrl": resolve_artwork_url(&a["artwork"], 120),
                    }))
                })
                .collect();
            let title = g["attributes"]["title"].as_str()?;
            (!people.is_empty()).then(|| serde_json::json!({ "title": title, "people": people }))
        })
        .collect()
}

fn parse_apple_track(item: &Value) -> Option<Track> {
    let raw_id = item["id"].as_str()?.to_string();
    let attrs = &item["attributes"];
    // A library song carries no colors and no sound quality; its catalog twin does
    let twin = &item["relationships"]["catalog"]["data"][0]["attributes"];
    let rich = if twin["artwork"].is_object() { twin } else { attrs };
    let title = attrs["name"].as_str()?.to_string();
    let artist = attrs["artistName"].as_str().unwrap_or("Unknown Artist").to_string();
    let album = attrs["albumName"].as_str().unwrap_or("Single").to_string();
    let duration_ms = attrs["durationInMillis"].as_u64().unwrap_or(0);
    let track_number = attrs["trackNumber"].as_u64().unwrap_or(0) as u32;
    let disc_number = attrs["discNumber"].as_u64().unwrap_or(1) as u32;
    let year =
        attrs["releaseDate"].as_str().and_then(|d| d.get(0..4)).and_then(|y| y.parse::<u32>().ok()).unwrap_or(2025);
    let genre =
        attrs["genreNames"].as_array().and_then(|g| g.first()).and_then(|v| v.as_str()).unwrap_or("Music").to_string();
    let artwork_url = resolve_artwork_url(&attrs["artwork"], 600);
    let is_explicit = attrs["contentRating"].as_str() == Some("explicit");
    let catalog_id = attrs["playParams"]["catalogId"]
        .as_str()
        .or_else(|| attrs["playParams"]["id"].as_str())
        .unwrap_or(&raw_id)
        .to_string();
    let preview_url =
        attrs["previews"].as_array().and_then(|p| p.first()).and_then(|p| p["url"].as_str()).map(|s| s.to_string());
    let artist_id = item["relationships"]["artists"]["data"]
        .as_array()
        .and_then(|a| a.first())
        .and_then(|a| a["id"].as_str())
        .map(|s| s.to_string());

    let (is_lossless, is_hi_res, is_atmos, quality_badge) = parse_audio_traits(rich);
    let palette = extract_palette(&rich["artwork"], &format!("{artist}-{album}"));

    Some(Track {
        id: format!("am_{raw_id}"),
        title,
        artist: artist.clone(),
        album: album.clone(),
        album_id: format!(
            "am_alb_{}_{}",
            artist.to_lowercase().replace(' ', "_"),
            album.to_lowercase().replace(' ', "_")
        ),
        track_number,
        disc_number,
        duration_ms,
        year,
        genre,
        artwork_url,
        source: TrackSource::AppleMusic,
        file_path: None,
        apple_id: Some(catalog_id),
        preview_url,
        artist_id,
        quality_badge,
        is_lossless,
        is_hi_res,
        is_atmos,
        is_explicit,
        is_favorite: false,
        palette,
        queued: String::new(),
    })
}

/// Apple's "next" link drops parameters such as `include`; without them the later pages lack data
fn next_page(first: &str, next: &str) -> String {
    let mut out = next.to_string();
    for param in first.split_once('?').map_or("", |(_, q)| q).split('&').filter(|p| !p.is_empty()) {
        let key = param.split('=').next().unwrap_or(param);
        let has = out.split_once('?').is_some_and(|(_, q)| q.split('&').any(|p| p.split('=').next() == Some(key)));
        if !has {
            out.push(if out.contains('?') { '&' } else { '?' });
            out.push_str(param);
        }
    }
    out
}

/// Its name is translated, the tag is not
fn is_favorites_list(playlist: &Value) -> bool {
    playlist["attributes"]["tags"].as_array().is_some_and(|t| t.iter().any(|t| t == "favorited"))
        && playlist["attributes"]["canDelete"] == false
}

fn parse_apple_album(item: &Value) -> Option<Album> {
    let raw_id = item["id"].as_str()?.to_string();
    let attrs = &item["attributes"];
    let title = attrs["name"].as_str()?.to_string();
    let artist = attrs["artistName"].as_str().unwrap_or("Unknown Artist").to_string();
    let year =
        attrs["releaseDate"].as_str().and_then(|d| d.get(0..4)).and_then(|y| y.parse::<u32>().ok()).unwrap_or(2025);
    let genre =
        attrs["genreNames"].as_array().and_then(|g| g.first()).and_then(|v| v.as_str()).unwrap_or("Music").to_string();
    let artwork_url = resolve_artwork_url(&attrs["artwork"], 600);
    let track_count = attrs["trackCount"].as_u64().unwrap_or(0) as usize;
    let editorial_note = attrs["editorialNotes"]["short"]
        .as_str()
        .or_else(|| attrs["editorialNotes"]["standard"].as_str())
        .unwrap_or("")
        .to_string();
    let record_label = attrs["recordLabel"].as_str().unwrap_or("").to_string();
    let artist_id = item["relationships"]["artists"]["data"]
        .as_array()
        .and_then(|a| a.first())
        .and_then(|a| a["id"].as_str())
        .map(|s| s.to_string());
    let (is_lossless, is_hi_res, is_atmos, quality_badge) = parse_audio_traits(attrs);
    let palette = extract_palette(&attrs["artwork"], &format!("{artist}-{title}"));

    Some(Album {
        id: format!("am_alb_{raw_id}"),
        title,
        artist,
        year,
        genre,
        artwork_url,
        track_count,
        quality_badge,
        is_lossless,
        is_hi_res,
        is_atmos,
        source: TrackSource::AppleMusic,
        editorial_note,
        record_label,
        catalog_id: Some(raw_id),
        artist_id,
        palette,
    })
}

fn parse_apple_playlist(item: &Value) -> Option<Playlist> {
    let raw_id = item["id"].as_str()?.to_string();
    let attrs = &item["attributes"];
    let name = attrs["name"].as_str()?.to_string();
    let curator = attrs["curatorName"].as_str().unwrap_or("");
    let desc = attrs["description"]["short"]
        .as_str()
        .or_else(|| attrs["description"]["standard"].as_str())
        .unwrap_or(curator)
        .to_string();
    let artwork_url = resolve_artwork_url(&attrs["artwork"], 600);
    Some(Playlist {
        id: format!("am_pl_{raw_id}"),
        name,
        description: desc,
        artwork_url,
        track_ids: Vec::new(),
        is_smart: false,
        source: TrackSource::AppleMusic,
        // Without Apple's colors the page takes them from the covers inside
        palette: if attrs["artwork"]["bgColor"].is_string() {
            extract_palette(&attrs["artwork"], &raw_id).to_vec()
        } else {
            Vec::new()
        },
        can_edit: attrs["canEdit"] == true,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_framed_cover_is_asked_for_without_its_frame() {
        let art = serde_json::json!({ "url": "https://x/a.jpg/{w}x{h}ac.jpg" });
        assert_eq!(resolve_artwork_url(&art, 600), "https://x/a.jpg/600x600bb.jpg");
    }

    /// Answers every request with `answer` and returns what was asked: method, path and body
    fn fake_apple(answer: &'static str) -> (AppleMusicClient, std::sync::mpsc::Receiver<String>) {
        use std::io::{Read, Write};
        let server = std::net::TcpListener::bind("127.0.0.1:0").unwrap();
        let base = format!("http://{}", server.local_addr().unwrap());
        let (tx, rx) = std::sync::mpsc::channel();
        std::thread::spawn(move || {
            for stream in server.incoming() {
                let (mut stream, mut seen) = (stream.unwrap(), Vec::new());
                let (mut buf, mut body_at, mut length) = ([0u8; 4096], 0usize, usize::MAX);
                while seen.len() < body_at.saturating_add(length) {
                    let n = stream.read(&mut buf).unwrap();
                    if n == 0 {
                        break;
                    }
                    seen.extend(&buf[..n]);
                    let text = String::from_utf8_lossy(&seen).to_lowercase();
                    if let Some(end) = text.find("\r\n\r\n") {
                        body_at = end + 4;
                        let given = text.split("content-length: ").nth(1).and_then(|l| l.split('\r').next());
                        length = given.and_then(|l| l.parse().ok()).unwrap_or(0);
                    }
                }
                let text = String::from_utf8_lossy(&seen).into_owned();
                let first = text.lines().next().unwrap().replace(" HTTP/1.1", "");
                let _ = tx.send(format!("{first} {}", &text[body_at..]).trim().to_string());
                let head = format!("HTTP/1.1 200 OK\r\nConnection: close\r\nContent-Length: {}\r\n\r\n", answer.len());
                stream.write_all((head + answer).as_bytes()).unwrap();
            }
        });
        (AppleMusicClient { base, ..AppleMusicClient::new() }, rx)
    }

    #[tokio::test]
    async fn library_changes_are_asked_for_as_apples_own_player_does() {
        let (apple, asked) = fake_apple(
            r#"{"data":[{"id":"i.a","type":"library-songs"},{"id":"i.v","type":"library-music-videos"},{"id":"i.b","type":"library-songs"}]}"#,
        );
        let next = || asked.recv_timeout(std::time::Duration::from_secs(5)).unwrap();
        apple.delete_library_song("d", "u", "i.a").await.unwrap();
        assert_eq!(next(), "DELETE /v1/me/library/songs/i.a");
        apple.remove_from_playlist("d", "u", "p.1", "i.a").await.unwrap();
        assert_eq!(next(), "DELETE /v1/me/library/playlists/p.1/tracks?ids%5Blibrary-songs%5D=i.a&mode=all");
        apple.rename_playlist("d", "u", "p.1", "Yeni ad").await.unwrap();
        assert_eq!(next(), r#"PATCH /v1/me/library/playlists/p.1 {"attributes":{"name":"Yeni ad"}}"#);
        apple.move_playlist("d", "u", "p.1", "").await.unwrap();
        let folder = r#"{"data":[{"id":"p.playlistsroot","type":"library-playlist-folders"}]}"#;
        assert_eq!(next(), format!("PUT /v1/me/library/playlists/p.1/parent {folder}"));

        let s = |list: &[&str]| list.iter().map(|x| x.to_string()).collect::<Vec<_>>();
        apple.arrange_playlist("d", "u", "p.1", &s(&["i.a", "i.b"]), &s(&["i.b", "i.a"])).await.unwrap();
        assert!(next().starts_with("GET /v1/me/library/playlists/p.1/tracks"));
        let put = next();
        assert!(put.starts_with("PUT /v1/me/library/playlists/p.1/tracks"));
        let order: Vec<_> = put.match_indices("\"i.").map(|(at, _)| &put[at + 1..at + 4]).collect();
        assert_eq!(order, ["i.b", "i.v", "i.a"], "the video stays where it was");
    }

    #[test]
    fn a_new_order_keeps_what_the_user_did_not_see() {
        let s = |list: &[&str]| list.iter().map(|x| x.to_string()).collect::<Vec<_>>();
        let now: Vec<_> = ["a", "video", "b", "a", "new"].iter().map(|i| (i.to_string(), "t".to_string())).collect();
        let ids = |v: Vec<(String, String)>| v.into_iter().map(|(i, _)| i).collect::<Vec<_>>();
        // b to the top, one of the two "a" removed
        assert_eq!(ids(arranged(&now, &s(&["a", "b", "a"]), &s(&["b", "a"]))), s(&["b", "video", "a", "new"]));
        assert_eq!(ids(arranged(&now, &s(&["a", "b", "a"]), &s(&["a", "b", "a"]))), ids(now.clone()));
    }

    #[test]
    fn credits_are_grouped_as_apple_groups_them() {
        let song = serde_json::json!({ "relationships": { "credits": { "data": [
            { "attributes": { "title": "Writers" }, "relationships": { "credit-artists": { "data": [
                { "attributes": { "name": "A", "roleNames": ["Lyrics", "Music"] } }] } } },
            { "attributes": { "title": "Empty" }, "relationships": { "credit-artists": { "data": [] } } }] } } });
        let credits = parse_credits(&song);
        assert_eq!(credits.len(), 1);
        assert_eq!(credits[0]["people"][0]["roles"], "Lyrics, Music");
    }

    #[test]
    fn library_songs_take_color_and_quality_from_the_catalog() {
        let song = serde_json::json!({
            "id": "i.x", "type": "library-songs",
            "attributes": { "name": "S", "artistName": "A", "artwork": { "url": "https://x/{w}x{h}bb.jpg" }, "playParams": { "catalogId": "7" } },
            "relationships": { "catalog": { "data": [{ "attributes": { "audioTraits": ["lossless"], "artwork": { "bgColor": "112233" } } }] } }
        });
        let t = parse_apple_track(&song).unwrap();
        assert_eq!((t.palette[0].as_str(), t.is_lossless, t.apple_id.as_deref()), ("#112233", true, Some("7")));
    }

    #[test]
    fn later_pages_keep_the_parameters() {
        assert_eq!(
            next_page("/a/tracks?limit=100&include=catalog", "/a/tracks?offset=100"),
            "/a/tracks?offset=100&limit=100&include=catalog"
        );
        assert_eq!(next_page("/a?limit=100&l=tr", "/a?l=tr&offset=100"), "/a?l=tr&offset=100&limit=100");
        assert_eq!(next_page("/a", "/a?offset=25"), "/a?offset=25");
    }

    #[tokio::test]
    #[ignore = "talks to Apple"]
    async fn live_phase2_apple_catalog_pipeline() {
        let client = AppleMusicClient::new();
        let dev = client.fetch_web_developer_token().await.expect("fetch web dev token");
        assert!(dev.len() > 100, "dev token too short");

        let charts = client.fetch_charts(&dev, "tr").await.expect("fetch tr charts");
        assert!(!charts.top_songs.is_empty(), "top_songs empty");
        assert!(!charts.top_albums.is_empty(), "top_albums empty");
        assert!(!charts.top_playlists.is_empty(), "top_playlists empty");

        // Verify album detail + artist detail
        let first_alb = &charts.top_albums[0];
        let alb_cid = first_alb.catalog_id.as_deref().expect("album catalog_id");
        let (alb_full, alb_tracks) =
            client.fetch_album_detail(&dev, "", "tr", alb_cid).await.expect("fetch album detail");
        assert!(!alb_tracks.is_empty(), "album tracks empty");
        if let Some(aid) = alb_full.artist_id.as_deref() {
            let artist = client.fetch_artist_detail(&dev, "", "tr", aid).await.expect("fetch artist detail");
            assert!(!artist.name.is_empty(), "artist name empty");
        }

        // Verify playlist detail
        let first_pl = &charts.top_playlists[0];
        let pl_cid = first_pl.id.strip_prefix("am_pl_").unwrap_or(&first_pl.id);
        let (_pl_full, pl_tracks) =
            client.fetch_playlist_detail(&dev, "", "tr", pl_cid).await.expect("fetch playlist detail");
        assert!(!pl_tracks.is_empty(), "playlist tracks empty");

        // Verify catalog search without user token
        let found = client.search_catalog(&dev, "", "tr", "Tarkan").await.expect("search catalog");
        assert!(!found.top.is_empty(), "top results empty");
        assert!(!found.tracks.is_empty(), "search tracks empty");
        assert!(!found.albums.is_empty(), "search albums empty");
        assert!(found.artists.iter().any(|a| a.name == "Tarkan"), "artist missing");

        // Verify 30s AAC preview download from Apple CDN
        let preview_url = charts
            .top_songs
            .iter()
            .find_map(|t| t.preview_url.as_deref())
            .expect("at least one top song has preview_url");
        let bytes = client.download_preview_bytes(preview_url).await.expect("download preview m4a");
        assert!(bytes.len() > 20_000, "preview bytes unexpectedly small");
    }
}

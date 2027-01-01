//! Apple's own editorial pages (New, Radio, search categories, rooms, curators), read from the
//! JSON that music.apple.com embeds in its HTML, plus parsing of music.apple.com links.

use anyhow::{anyhow, Result};
use serde::Serialize;
use serde_json::{json, Value};

use canto_core::{default_palette_for_seed, Album, Playlist, Track, TrackSource};

use crate::{api::lang, AppleMusicClient};

#[derive(Debug, Clone, Serialize, Default)]
#[serde(rename_all = "camelCase")]
pub struct WebPage {
    pub title: String,
    pub sections: Vec<WebSection>,
}

#[derive(Debug, Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct WebSection {
    pub title: String,
    /// "hero" | "tracks" | "square" | "wide" | "bricks"
    pub layout: String,
    /// Link behind the section title ("see all"), empty when there is none
    pub more_url: String,
    pub items: Vec<WebItem>,
    pub tracks: Vec<Track>,
}

#[derive(Debug, Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct WebItem {
    /// "album" | "playlist" | "station" | "artist" | "song" | "page"
    pub kind: String,
    pub id: String,
    pub heading: String,
    pub title: String,
    pub subtitle: String,
    pub artwork_url: String,
    pub url: String,
    pub palette: [String; 4],
    /// Ready-made `Album` / `Playlist` for the detail views, null otherwise
    pub data: Value,
}

/// What a music.apple.com link points at
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct AppleLink {
    /// "album" | "playlist" | "artist" | "song" | "station" | "search" | "page"
    pub kind: String,
    /// Catalog id, the search term, or the path for "page"
    pub id: String,
    /// `?i=` on an album link
    pub song_id: String,
}

/// Accepts https://music.apple.com/... and the music:// / itmss:// forms Apple hands to its apps.
/// The moment (unix seconds) a friend's song started, from a "listen along" link made by Canto
pub fn listen_start(raw: &str) -> Option<u64> {
    let query = raw.split_once('?')?.1.split('#').next()?;
    query.split('&').find_map(|p| p.strip_prefix("canto=")).and_then(|v| v.parse().ok())
}

pub fn parse_apple_link(raw: &str) -> Option<AppleLink> {
    let (scheme, rest) = raw.trim().split_once("://")?;
    if !["https", "http", "music", "musics", "itms", "itmss"].contains(&scheme) {
        return None;
    }
    let rest = rest.split('#').next()?;
    let (path, query) = rest.split_once('?').unwrap_or((rest, ""));
    let mut segs = path.split('/').filter(|s| !s.is_empty());
    let host = segs.next()?.to_ascii_lowercase();
    if !["music.apple.com", "geo.music.apple.com", "embed.music.apple.com", "beta.music.apple.com", "itunes.apple.com"]
        .contains(&host.as_str())
    {
        return None;
    }
    let mut segs: Vec<&str> = segs.collect();
    if segs.first().is_some_and(|s| s.len() == 2 && s.chars().all(|c| c.is_ascii_alphabetic())) {
        segs.remove(0);
    }
    let param = |k: &str| {
        query
            .split('&')
            .filter_map(|p| p.split_once('='))
            .find(|(n, _)| *n == k)
            .map(|(_, v)| urlencoding::decode(&v.replace('+', " ")).map(|c| c.into_owned()).unwrap_or_default())
            .unwrap_or_default()
    };
    // Ids end up in request URLs: letters, digits and the ". - _" that Apple uses, nothing else
    let safe = |s: &str| !s.is_empty() && s.chars().all(|c| c.is_ascii_alphanumeric() || ".-_".contains(c));
    let kind = *segs.first()?;
    let last = segs.last()?.trim_start_matches("id");
    let link = |kind: &str, id: &str, song: String| Some(AppleLink { kind: kind.into(), id: id.into(), song_id: song });
    match kind {
        "album" if safe(last) => {
            let song = param("i");
            link("album", last, if safe(&song) { song } else { String::new() })
        }
        "playlist" | "artist" | "song" | "station" if segs.len() > 1 && safe(last) => link(kind, last, String::new()),
        "search" => link("search", &param("term"), String::new()),
        "new" | "radio" | "room" | "multi-room" | "curator" | "genre" | "grouping" if segs.len() == 1 || safe(last) => {
            // The slug is only decoration for Apple, except that curator pages need one
            let id = match segs.len() {
                1 => kind.to_string(),
                _ if kind == "new" => segs.iter().filter(|s| safe(s)).copied().collect::<Vec<_>>().join("/"),
                2 => format!("{kind}/{last}"),
                _ => format!("{kind}/-/{last}"),
            };
            link("page", &id, String::new())
        }
        _ => None,
    }
}

fn text(v: &Value) -> String {
    v.as_str().unwrap_or("").to_string()
}

fn first_link(v: &Value) -> String {
    v.as_array()
        .map(|a| a.iter().filter_map(|x| x["title"].as_str()).collect::<Vec<_>>().join(", "))
        .unwrap_or_default()
}

fn parse_item(item: &Value, wide: bool) -> Option<WebItem> {
    let dest = &item["segue"]["destination"];
    // Category tiles describe themselves as an "editorialItem"; the real target is in the segue
    let desc = [&item["contentDescriptor"], &dest["contentDescriptor"], &dest["intent"]["contentDescriptor"]]
        .into_iter()
        .find(|d| {
            d["url"].as_str().is_some()
                && !matches!(d["kind"].as_str(), Some("editorialItem") | Some("musicVideo") | Some("concert"))
        })?;
    let raw_url = desc["url"].as_str()?;
    let url = if raw_url.starts_with('/') { format!("https://music.apple.com{raw_url}") } else { raw_url.to_string() };
    let link = parse_apple_link(&url)?;

    let title = match item["title"].as_str() {
        Some(t) => t.to_string(),
        None => first_link(&item["titleLinks"]),
    };
    // Live stations only carry their name for screen readers
    let title = if title.is_empty() { text(&item["accessibilityLabel"]) } else { title };
    let subtitle = [&item["subtitle"], &item["description"]]
        .into_iter()
        .find_map(|v| v.as_str())
        .map(str::to_string)
        .unwrap_or_else(|| first_link(&item["subtitleLinks"]));
    let art = &item["artwork"]["dictionary"];
    let (w, h, crop) = if wide { ("1040", "586", "sr") } else { ("600", "600", "bb") };
    let crop = item["artwork"]["cropStyle"].as_str().filter(|_| !wide).unwrap_or(crop);
    let artwork_url = text(&art["url"]).replace("{w}", w).replace("{h}", h).replace("{c}", crop).replace("{f}", "jpg");
    let mut palette = default_palette_for_seed(&title);
    for (slot, key) in [(0, "bgColor"), (1, "textColor2"), (2, "textColor1")] {
        if let Some(c) = art[key].as_str() {
            palette[slot] = format!("#{c}");
        }
    }

    let data = match link.kind.as_str() {
        "album" => json!(Album {
            artwork_url: artwork_url.clone(),
            palette: palette.clone(),
            ..album_stub(&link.id, &title, &subtitle)
        }),
        "playlist" => json!(Playlist {
            artwork_url: artwork_url.clone(),
            palette: palette.to_vec(),
            ..playlist_stub(&link.id, &title, &subtitle)
        }),
        _ => Value::Null,
    };
    Some(WebItem {
        kind: link.kind,
        id: link.id,
        heading: [&item["heading"], &item["headline"]].into_iter().find_map(|v| v.as_str()).unwrap_or("").to_string(),
        title,
        subtitle,
        artwork_url,
        url,
        palette,
        data,
    })
}

/// Enough of an album to open its page; the detail request fills in the rest
pub fn album_stub(id: &str, title: &str, artist: &str) -> Album {
    Album {
        id: format!("am_alb_{id}"),
        title: title.into(),
        artist: artist.into(),
        year: 0,
        genre: String::new(),
        artwork_url: String::new(),
        track_count: 0,
        quality_badge: String::new(),
        is_lossless: false,
        is_hi_res: false,
        is_atmos: false,
        source: TrackSource::AppleMusic,
        editorial_note: String::new(),
        record_label: String::new(),
        catalog_id: Some(id.into()),
        artist_id: None,
        palette: default_palette_for_seed(title),
    }
}

pub fn playlist_stub(id: &str, name: &str, description: &str) -> Playlist {
    Playlist {
        id: format!("am_pl_{id}"),
        name: name.into(),
        description: description.into(),
        artwork_url: String::new(),
        track_ids: Vec::new(),
        is_smart: false,
        source: TrackSource::AppleMusic,
        palette: Vec::new(),
        can_edit: false,
    }
}

/// Index of a track section and the song ids to look up for it
type Lookup = (usize, Vec<String>);

fn parse_page(html: &str) -> Result<(WebPage, Vec<Lookup>)> {
    let missing = || anyhow!("Apple page data not found");
    let start = html.find("serialized-server-data").ok_or_else(missing)?;
    let body = &html[start..];
    let open = body.find('>').ok_or_else(missing)? + 1;
    let end = body.find("</script>").ok_or_else(missing)?;
    let root: Value = serde_json::from_str(body.get(open..end).ok_or_else(missing)?)?;
    let list = root.as_array().or_else(|| root["data"].as_array()).ok_or_else(missing)?;
    let data = &list.first().ok_or_else(missing)?["data"];

    let mut page = WebPage { title: text(&data["title"]), sections: Vec::new() };
    let mut lookups = Vec::new();
    for s in data["sections"].as_array().ok_or_else(missing)? {
        let layout = match s["itemKind"].as_str().unwrap_or("") {
            "flowcaseLockup" => "hero",
            "trackLockup" => "tracks",
            "squareLockup" | "posterLockup" | "liveRadioGridLockup" => "square",
            "horizontalLockup" => "wide",
            "brickLockup" => "bricks",
            _ => continue,
        };
        let raw = s["items"].as_array().cloned().unwrap_or_default();
        let head = &s["header"]["item"];
        let more_url = text(&head["url"]);
        let mut section = WebSection {
            title: text(&head["titleLink"]["title"]),
            layout: layout.into(),
            more_url: if parse_apple_link(&more_url).is_some() { more_url } else { String::new() },
            items: Vec::new(),
            tracks: Vec::new(),
        };
        if layout == "tracks" {
            let ids: Vec<String> = raw
                .iter()
                .filter_map(|i| i["contentDescriptor"]["identifiers"]["storeAdamID"].as_str())
                .map(str::to_string)
                .collect();
            if ids.is_empty() {
                continue;
            }
            lookups.push((page.sections.len(), ids));
        } else {
            section.items = raw.iter().filter_map(|i| parse_item(i, matches!(layout, "hero" | "bricks"))).collect();
            if section.items.is_empty() {
                continue;
            }
        }
        page.sections.push(section);
    }
    if page.title.is_empty() {
        page.title = page.sections.first().map(|s| s.title.clone()).unwrap_or_default();
    }
    Ok((page, lookups))
}

impl AppleMusicClient {
    /// `path` is what follows the storefront on music.apple.com: "new", "radio", "search", "room/123"
    pub async fn fetch_web_page(&self, dev: &str, user: &str, storefront: &str, path: &str) -> Result<WebPage> {
        let sf = if storefront.is_empty() { "tr" } else { storefront };
        let html = self.get_text(&format!("https://music.apple.com/{sf}/{path}?{}", lang(sf))).await?;
        let (mut page, lookups) = parse_page(&html)?;
        for (idx, ids) in lookups {
            page.sections[idx].tracks = self.fetch_songs(dev, user, sf, &ids).await.unwrap_or_default();
        }
        page.sections.retain(|s| !s.items.is_empty() || !s.tracks.is_empty());
        Ok(page)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn link(raw: &str) -> Option<(String, String, String)> {
        parse_apple_link(raw).map(|l| (l.kind, l.id, l.song_id))
    }
    fn s(a: &str, b: &str, c: &str) -> Option<(String, String, String)> {
        Some((a.into(), b.into(), c.into()))
    }

    #[test]
    fn reads_listen_along_links() {
        let url = "https://music.apple.com/tr/song/1440882165?canto=1767240000";
        assert_eq!(listen_start(url), Some(1767240000));
        assert_eq!(parse_apple_link(url).unwrap().id, "1440882165");
        assert_eq!(listen_start("https://music.apple.com/tr/song/1440882165"), None);
        assert_eq!(listen_start("https://music.apple.com/tr/song/1?canto=x"), None);
    }

    #[test]
    fn parses_apple_music_links() {
        assert_eq!(
            link("https://music.apple.com/tr/album/nicotine-feat-bruhnice-sabz/1502350403?i=1502350406"),
            s("album", "1502350403", "1502350406")
        );
        assert_eq!(link("music://music.apple.com/us/album/1502350403"), s("album", "1502350403", ""));
        assert_eq!(link("https://itunes.apple.com/tr/album/x/id1502350403?l=tr"), s("album", "1502350403", ""));
        assert_eq!(
            link("https://music.apple.com/tr/playlist/bug%C3%BCn%C3%BCn-hitleri/pl.f4d106fed2bd41149aaacabb233eb5eb?l=tr"),
            s("playlist", "pl.f4d106fed2bd41149aaacabb233eb5eb", "")
        );
        assert_eq!(link("https://music.apple.com/tr/artist/tarkan/966213"), s("artist", "966213", ""));
        assert_eq!(link("https://music.apple.com/tr/song/medcezir/6836713442"), s("song", "6836713442", ""));
        assert_eq!(link("https://music.apple.com/tr/station/x/ra.1740613859"), s("station", "ra.1740613859", ""));
        assert_eq!(link("https://music.apple.com/tr/search?term=ahmet+kaya"), s("search", "ahmet kaya", ""));
        assert_eq!(link("https://music.apple.com/tr/room/6854841650"), s("page", "room/6854841650", ""));
        assert_eq!(link("https://music.apple.com/tr/curator/hits/1/"), s("page", "curator/-/1", ""));
    }

    #[test]
    fn rejects_foreign_and_unsafe_links() {
        for bad in [
            "https://evil.com/tr/album/x/1",
            "https://music.apple.com.evil.com/tr/album/x/1",
            "https://music.apple.com@evil.com/tr/album/x/1",
            "file:///etc/passwd",
            "https://music.apple.com/tr/album/x/..%2F..%2Fme",
            "https://music.apple.com/tr/music-video/x/1",
            "https://music.apple.com/",
            "",
        ] {
            assert_eq!(link(bad), None, "{bad}");
        }
    }

    #[test]
    fn reads_sections_out_of_the_page() {
        let data = json!([{ "data": { "sections": [
            { "itemKind": "squareLockup",
              "header": { "item": { "titleLink": { "title": "Yeni" }, "url": "https://music.apple.com/tr/room/5" } },
              "items": [{ "titleLinks": [{ "title": "Albüm" }], "subtitleLinks": [{ "title": "A" }, { "title": "B" }],
                "artwork": { "dictionary": { "url": "https://x/{w}x{h}{c}.{f}", "bgColor": "102030" } },
                "contentDescriptor": { "kind": "album", "url": "https://music.apple.com/tr/album/a/12?l=tr" } }] },
            { "itemKind": "trackLockup", "items": [{ "contentDescriptor": { "identifiers": { "storeAdamID": "77" } } }] },
            { "itemKind": "linkComponentModel", "items": [{}] }
        ] } }]);
        let html = format!("<html><script id=\"serialized-server-data\">{data}</script>");
        let (page, lookups) = parse_page(&html).unwrap();
        assert_eq!(page.sections.len(), 2);
        let it = &page.sections[0].items[0];
        assert_eq!((it.kind.as_str(), it.subtitle.as_str()), ("album", "A, B"));
        assert_eq!(it.artwork_url, "https://x/600x600bb.jpg");
        assert_eq!(it.data["palette"][0], "#102030");
        assert_eq!(lookups, vec![(1, vec!["77".to_string()])]);
        assert!(parse_page("<html></html>").is_err());
    }
}

use std::path::Path;

use anyhow::Result;
use serde::Deserialize;

use canto_core::{LyricLine, LyricWord, LyricsResult};

#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
struct LrcLibResponse {
    synced_lyrics: Option<String>,
    plain_lyrics: Option<String>,
}

/// Fetch real time-synced lyrics:
/// 1) Check sidecar `.lrc` next to local audio file
/// 2) Query public LRCLIB API (free, open, no API key required)
pub async fn fetch_synced_lyrics(
    title: &str,
    artist: &str,
    album: &str,
    duration_sec: u64,
    local_file_path: Option<&str>,
) -> Result<LyricsResult> {
    if let Some(p) = local_file_path {
        let lrc_path = Path::new(p).with_extension("lrc");
        if lrc_path.exists() {
            if let Ok(raw) = std::fs::read_to_string(&lrc_path) {
                let lines = parse_lrc(&raw);
                if !lines.is_empty() {
                    return Ok(LyricsResult {
                        synced: true,
                        lines,
                        plain: raw,
                        source_label: "Local .lrc".to_string(),
                        ..Default::default()
                    });
                }
            }
        }
    }

    let client = reqwest::Client::builder()
        .user_agent(concat!("Canto/", env!("CARGO_PKG_VERSION"), " (https://github.com/sleax-dev/canto)"))
        .timeout(std::time::Duration::from_secs(15))
        .build()?;

    let mut url = format!(
        "https://lrclib.net/api/get?track_name={}&artist_name={}",
        urlencoding::encode(title),
        urlencoding::encode(artist)
    );
    if !album.is_empty() && album != "Unknown Album" {
        url.push_str(&format!("&album_name={}", urlencoding::encode(album)));
    }
    if duration_sec > 0 {
        url.push_str(&format!("&duration={duration_sec}"));
    }

    let resp = client.get(&url).send().await?;
    if resp.status().is_success() {
        let body: LrcLibResponse = resp.json().await?;
        if let Some(synced) = body.synced_lyrics {
            let lines = parse_lrc(&synced);
            if !lines.is_empty() {
                return Ok(LyricsResult {
                    synced: true,
                    lines,
                    plain: body.plain_lyrics.unwrap_or(synced),
                    source_label: "LRCLIB · Senkron".to_string(),
                    ..Default::default()
                });
            }
        }
        if let Some(plain) = body.plain_lyrics {
            let lines = plain
                .lines()
                .filter(|l| !l.trim().is_empty())
                .map(|l| LyricLine { text: l.trim().to_string(), ..Default::default() })
                .collect();
            return Ok(LyricsResult {
                synced: false,
                lines,
                plain,
                source_label: "LRCLIB".to_string(),
                ..Default::default()
            });
        }
    }

    Ok(LyricsResult::default())
}

pub fn parse_lrc(raw: &str) -> Vec<LyricLine> {
    let mut lines = Vec::new();
    for line in raw.lines() {
        let trimmed = line.trim();
        if !trimmed.starts_with('[') {
            continue;
        }
        let mut rest = trimmed;
        let mut timestamps = Vec::new();
        while rest.starts_with('[') {
            if let Some(close) = rest.find(']') {
                let tag = &rest[1..close];
                if let Some(ms) = parse_lrc_timestamp(tag) {
                    timestamps.push(ms);
                }
                rest = &rest[close + 1..];
            } else {
                break;
            }
        }
        let text = rest.trim().to_string();
        if text.is_empty() {
            continue;
        }
        for ts in timestamps {
            lines.push(LyricLine { time_ms: ts, text: text.clone(), ..Default::default() });
        }
    }
    lines.sort_by_key(|l| l.time_ms);
    for i in 0..lines.len() {
        if lines[i].end_ms == 0 {
            lines[i].end_ms = lines.get(i + 1).map(|n| n.time_ms).unwrap_or(lines[i].time_ms + 4000);
        }
    }
    lines
}

fn parse_lrc_timestamp(tag: &str) -> Option<u64> {
    let (min_s, sec_s) = tag.split_once(':')?;
    let mins: u64 = min_s.trim().parse().ok()?;
    let (sec_whole, frac_ms) = if let Some((s, f)) = sec_s.split_once('.') {
        let s_val: u64 = s.trim().parse().ok()?;
        let f_trim = f.trim();
        let ms = match f_trim.len() {
            1 => f_trim.parse::<u64>().ok()? * 100,
            2 => f_trim.parse::<u64>().ok()? * 10,
            3 => f_trim.parse::<u64>().ok()?,
            _ => f_trim.get(0..3)?.parse::<u64>().ok()?,
        };
        (s_val, ms)
    } else {
        (sec_s.trim().parse::<u64>().ok()?, 0)
    };
    Some(mins * 60_000 + sec_whole * 1000 + frac_ms)
}

/// Parse official Apple Music TTML synced lyrics — preserves word/syllable `<span begin/end>` karaoke timing & duet alignment (`ttm:agent="v2"`)!
pub fn parse_apple_ttml(ttml: &str) -> LyricsResult {
    let mut lines = Vec::new();
    let mut rest = ttml;
    let second_singer = second_singer_id(ttml);

    while let Some(p_start) = rest.find("<p ") {
        rest = &rest[p_start + 3..];
        let Some(tag_end) = rest.find('>') else {
            break;
        };
        let attrs = &rest[..tag_end];
        rest = &rest[tag_end + 1..];
        let Some(p_close) = rest.find("</p>") else {
            break;
        };
        let inner = &rest[..p_close];
        rest = &rest[p_close + 4..];

        let begin_ms = extract_xml_attr(attrs, "begin").and_then(|v| parse_ttml_time(&v)).unwrap_or(0);
        let end_ms = extract_xml_attr(attrs, "end").and_then(|v| parse_ttml_time(&v)).unwrap_or(begin_ms + 3500);
        let agent = extract_xml_attr(attrs, "ttm:agent").unwrap_or_default();
        let is_duet = second_singer.as_deref() == Some(agent.as_str());

        let (main, backing) = split_backing_vocals(inner);
        let words = parse_ttml_spans(&main, begin_ms, end_ms);
        let mut bg_words = parse_ttml_spans(&backing, begin_ms, end_ms);
        // Apple drops the brackets around backing vocals, their size already says it
        for w in &mut bg_words {
            w.text = w.text.replace(['(', ')'], "");
        }
        bg_words.retain(|w| !w.text.is_empty());
        let text = if !words.is_empty() {
            let mut s = String::new();
            for (idx, w) in words.iter().enumerate() {
                s.push_str(&w.text);
                if w.trailing_space && idx + 1 < words.len() {
                    s.push(' ');
                }
            }
            collapse_spaces(&s)
        } else {
            collapse_spaces(&decode_xml_entities(&strip_xml_tags(&main)))
        };

        if !text.is_empty() {
            lines.push(LyricLine { time_ms: begin_ms, end_ms, text, words, is_duet, bg_words });
        }
    }

    lines.sort_by_key(|l| l.time_ms);
    let has_word_sync = lines.iter().any(|l| !l.words.is_empty());
    let synced = has_word_sync || lines.iter().any(|l| l.time_ms > 0);
    let plain = lines.iter().map(|l| l.text.as_str()).collect::<Vec<_>>().join("\n");

    LyricsResult {
        synced,
        lines,
        plain,
        source_label: if has_word_sync {
            "Apple Music · Kelime Senkronu".to_string()
        } else if synced {
            "Apple Music · Senkron".to_string()
        } else {
            "Apple Music".to_string()
        },
        songwriters: between_all(ttml, "<songwriter>", "</songwriter>"),
    }
}

fn between_all(s: &str, open: &str, close: &str) -> Vec<String> {
    s.split(open)
        .skip(1)
        .filter_map(|c| c.split_once(close))
        .map(|(v, _)| decode_xml_entities(v.trim()))
        .filter(|v| !v.is_empty())
        .collect()
}

/// Apple right-aligns the second singer only; group lines ("everyone") stay on the left
fn second_singer_id(ttml: &str) -> Option<String> {
    ttml.split("<ttm:agent ")
        .skip(1)
        .filter_map(|c| c.split_once('>'))
        .filter(|(attrs, _)| extract_xml_attr(attrs, "type").as_deref() == Some("person"))
        .nth(1)
        .and_then(|(attrs, _)| extract_xml_attr(attrs, "xml:id"))
}

/// Takes the `<span ttm:role="x-bg">...</span>` wrappers (with their nested spans) out of a line
fn split_backing_vocals(inner: &str) -> (String, String) {
    let (mut main, mut backing, mut rest) = (String::new(), String::new(), inner);
    while let Some(start) = rest.find("<span ttm:role=\"x-bg\"") {
        main.push_str(&rest[..start]);
        let tail = &rest[start..];
        let (mut depth, mut pos) = (0usize, 0usize);
        loop {
            let close = tail[pos..].find("</span>").map(|i| pos + i);
            let open = tail[pos..].find("<span").map(|i| pos + i);
            match (open, close) {
                (Some(o), Some(c)) if o < c => {
                    depth += 1;
                    pos = o + 5;
                }
                (_, Some(c)) => {
                    depth = depth.saturating_sub(1);
                    pos = c + 7;
                    if depth == 0 {
                        break;
                    }
                }
                (_, None) => {
                    pos = tail.len();
                    break;
                }
            }
        }
        let wrapper = &tail[..pos];
        backing.push_str(wrapper.split_once('>').map(|(_, b)| b).unwrap_or(""));
        backing.push(' ');
        rest = &tail[pos..];
    }
    main.push_str(rest);
    (main, backing)
}

fn parse_ttml_spans(inner: &str, line_begin: u64, line_end: u64) -> Vec<LyricWord> {
    let mut words = Vec::new();
    let mut rest = inner;

    while let Some(sp_start) = rest.find("<span ") {
        rest = &rest[sp_start + 6..];
        let Some(tag_end) = rest.find('>') else {
            break;
        };
        let attrs = &rest[..tag_end];
        rest = &rest[tag_end + 1..];

        let Some(sp_close) = rest.find("</span>") else {
            break;
        };
        let span_body = &rest[..sp_close];
        rest = &rest[sp_close + 7..];

        // Only treat timed spans as word/syllable tokens
        let Some(w_start) = extract_xml_attr(attrs, "begin").and_then(|v| parse_ttml_time(&v)) else {
            continue;
        };
        let w_end = extract_xml_attr(attrs, "end")
            .and_then(|v| parse_ttml_time(&v))
            .unwrap_or_else(|| (w_start + 350).min(line_end.max(line_begin + 350)));

        let raw_text = decode_xml_entities(&strip_xml_tags(span_body));
        let clean = raw_text.trim().to_string();
        if clean.is_empty() {
            continue;
        }
        // Check if whitespace follows this </span> in the TTML source (distinguishes whole words vs split syllables!)
        let trailing_space =
            rest.starts_with(' ') || rest.starts_with('\n') || rest.starts_with('\t') || raw_text.ends_with(' ');

        words.push(LyricWord { start_ms: w_start, end_ms: w_end.max(w_start + 60), text: clean, trailing_space });
    }

    words
}

fn extract_xml_attr(attrs: &str, name: &str) -> Option<String> {
    let needle = format!("{name}=\"");
    let pos = attrs.find(&needle)?;
    let after = &attrs[pos + needle.len()..];
    let end = after.find('"')?;
    Some(after[..end].to_string())
}

fn parse_ttml_time(raw: &str) -> Option<u64> {
    let s = raw.trim().trim_end_matches('s');
    let parts: Vec<&str> = s.split(':').collect();
    let parse_secs = |sec_str: &str| -> Option<u64> {
        if let Some((w, f)) = sec_str.split_once('.') {
            let whole: u64 = w.parse().ok()?;
            let ms = match f.len() {
                0 => 0,
                1 => f.parse::<u64>().ok()? * 100,
                2 => f.parse::<u64>().ok()? * 10,
                3 => f.parse::<u64>().ok()?,
                _ => f[..3].parse::<u64>().ok()?,
            };
            Some(whole * 1000 + ms)
        } else {
            Some(sec_str.parse::<u64>().ok()? * 1000)
        }
    };
    match parts.len() {
        1 => parse_secs(parts[0]),
        2 => {
            let m: u64 = parts[0].parse().ok()?;
            Some(m * 60_000 + parse_secs(parts[1])?)
        }
        3 => {
            let h: u64 = parts[0].parse().ok()?;
            let m: u64 = parts[1].parse().ok()?;
            Some(h * 3_600_000 + m * 60_000 + parse_secs(parts[2])?)
        }
        _ => None,
    }
}

fn strip_xml_tags(s: &str) -> String {
    let mut out = String::with_capacity(s.len());
    let mut in_tag = false;
    for ch in s.chars() {
        match ch {
            '<' => {
                in_tag = true;
                out.push(' ');
            }
            '>' => in_tag = false,
            _ if !in_tag => out.push(ch),
            _ => {}
        }
    }
    out
}

fn decode_xml_entities(s: &str) -> String {
    s.replace("&amp;", "&")
        .replace("&apos;", "'")
        .replace("&#39;", "'")
        .replace("&quot;", "\"")
        .replace("&lt;", "<")
        .replace("&gt;", ">")
}

fn collapse_spaces(s: &str) -> String {
    s.split_whitespace().collect::<Vec<_>>().join(" ")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_apple_ttml_line_and_word_synced() {
        let sample = r#"<tt><head><metadata><ttm:agent type="person" xml:id="v1"/><ttm:agent type="person" xml:id="v2"/></metadata></head><body dur="02:51"><div><p begin="00:12.500" end="00:16.200" ttm:agent="v1"><span begin="00:12.500" end="00:13.100">Sonumuz</span> <span begin="00:13.150" end="00:14.800">Medcezir &amp; Aşk</span></p><p begin="1:05.10" end="1:09.00" ttm:agent="v2">Kalmadı mı yarim?</p></div></body></tt>"#;
        let res = parse_apple_ttml(sample);
        assert!(res.synced);
        assert_eq!(res.lines.len(), 2);
        assert_eq!(res.lines[0].time_ms, 12_500);
        assert_eq!(res.lines[0].text, "Sonumuz Medcezir & Aşk");
        assert_eq!(res.lines[0].words.len(), 2);
        assert_eq!(res.lines[0].words[0].text, "Sonumuz");
        assert_eq!(res.lines[0].words[0].start_ms, 12_500);
        assert_eq!(res.lines[0].words[0].end_ms, 13_100);
        assert!(res.lines[0].words[0].trailing_space);
        assert!(!res.lines[0].is_duet);
        assert_eq!(res.lines[1].time_ms, 65_100);
        assert!(res.lines[1].is_duet);
    }

    #[test]
    fn separates_backing_vocals_and_group_lines() {
        let sample = r#"<tt><head><metadata><ttm:agent type="person" xml:id="v1"/><ttm:agent type="group" xml:id="v1000"/><songwriters><songwriter>A &amp; B</songwriter></songwriters></metadata></head><body><p begin="1.0" end="4.0" ttm:agent="v1000"><span begin="1.0" end="1.5">Said</span> <span ttm:role="x-bg"><span begin="2.0" end="2.4">(Sight,</span> <span begin="2.4" end="3.0">hindsight)</span></span> <span begin="3.1" end="3.9">now</span></p></body></tt>"#;
        let res = parse_apple_ttml(sample);
        let line = &res.lines[0];
        assert_eq!(line.text, "Said now");
        let bg: Vec<_> = line.bg_words.iter().map(|w| w.text.as_str()).collect();
        assert_eq!(bg, ["Sight,", "hindsight"]);
        assert!(!line.is_duet);
        assert_eq!(res.songwriters, ["A & B"]);
    }
}

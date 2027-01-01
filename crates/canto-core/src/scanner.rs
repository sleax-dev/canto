use std::path::Path;

use lofty::file::{AudioFile, TaggedFileExt};
use lofty::probe::Probe;
use lofty::tag::Accessor;
use sha2::{Digest, Sha256};
use walkdir::WalkDir;

use crate::models::{default_palette_for_seed, Track, TrackSource};

const SUPPORTED_EXTS: &[&str] = &["flac", "alac", "m4a", "mp3", "wav", "aiff", "aif", "ogg", "opus"];

/// Copies music files (or the ones inside folders) into `folder`. Returns how many are new there.
pub fn copy_music_into(folder: &Path, sources: &[std::path::PathBuf]) -> std::io::Result<usize> {
    std::fs::create_dir_all(folder)?;
    let folder = folder.canonicalize()?;
    let mut copied = 0;
    for file in sources.iter().flat_map(|s| WalkDir::new(s).into_iter().filter_map(|e| e.ok())) {
        let path = file.path();
        let ext = path.extension().and_then(|e| e.to_str()).unwrap_or_default();
        let wanted = path.is_file() && SUPPORTED_EXTS.contains(&ext.to_ascii_lowercase().as_str());
        if !wanted || path.canonicalize().is_ok_and(|p| p.starts_with(&folder)) {
            continue;
        }
        let stem = path.file_stem().and_then(|s| s.to_str()).unwrap_or("Music");
        let size = path.metadata()?.len();
        // Never over another song: the same file is skipped, a different one gets a number
        let free =
            (1..).map(|n| folder.join(if n == 1 { format!("{stem}.{ext}") } else { format!("{stem} {n}.{ext}") }));
        for target in free {
            match target.metadata() {
                Ok(m) if m.len() == size => break,
                Ok(_) => continue,
                Err(_) => {
                    std::fs::copy(path, &target)?;
                    copied += 1;
                    break;
                }
            }
        }
    }
    Ok(copied)
}

pub fn scan_music_directory(dir: &Path, artwork_cache_dir: &Path) -> Vec<Track> {
    if !dir.exists() {
        return Vec::new();
    }
    let _ = std::fs::create_dir_all(artwork_cache_dir);
    let mut tracks = Vec::new();

    for entry in WalkDir::new(dir).follow_links(true).into_iter().filter_map(|e| e.ok()) {
        let path = entry.path();
        if !path.is_file() {
            continue;
        }
        let ext = path.extension().and_then(|e| e.to_str()).map(|s| s.to_ascii_lowercase()).unwrap_or_default();
        if !SUPPORTED_EXTS.contains(&ext.as_str()) {
            continue;
        }

        if let Some(track) = parse_local_track(path, &ext, artwork_cache_dir) {
            tracks.push(track);
        }
    }

    tracks.sort_by(|a, b| {
        a.album
            .cmp(&b.album)
            .then(a.disc_number.cmp(&b.disc_number))
            .then(a.track_number.cmp(&b.track_number))
            .then(a.title.cmp(&b.title))
    });
    tracks
}

fn parse_local_track(path: &Path, ext: &str, artwork_cache_dir: &Path) -> Option<Track> {
    let tagged = Probe::open(path).ok()?.read().ok()?;
    let props = tagged.properties();
    let tag = tagged.primary_tag().or_else(|| tagged.first_tag());

    let fallback_title = path.file_stem().and_then(|s| s.to_str()).unwrap_or("Unknown Track").to_string();

    let title =
        tag.and_then(|t| t.title().map(|s| s.into_owned())).filter(|s| !s.trim().is_empty()).unwrap_or(fallback_title);
    let artist = tag
        .and_then(|t| t.artist().map(|s| s.into_owned()))
        .filter(|s| !s.trim().is_empty())
        .unwrap_or_else(|| "Unknown Artist".to_string());
    let album = tag
        .and_then(|t| t.album().map(|s| s.into_owned()))
        .filter(|s| !s.trim().is_empty())
        .unwrap_or_else(|| "Unknown Album".to_string());
    let genre = tag.and_then(|t| t.genre().map(|s| s.into_owned())).unwrap_or_else(|| "Music".to_string());
    let year = tag.and_then(|t| t.year()).unwrap_or(0);
    let track_number = tag.and_then(|t| t.track()).unwrap_or(0);
    let disc_number = tag.and_then(|t| t.disk()).unwrap_or(1);
    let duration_ms = props.duration().as_millis() as u64;

    let sample_rate = props.sample_rate().unwrap_or(44_100);
    let bit_depth = props.bit_depth().unwrap_or(16);
    let audio_bitrate = props.audio_bitrate().unwrap_or(0);

    let is_lossless = matches!(ext, "flac" | "alac" | "wav" | "aiff" | "aif") || (ext == "m4a" && audio_bitrate > 500);
    let is_hi_res = is_lossless && (bit_depth >= 24 || sample_rate > 48_000);

    let quality_badge = if is_hi_res {
        let khz = (sample_rate as f32) / 1000.0;
        let khz_str = if (khz.fract()).abs() < 0.05 { format!("{:.0}", khz) } else { format!("{:.1}", khz) };
        format!("Hi-Res Lossless · {}-bit/{} kHz {}", bit_depth, khz_str, ext.to_ascii_uppercase())
    } else if is_lossless {
        format!("Lossless · {}-bit/{:.1} kHz {}", bit_depth, (sample_rate as f32) / 1000.0, ext.to_ascii_uppercase())
    } else if audio_bitrate > 0 {
        format!("{} {} kbps", ext.to_ascii_uppercase(), audio_bitrate)
    } else {
        ext.to_ascii_uppercase()
    };

    let id = short_hash(&path.to_string_lossy());
    let album_id = format!("alb_{}", short_hash(&format!("{artist}::{album}")));

    // Cache embedded artwork once per album/picture hash
    let mut artwork_url = String::new();
    if let Some(t) = tag {
        if let Some(pic) = t.pictures().first() {
            let pic_hash = short_hash(&format!("{}::{}", album_id, pic.data().len()));
            let art_ext = match pic.mime_type() {
                Some(lofty::picture::MimeType::Png) => "png",
                _ => "jpg",
            };
            let art_path = artwork_cache_dir.join(format!("{pic_hash}.{art_ext}"));
            if !art_path.exists() {
                let _ = std::fs::write(&art_path, pic.data());
            }
            if art_path.exists() {
                artwork_url = format!("file://{}", art_path.to_string_lossy());
            }
        }
    }

    // Fallback to folder cover.jpg / folder.png if no embedded art
    if artwork_url.is_empty() {
        if let Some(parent) = path.parent() {
            for candidate in ["cover.jpg", "cover.png", "folder.jpg", "front.jpg", "artwork.jpg"] {
                let p = parent.join(candidate);
                if p.exists() {
                    artwork_url = format!("file://{}", p.to_string_lossy());
                    break;
                }
            }
        }
    }

    let palette = default_palette_for_seed(&format!("{artist}-{album}"));

    Some(Track {
        id: format!("loc_{id}"),
        title,
        artist,
        album,
        album_id,
        track_number,
        disc_number,
        duration_ms,
        year,
        genre,
        artwork_url,
        source: TrackSource::Local,
        file_path: Some(path.to_string_lossy().to_string()),
        apple_id: None,
        preview_url: None,
        artist_id: None,
        quality_badge,
        is_lossless,
        is_hi_res,
        is_atmos: false,
        is_explicit: false,
        is_favorite: false,
        palette,
        queued: String::new(),
    })
}

fn short_hash(input: &str) -> String {
    let mut hasher = Sha256::new();
    hasher.update(input.as_bytes());
    let digest = hasher.finalize();
    digest[..8].iter().map(|b| format!("{b:02x}")).collect()
}

/// Write updated metadata tags back to a local audio file (FLAC, MP3, M4A/ALAC, WAV, OGG)
pub fn write_track_tags(
    file_path: &str,
    title: &str,
    artist: &str,
    album: &str,
    genre: &str,
    year: u32,
) -> anyhow::Result<()> {
    use lofty::config::WriteOptions;
    use lofty::tag::TagExt;

    let path = Path::new(file_path);
    if !path.exists() {
        anyhow::bail!("file not found: {file_path}");
    }
    let mut tagged_file = lofty::read_from_path(path)?;
    let tag_type = tagged_file.primary_tag_type();
    if tagged_file.primary_tag_mut().is_none() {
        tagged_file.insert_tag(lofty::tag::Tag::new(tag_type));
    }
    if let Some(tag) = tagged_file.primary_tag_mut() {
        if !title.trim().is_empty() {
            tag.set_title(title.trim().to_string());
        }
        if !artist.trim().is_empty() {
            tag.set_artist(artist.trim().to_string());
        }
        if !album.trim().is_empty() {
            tag.set_album(album.trim().to_string());
        }
        if !genre.trim().is_empty() {
            tag.set_genre(genre.trim().to_string());
        }
        if year > 0 {
            tag.set_year(year);
        }
        tag.save_to_path(path, WriteOptions::default())?;
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn copying_music_never_overwrites_another_song() {
        let dir = std::env::temp_dir().join(format!("canto-copy-{}", std::process::id()));
        let (from, to) = (dir.join("from/sub"), dir.join("to"));
        std::fs::create_dir_all(&from).unwrap();
        std::fs::create_dir_all(&to).unwrap();
        std::fs::write(from.join("a.mp3"), b"new song").unwrap();
        std::fs::write(from.join("notes.txt"), b"x").unwrap();
        std::fs::write(to.join("a.mp3"), b"other").unwrap();
        assert_eq!(copy_music_into(&to, &[dir.join("from")]).unwrap(), 1);
        assert_eq!(std::fs::read(to.join("a.mp3")).unwrap(), b"other");
        assert_eq!(std::fs::read(to.join("a 2.mp3")).unwrap(), b"new song");
        // Again, and from the folder itself: nothing to do
        assert_eq!(copy_music_into(&to, &[dir.join("from"), to.clone()]).unwrap(), 0);
        std::fs::remove_dir_all(&dir).unwrap();
    }
}

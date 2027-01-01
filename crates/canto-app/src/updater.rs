//! Finds new releases on GitHub. The AppImage replaces itself with a signed download, an installed Canto on
//! Windows runs the signed setup program when it is closed; other copies are only told about the new version.

use std::path::{Path, PathBuf};

use anyhow::{bail, ensure, Context, Result};
use serde::{Deserialize, Serialize};

pub const CURRENT: &str = env!("CARGO_PKG_VERSION");
const FEED: &str = "https://api.github.com/repos/sleax-dev/canto/releases/latest";
#[cfg(not(windows))]
const ASSET: &str = "Canto-x86_64.AppImage";
#[cfg(windows)]
const ASSET: &str = "Canto-Setup-x86_64.exe";
/// How a program file begins
const PROGRAM: &[u8] = if cfg!(windows) { b"MZ" } else { b"\x7fELF" };
/// The private half signs releases in CI; a file it did not sign is never started
const PUBLIC_KEY: &str = include_str!("../../../packaging/canto.pub");

#[derive(Debug, Clone, Deserialize)]
struct Release {
    tag_name: String,
    html_url: String,
    #[serde(default)]
    body: String,
    #[serde(default)]
    assets: Vec<Asset>,
}

#[derive(Debug, Clone, Deserialize)]
struct Asset {
    name: String,
    browser_download_url: String,
}

#[derive(Debug, Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Update {
    pub version: String,
    pub notes: String,
    pub page: String,
    pub can_install: bool,
    #[serde(skip)]
    file: String,
    #[serde(skip)]
    signature: String,
}

fn numbers(version: &str) -> Option<[u32; 3]> {
    let mut parts = version.trim_start_matches('v').split('.').map(|p| p.parse().ok());
    let out = [parts.next()??, parts.next()??, parts.next()??];
    parts.next().is_none().then_some(out)
}

fn is_newer(other: &str, than: &str) -> bool {
    matches!((numbers(other), numbers(than)), (Some(a), Some(b)) if a > b)
}

/// Where a new setup program waits until Canto is closed
#[cfg(windows)]
pub fn setup_file() -> PathBuf {
    std::env::temp_dir().join(ASSET)
}

#[cfg(windows)]
static SETUP_READY: std::sync::atomic::AtomicBool = std::sync::atomic::AtomicBool::new(false);

#[cfg(windows)]
pub fn setup_ready() -> bool {
    SETUP_READY.load(std::sync::atomic::Ordering::Relaxed)
}

/// Where the download goes: the AppImage itself when it may be replaced, or the setup program of an installed copy
fn own_file() -> Option<PathBuf> {
    #[cfg(windows)]
    let file = std::env::current_exe().ok()?.with_file_name("unins000.exe").exists().then(setup_file)?;
    #[cfg(not(windows))]
    let file = PathBuf::from(std::env::var_os("APPIMAGE")?);
    let probe = file.with_extension("part");
    std::fs::File::create(&probe).ok()?;
    let _ = std::fs::remove_file(probe);
    Some(file)
}

fn client() -> Result<reqwest::Client> {
    Ok(reqwest::Client::builder()
        .user_agent(concat!("canto/", env!("CARGO_PKG_VERSION")))
        .connect_timeout(std::time::Duration::from_secs(15))
        .read_timeout(std::time::Duration::from_secs(30))
        .build()?)
}

/// What to tell the user when looking for updates did not work
pub fn reason(error: &anyhow::Error) -> &'static str {
    match error.downcast_ref::<reqwest::Error>() {
        Some(e) if e.is_connect() || e.is_timeout() => "GitHub cannot be reached. Check your connection",
        Some(e) => match e.status().map(|s| s.as_u16()) {
            Some(404) => "No release has been published yet",
            Some(403 | 429) => "GitHub is answering too many questions right now. Try again in an hour",
            _ => "GitHub did not answer as expected. Try again later",
        },
        None => "GitHub did not answer as expected. Try again later",
    }
}

/// Some when there is something newer
pub async fn check() -> Result<Option<Update>> {
    // Lets a build be tried against another feed; what it offers still has to be signed
    let feed = std::env::var("CANTO_UPDATE_FEED").unwrap_or_else(|_| FEED.into());
    let release: Release = client()?.get(feed).send().await?.error_for_status()?.json().await?;
    if !is_newer(&release.tag_name, CURRENT) {
        return Ok(None);
    }
    let link = |name: &str| {
        release.assets.iter().find(|a| a.name == name).map(|a| a.browser_download_url.clone()).unwrap_or_default()
    };
    let (file, signature) = (link(ASSET), link(&format!("{ASSET}.minisig")));
    Ok(Some(Update {
        version: release.tag_name.trim_start_matches('v').to_string(),
        notes: release.body,
        page: release.html_url,
        can_install: !file.is_empty() && !signature.is_empty() && own_file().is_some(),
        file,
        signature,
    }))
}

/// Download, check the signature, then swap the files in one step. Canto keeps running from the
/// old one until it is restarted. `progress` gets whole percents.
pub async fn install(update: &Update, progress: impl Fn(u8)) -> Result<()> {
    let target = own_file().context("this copy cannot replace itself")?;
    let http = client()?;
    let signature = http.get(&update.signature).send().await?.error_for_status()?.text().await?;
    let mut answer = http.get(&update.file).send().await?.error_for_status()?;
    let total = answer.content_length().unwrap_or(0).max(1);
    let (mut data, mut shown) = (Vec::with_capacity(total as usize), 0);
    while let Some(piece) = answer.chunk().await? {
        data.extend_from_slice(&piece);
        let now = (data.len() as u64 * 100 / total).min(100) as u8;
        if now != shown {
            shown = now;
            progress(now);
        }
    }
    verify(&data, &signature, PUBLIC_KEY)?;
    tokio::task::spawn_blocking(move || replace(&target, &data)).await??;
    #[cfg(windows)]
    SETUP_READY.store(true, std::sync::atomic::Ordering::Relaxed);
    Ok(())
}

fn verify(data: &[u8], signature: &str, key: &str) -> Result<()> {
    let key = minisign_verify::PublicKey::decode(key).map_err(|e| anyhow::anyhow!("public key: {e}"))?;
    let signature = minisign_verify::Signature::decode(signature).map_err(|e| anyhow::anyhow!("signature: {e}"))?;
    if let Err(e) = key.verify(data, &signature, false) {
        bail!("the download is not signed by Canto: {e}");
    }
    Ok(())
}

fn replace(target: &Path, data: &[u8]) -> Result<()> {
    ensure!(data.starts_with(PROGRAM), "the download is not a program");
    let part = target.with_extension("part");
    std::fs::write(&part, data)?;
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        std::fs::set_permissions(&part, std::fs::Permissions::from_mode(0o755))?;
    }
    std::fs::rename(&part, target).inspect_err(|_| {
        let _ = std::fs::remove_file(&part);
    })?;
    Ok(())
}

/// The part of the changelog about this version, without its heading
pub fn release_notes() -> String {
    notes_for(include_str!("../../../CHANGELOG.md"), CURRENT)
}

fn notes_for(changelog: &str, version: &str) -> String {
    let mut lines = changelog.lines().skip_while(|l| !l.starts_with(&format!("## {version}")));
    lines.next();
    lines.take_while(|l| !l.starts_with("## ")).collect::<Vec<_>>().join("\n").trim().to_string()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn compares_versions_by_number() {
        assert!(is_newer("v0.10.0", "0.9.9"));
        assert!(!is_newer("v0.1.0", "0.1.0"));
        assert!(!is_newer("v0.0.9", "0.1.0"));
        assert!(!is_newer("nightly", "0.1.0"));
    }

    #[tokio::test]
    async fn says_why_looking_for_updates_failed() {
        let ask = |answer: &'static str| async move {
            let server = tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();
            let url = format!("http://{}", server.local_addr().unwrap());
            tokio::spawn(async move {
                use tokio::io::{AsyncReadExt, AsyncWriteExt};
                let (mut stream, _) = server.accept().await.unwrap();
                let _ = stream.read(&mut [0; 2048]).await;
                stream.write_all(answer.as_bytes()).await.unwrap();
            });
            let answer = client().unwrap().get(url).send().await.unwrap().error_for_status();
            reason(&answer.unwrap_err().into())
        };
        assert!(ask("HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\n\r\n").await.starts_with("No release"));
        assert!(ask("HTTP/1.1 403 Forbidden\r\nContent-Length: 0\r\n\r\n").await.contains("too many"));
        let offline = client().unwrap().get("http://127.0.0.1:1").send().await.unwrap_err();
        assert!(reason(&offline.into()).contains("connection"));
    }

    #[test]
    fn rejects_what_we_did_not_sign() {
        assert!(verify(b"anything", "untrusted comment: x\nRUQ=\ntrusted comment: y\nAA==", PUBLIC_KEY).is_err());
    }

    #[test]
    fn swaps_in_one_step_and_leaves_nothing_behind() {
        let dir = std::env::temp_dir().join(format!("canto-update-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let file = dir.join("Canto.AppImage");
        std::fs::write(&file, b"old").unwrap();
        assert!(replace(&file, b"<html>").is_err());
        assert_eq!(std::fs::read(&file).unwrap(), b"old");
        let new = [PROGRAM, b"new"].concat();
        replace(&file, &new).unwrap();
        assert_eq!(std::fs::read(&file).unwrap(), new);
        assert_eq!(std::fs::read_dir(&dir).unwrap().count(), 1);
        std::fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn this_version_has_notes() {
        assert!(!release_notes().is_empty(), "write the changelog for {CURRENT}");
        assert_eq!(notes_for("# C\n## 2.0.0\nnew\n\n## 1.0.0 - x\nold\n", "1.0.0"), "old");
    }
}

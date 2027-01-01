//! What Canto sets up on the desktop around it: start at login, Apple Music links, restarting.

use std::path::{Path, PathBuf};
use std::process::Command;

use anyhow::{Context, Result};

const LINK_SCRIPT: &str = include_str!("../../../packaging/linux/canto-link");
const LINK_ENTRY: &str = include_str!("../../../packaging/linux/canto-link.desktop");
const APP_ENTRY: &str = include_str!("../../../packaging/linux/canto.desktop");
const ICON: &str = include_str!("../../../packaging/linux/canto.svg");

/// The file a user would start: the AppImage itself, not the program unpacked inside it
pub fn program() -> PathBuf {
    std::env::var_os("APPIMAGE")
        .map(PathBuf::from)
        .or_else(|| std::env::current_exe().ok())
        .unwrap_or_else(|| PathBuf::from("canto"))
}

fn config_dir() -> Option<PathBuf> {
    directories::BaseDirs::new().map(|d| d.config_dir().to_path_buf())
}

fn write(path: &Path, text: &str) -> Result<()> {
    let dir = path.parent().context("no parent folder")?;
    std::fs::create_dir_all(dir)?;
    std::fs::write(path, text).with_context(|| format!("writing {}", path.display()))
}

/// Desktop entry for this copy of Canto. The path is quoted, so spaces in it are fine.
fn entry_for(program: &Path) -> String {
    APP_ENTRY.replace("Exec=canto %u", &format!("Exec=\"{}\" %u", program.display()))
}

fn autostart_file() -> Option<PathBuf> {
    config_dir().map(|d| d.join("autostart/canto.desktop"))
}

pub fn autostart() -> bool {
    autostart_file().is_some_and(|f| f.exists())
}

pub fn set_autostart(on: bool) -> Result<()> {
    let file = autostart_file().context("no config folder")?;
    if on {
        write(&file, &entry_for(&program()))
    } else if file.exists() {
        std::fs::remove_file(file).map_err(Into::into)
    } else {
        Ok(())
    }
}

/// A single downloaded file has no menu entry or icon yet; keep them pointing at it, also after it moved
pub fn integrate_appimage() {
    if std::env::var_os("APPIMAGE").is_none() {
        return;
    }
    let Some(data) = directories::BaseDirs::new().map(|d| d.data_dir().to_path_buf()) else { return };
    let (entry, wanted) = (data.join("applications/canto.desktop"), entry_for(&program()));
    if std::fs::read_to_string(&entry).is_ok_and(|now| now == wanted) {
        return;
    }
    let done = write(&entry, &wanted).and_then(|_| write(&data.join("icons/hicolor/scalable/apps/canto.svg"), ICON));
    if let Err(e) = done {
        tracing::warn!("menu entry: {e}");
    }
    let _ = Command::new("update-desktop-database").arg(data.join("applications")).status();
}

fn default_handler() -> String {
    Command::new("xdg-mime")
        .args(["query", "default", "x-scheme-handler/https"])
        .output()
        .map(|o| String::from_utf8_lossy(&o.stdout).trim().to_string())
        .unwrap_or_default()
}

/// None where the desktop has no way to choose who opens links
pub fn open_links() -> Option<bool> {
    let handler = default_handler();
    (!handler.is_empty()).then(|| handler == "canto-link.desktop")
}

/// The helper is a small script, because it runs for every link clicked anywhere on the computer
pub fn set_open_links(on: bool) -> Result<()> {
    let dirs = directories::BaseDirs::new().context("no home folder")?;
    let script = dirs.home_dir().join(".local/bin/canto-link");
    if on {
        write(&script, LINK_SCRIPT)?;
        #[cfg(unix)]
        {
            use std::os::unix::fs::PermissionsExt;
            std::fs::set_permissions(&script, std::fs::Permissions::from_mode(0o755))?;
        }
        let entry = LINK_ENTRY.replace("Exec=canto-link", &format!("Exec=\"{}\"", script.display()));
        write(&dirs.data_dir().join("applications/canto-link.desktop"), &entry)?;
    }
    let status = Command::new(&script).arg(if on { "--install" } else { "--uninstall" }).status()?;
    anyhow::ensure!(status.success(), "canto-link failed");
    Ok(())
}

/// Start again once this process is gone; a second window would only hand over to the first
pub fn start_after_exit() -> Result<()> {
    Command::new("sh")
        .args(["-c", "while kill -0 \"$1\" 2>/dev/null; do sleep 0.1; done; exec \"$2\"", "sh"])
        .arg(std::process::id().to_string())
        .arg(program())
        .spawn()?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn entry_points_at_the_given_file() {
        let entry = entry_for(Path::new("/home/a b/Canto.AppImage"));
        assert!(entry.contains("Exec=\"/home/a b/Canto.AppImage\" %u"), "{entry}");
    }
}

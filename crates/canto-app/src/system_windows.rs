//! system.rs for Windows, with the same names: start at login, restarting, and running a new setup.

use std::path::PathBuf;
use std::process::Command;
use std::sync::atomic::{AtomicBool, Ordering};

use anyhow::{bail, Result};
use winreg::{enums::HKEY_CURRENT_USER, RegKey};

const RUN: &str = r"Software\Microsoft\Windows\CurrentVersion\Run";
/// Also removed by the setup program when Canto is uninstalled
const NAME: &str = "Canto";

static OPEN_AGAIN: AtomicBool = AtomicBool::new(false);

pub fn program() -> PathBuf {
    std::env::current_exe().unwrap_or_else(|_| PathBuf::from("canto.exe"))
}

pub fn autostart() -> bool {
    RegKey::predef(HKEY_CURRENT_USER).open_subkey(RUN).and_then(|k| k.get_value::<String, _>(NAME)).is_ok()
}

pub fn set_autostart(on: bool) -> Result<()> {
    let (key, _) = RegKey::predef(HKEY_CURRENT_USER).create_subkey(RUN)?;
    if on {
        key.set_value(NAME, &format!("\"{}\"", program().display()))?;
    } else if autostart() {
        key.delete_value(NAME)?;
    }
    Ok(())
}

/// The setup program made the menu entry; only what it was downloaded to is left to clean up
pub fn integrate() {
    let _ = std::fs::remove_file(crate::updater::setup_file());
}

/// Windows gives links to programs by scheme, never by site, so Canto cannot offer this here
pub fn open_links() -> Option<bool> {
    None
}

pub fn set_open_links(_on: bool) -> Result<()> {
    bail!("not possible on Windows")
}

pub fn start_after_exit() -> Result<()> {
    OPEN_AGAIN.store(true, Ordering::Relaxed);
    Ok(())
}

/// Files in use cannot be replaced here, so a new version is put in place once the interface is gone:
/// after "Restart", and also when Canto is simply quit.
pub fn after_exit() {
    let again = OPEN_AGAIN.load(Ordering::Relaxed);
    let started = if crate::updater::setup_ready() {
        Command::new(crate::updater::setup_file())
            .args(["/VERYSILENT", "/SUPPRESSMSGBOXES", "/NORESTART"])
            .arg(format!("/OPEN={}", again as u8))
            .spawn()
    } else if again {
        Command::new(program()).spawn()
    } else {
        return;
    };
    if let Err(e) = started {
        tracing::warn!("starting again: {e}");
    }
}

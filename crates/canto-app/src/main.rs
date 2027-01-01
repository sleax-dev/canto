#![cfg_attr(windows, windows_subsystem = "windows")]

pub mod canto_bridge;
pub mod discord_rpc;
pub mod media_keys;
#[cfg(all(target_os = "linux", target_env = "gnu"))]
pub mod memory;
#[cfg_attr(windows, path = "system_windows.rs")]
pub mod system;
pub mod updater;

use cxx_qt::casting::Upcast;
use cxx_qt_lib::{QQmlApplicationEngine, QQmlEngine, QUrl};
use std::pin::Pin;

extern "C" {
    fn canto_pre_init();
    fn canto_create_application();
    fn canto_exec() -> i32;
    fn canto_post_app_init();
    fn canto_set_language(choice: *const std::ffi::c_char) -> bool;
    fn canto_finish_self_test();
}

/// Interface and Apple's answers in the chosen language ("system", "en", "tr")
pub fn apply_language(choice: &str) {
    let choice = std::ffi::CString::new(choice).unwrap_or_default();
    // SAFETY: a valid C string, called on the interface thread while the application exists
    let turkish = unsafe { canto_set_language(choice.as_ptr()) };
    canto_apple::set_turkish(turkish);
}

/// `--self-test`: does this package start on this system? Uses an empty library of its own.
fn prepare_self_test() -> bool {
    if !std::env::args().any(|a| a == "--self-test") {
        return false;
    }
    let dir = std::env::temp_dir().join(format!("canto-self-test-{}", std::process::id()));
    for name in ["XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"] {
        std::env::set_var(name, dir.join(name));
    }
    std::env::set_var("CANTO_HOME", dir.join("home"));
    std::env::remove_var("APPIMAGE"); // leaves the menu of the system alone
    true
}

fn main() {
    if std::env::args().any(|a| a == "--version") {
        println!("canto {}", updater::CURRENT);
        return;
    }
    #[cfg(all(target_os = "linux", target_env = "gnu"))]
    memory::keep_small();
    let self_test = prepare_self_test();
    tracing_subscriber::fmt()
        .with_env_filter(
            tracing_subscriber::EnvFilter::try_from_default_env()
                .unwrap_or_else(|_| tracing_subscriber::EnvFilter::new("canto=info")),
        )
        .init();

    // SAFETY: called once and in this order, before anything else of Qt is used
    unsafe {
        canto_pre_init();
        canto_create_application();
        canto_post_app_init();
    }

    system::integrate();
    // Before anything is drawn, so the first frame is in the right language
    let settings = canto_core::LibraryDb::open_default().map(|db| db.load_settings()).unwrap_or_default();
    apply_language(&settings.language);

    let mut engine = QQmlApplicationEngine::new();
    if let Some(engine) = engine.as_mut() {
        engine.load(&QUrl::from("qrc:/qt/qml/com/sleax/canto/qml/Main.qml"));
    }

    if let Some(engine) = engine.as_mut() {
        let engine: Pin<&mut QQmlEngine> = engine.upcast_pin();
        engine
            .on_quit(|_| {
                tracing::info!("Canto exiting cleanly");
            })
            .release();
    }

    if self_test {
        // SAFETY: the application exists and its interface has been loaded
        unsafe { canto_finish_self_test() };
    }
    // SAFETY: the application exists
    let code = unsafe { canto_exec() };
    #[cfg(windows)]
    system::after_exit();
    std::process::exit(code);
}

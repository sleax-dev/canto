use std::path::{Path, PathBuf};
use std::process::Command;

use cxx_qt_build::{CxxQtBuilder, QmlFile, QmlModule};

/// Qt's build tools live in different places on every system
fn qt_tool(name: &str) -> PathBuf {
    let exe = if cfg!(windows) { format!("{name}.exe") } else { name.to_string() };
    let qt = std::env::var_os("Qt6_DIR").map(|d| PathBuf::from(d).join("bin"));
    let fixed = ["/usr/lib/qt6/bin", "/usr/lib64/qt6/bin", "/usr/libexec/qt6"].map(PathBuf::from);
    let path = std::env::var_os("PATH").unwrap_or_default();
    qt.into_iter()
        .chain(fixed)
        .chain(std::env::split_paths(&path))
        .map(|dir| dir.join(&exe))
        .find(|p| p.exists())
        .unwrap_or_else(|| panic!("{name} not found: install Qt 6 shadertools and linguist"))
}

fn run(tool: &str, args: &[&std::ffi::OsStr]) {
    let status = Command::new(qt_tool(tool)).args(args).status().unwrap_or_else(|e| panic!("{tool}: {e}"));
    assert!(status.success(), "{tool} failed");
}

/// As old as what it was made from. Otherwise Cargo sees a file that is newer than the last build and makes
/// everything again, every time.
fn date_like(made: &Path, source: &Path) {
    let date = std::fs::metadata(source).and_then(|m| m.modified()).expect("date of a source file");
    std::fs::File::options().write(true).open(made).and_then(|f| f.set_modified(date)).expect("date of a made file");
}

fn compile_translations() {
    let dir = PathBuf::from(std::env::var("CARGO_MANIFEST_DIR").unwrap());
    std::fs::create_dir_all(dir.join("qml/i18n")).expect("create qml/i18n");
    for language in ["en", "tr"] {
        let source = dir.join(format!("../../i18n/canto_{language}.ts"));
        let out = dir.join(format!("qml/i18n/canto_{language}.qm"));
        println!("cargo:rerun-if-changed={}", source.display());
        run("lrelease", &["-silent".as_ref(), source.as_os_str(), "-qm".as_ref(), out.as_os_str()]);
        date_like(&out, &source);
    }
}

fn compile_shaders() {
    let manifest_dir = PathBuf::from(std::env::var("CARGO_MANIFEST_DIR").unwrap());
    let shader_src_dir = manifest_dir.join("../../shaders");
    let shader_out_dir = manifest_dir.join("qml/shaders");
    std::fs::create_dir_all(&shader_out_dir).expect("create qml/shaders dir");

    for name in ["ambient_mesh.frag", "soft_shadow.frag", "rounded_image.frag", "word_fill.frag", "melt.frag"] {
        let src = shader_src_dir.join(name);
        let dst = shader_out_dir.join(format!("{name}.qsb"));
        println!("cargo:rerun-if-changed={}", src.display());

        // The versions of Qt's own vertex shader. From 330 on inputs carry a place, which Mesa (AMD, Intel)
        // refuses to link with a vertex shader that gives none; NVIDIA does not mind
        let args = ["--glsl", "100 es,120,150", "--hlsl", "50", "-o"].map(std::ffi::OsStr::new);
        run("qsb", &[&args[..], &[dst.as_os_str(), src.as_os_str()]].concat());
        date_like(&dst, &src);
    }
}

/// WebView2 from Microsoft's package, which WEBVIEW2_SDK points to, and what Explorer shows about the program
#[cfg(windows)]
fn windows_parts(builder: CxxQtBuilder) -> CxxQtBuilder {
    println!("cargo:rerun-if-env-changed=WEBVIEW2_SDK");
    println!("cargo:rerun-if-changed=../../packaging/windows/canto.ico");
    let sdk =
        std::env::var_os("WEBVIEW2_SDK").expect("WEBVIEW2_SDK: the unpacked NuGet package Microsoft.Web.WebView2");
    let native = PathBuf::from(sdk).join("build/native");
    println!("cargo:rustc-link-search=native={}", native.join("x64").display());
    println!("cargo:rustc-link-lib=static=WebView2LoaderStatic");
    for lib in ["advapi32", "dwmapi", "gdi32", "ole32", "shell32", "shlwapi", "user32", "version"] {
        println!("cargo:rustc-link-lib={lib}");
    }
    winresource::WindowsResource::new()
        // Qt looks for the icon of windows under this name
        .set_icon_with_id("../../packaging/windows/canto.ico", "IDI_ICON1")
        .set("ProductName", "Canto")
        .set("FileDescription", "Canto")
        .set("CompanyName", "Sleax")
        .set("LegalCopyright", "MIT License")
        .compile()
        .expect("resources of canto.exe");
    let builder = builder.cpp_files(["cpp/canto_windows.cpp", "cpp/web_page_windows.cpp", "cpp/web_page_windows.h"]);
    // SAFETY: only adds an include path
    unsafe {
        builder.cc_builder(|cc| {
            cc.include(native.join("include"));
        })
    }
}

fn main() {
    compile_shaders();
    compile_translations();

    println!("cargo:rerun-if-changed=cpp");
    println!("cargo:rerun-if-changed=qml/resources.qrc");

    // On Windows the page is written in C++ around WebView2 and has no file here
    let web_page = (!cfg!(windows)).then_some("qml/WebPage.qml");

    // KDE compositor blur (optional): without it the window simply stays opaque
    let kwin_blur = Path::new("/usr/include/KF6/KWindowSystem/KWindowEffects").exists();

    let builder = CxxQtBuilder::new_qml_module(
        QmlModule::new("com.sleax.canto")
            .qml_file(QmlFile::from("qml/Theme.qml").singleton(true))
            .qml_file(QmlFile::from("qml/Nav.qml").singleton(true))
            .qml_file(QmlFile::from("qml/Messages.qml").singleton(true))
            .qml_files([
                "qml/Main.qml",
                "qml/AlbumCard.qml",
                "qml/ArtistCard.qml",
                "qml/LinkText.qml",
                "qml/Avatar.qml",
                "qml/Tray.qml",
                "qml/Toggle.qml",
                "qml/Segments.qml",
                "qml/SongPanel.qml",
                "qml/Picker.qml",
                "qml/FilterField.qml",
                "qml/SongArea.qml",
                "qml/DropSpot.qml",
                "qml/Vinyl.qml",
                "qml/VolumeControl.qml",
                "qml/CoverViewer.qml",
                "qml/ReplayView.qml",
                "qml/DragSort.qml",
                "qml/DragHandle.qml",
                "qml/PlaylistEditor.qml",
                "qml/SeeAllView.qml",
                "qml/SignInWindow.qml",
                "qml/DialogSurface.qml",
                "qml/PagePaper.qml",
                "qml/PageSkeleton.qml",
                "qml/ShelfRow.qml",
                "qml/ShelfSlot.qml",
                "qml/CardButtons.qml",
                "qml/ImportDialog.qml",
                "qml/TrackLine.qml",
                "qml/ArtistDetailView.qml",
                "qml/ArtistsLibraryView.qml",
                "qml/BlurPanel.qml",
                "qml/ContextMenu.qml",
                "qml/DetailView.qml",
                "qml/EditorialView.qml",
                "qml/ExplicitBadge.qml",
                "qml/ExplicitGuide.qml",
                "qml/FullPlayer.qml",
                "qml/GetInfoDialog.qml",
                "qml/HiddenMusicKitPlayer.qml",
                "qml/HomeView.qml",
                "qml/HorizontalShelf.qml",
                "qml/IconButton.qml",
                "qml/LibraryAlbumsView.qml",
                "qml/LibrarySongsView.qml",
                "qml/LyricsView.qml",
                "qml/MiniPlayerWindow.qml",
                "qml/PillButton.qml",
                "qml/PlayingEqBars.qml",
                "qml/PromptDialog.qml",
                "qml/QueueList.qml",
                "qml/RoundedImage.qml",
                "qml/Scrubber.qml",
                "qml/SearchView.qml",
                "qml/SectionTitle.qml",
                "qml/SettingsDialog.qml",
                "qml/SfIcon.qml",
                "qml/SidePanel.qml",
                "qml/Sidebar.qml",
                "qml/SmartPlaylistDialog.qml",
                "qml/SmoothFlickable.qml",
                "qml/SmoothScroll.qml",
                "qml/TopPickCard.qml",
                "qml/TopPlayerBar.qml",
                "qml/TrackTile.qml",
            ])
            .qml_files(web_page),
    )
    // By default the whole crate is watched, and every change in Rust would compile all the C++ again
    .crate_include_root(None)
    .qt_module("Network")
    .qt_module("Quick")
    .qt_module("QuickControls2")
    .qt_module("Widgets")
    .qrc("qml/resources.qrc")
    .cpp_file("cpp/canto_init.cpp")
    .files(["src/canto_bridge.rs"]);
    #[cfg(windows)]
    let builder = windows_parts(builder);
    #[cfg(not(windows))]
    let builder = builder.qt_module("WebEngineQuick");

    // SAFETY: only adds a define
    let builder = unsafe {
        builder.cc_builder(|cc| {
            cc.define("CANTO_VERSION", Some(concat!("\"", env!("CARGO_PKG_VERSION"), "\"")));
        })
    };
    let builder = if kwin_blur {
        println!("cargo:rustc-link-lib=KF6WindowSystem");
        // SAFETY: only adds a define and include paths
        unsafe {
            builder.cc_builder(|cc| {
                cc.define("CANTO_HAVE_KWINDOWEFFECTS", None).include("/usr/include/KF6/KWindowSystem");
            })
        }
    } else {
        builder
    };
    builder.build();
}

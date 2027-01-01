# Architecture

Canto is one process: a Rust core, a Qt Quick interface, and a hidden web view that plays Apple's protected streams.

```
crates/
  canto-core    models, SQLite library, folder scanner, file tags
  canto-audio   local playback: Symphonia decodes, CPAL outputs, biquad equalizer
  canto-apple   Apple Music API, Apple's web pages, lyrics, scrobbling
  canto-app     the application
    src/canto_bridge.rs      the one QObject the interface talks to
    src/canto_bridge/        its parts: playback, library, pages, account, settings, events
    src/updater.rs           finds and installs signed releases
    src/system.rs            autostart, link handling, menu entry
    src/system_windows.rs    the same for Windows
    cpp/canto_init.cpp       what has to happen before or outside QML
    cpp/canto_windows.cpp    window frame and media window on Windows
    cpp/web_page_windows.cpp WebPage around WebView2
    qml/                     the interface
i18n/           translations
shaders/        lyrics background, soft shadows, rounded artwork, word fill, melting cover
packaging/      desktop files, PKGBUILD, the AppImage recipe, the setup program for Windows
```

## Threads

- **Interface thread.** QML and `CantoBackend`. It never waits for the network or a disk scan.
- **Tokio runtime.** Every request. Results are sent as `BgEvent` over a channel.
- **Audio thread.** Decodes local files and fills a ring buffer that the audio callback empties.

`poll_tick` runs every 100 ms on the interface thread, takes the finished `BgEvent`s and updates the Qt properties. State crosses into QML as JSON strings; a property whose text did not change does not wake the interface.

## Playing

| Source | Path |
|---|---|
| Local file | Symphonia → equalizer → CPAL |
| Apple, signed in | hidden `WebPage` with MusicKit JS and Widevine (`HiddenMusicKitPlayer.qml`) |
| Apple, signed out | the 30 second preview, through the local path |

The backend sends orders as JSON (`appleCommandJson`), the web view reports its state back.

- **Starting fast.** Canto hands MusicKit the facts of a song, so it does not ask the catalog first. The song that follows (`appleNextJson`) is put into MusicKit's own queue, which prepares it and joins it without a gap; the web view then reports `advanced` and the backend follows. Resting the pointer on a song prepares that one too, and the song from the last time is ready before Play is pressed.
- **One order at a time.** Orders that overlap confuse MusicKit, so they wait in turn and overtaken ones are dropped.
- **Shown is heard.** `isPlaying` is what the user asked for, `audible` is true only while sound really comes out. The lyrics follow `audible`. MusicKit reports whole seconds, so they read the clock of the media element, less the place where the song begins in the running stream.
- **Passkeys.** Apple's sign-in page asks for them first and waits. The web engine never answers, so `SignInWindow.qml` removes the interface and Apple asks for the password.

## Pages open at once

Albums, playlists, artists and Apple's own pages are kept in the `pages` table. Opening one shows the stored version immediately and replaces it when the fresh one arrives. Resting the pointer on a card fetches its page ahead of the click.

## Windows

Everything that is drawn is the same code. Four things differ:

- **The web engine.** Qt's ready-made WebEngine for Windows has no AAC and cannot play Apple's stream. `WebPage` is therefore written around WebView2 there and offers exactly what `qml/WebPage.qml` offers. `loadHtml` answers the request for the base address itself, so the page has the real origin. A page that is never seen hangs below `HWND_MESSAGE`; the sign-in page is a child window, cut round at the bottom.
- **The frame.** The window has no frame of its own. `WindowFrame` still marks it as resizable, so snapping and the task bar work, and limits "maximized" to the free part of the screen.
- **Files in use** cannot be replaced. An update is downloaded and verified while Canto runs; the setup program starts after the interface is gone, silently.
- **Paths.** `canto_core::file_url` and `file_path` are the only places that know how a path becomes an address.

`packaging/windows/try.ps1` installs, starts, maximizes, updates and removes Canto on a real Windows for every release and keeps pictures of each step. `CANTO_HOME` gives it a library of its own.

## Library sync

Apple is the source of truth. Songs or stars that Apple had at the last sync and no longer has are removed here; what was only ever on this computer stays. Changes made in Canto are written to Apple and undone here if Apple refuses. `LibraryDb::sync_apple_library` holds the rules and their test.

## Updates

`updater.rs` asks GitHub for the latest release. The AppImage downloads the new file, verifies its minisign signature against `packaging/canto.pub`, and swaps itself in one rename. An installed Canto on Windows does the same with the setup program and runs it on exit. Other installations only learn that there is a new version.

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
    cpp/canto_init.cpp       what has to happen before or outside QML
    qml/                     the interface
i18n/           translations
shaders/        lyrics background, soft shadows, rounded artwork, word fill
packaging/      desktop files, PKGBUILD, the AppImage recipe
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
| Apple, signed in | hidden `WebEngineView` with MusicKit JS and Widevine (`HiddenMusicKitPlayer.qml`) |
| Apple, signed out | the 30 second preview, through the local path |

The backend sends commands as JSON (`appleCommandJson`), the web view reports its state back. MusicKit reports whole seconds, so the lyrics read the media element's own clock.

## Pages open at once

Albums, playlists, artists and Apple's own pages are kept in the `pages` table. Opening one shows the stored version immediately and replaces it when the fresh one arrives. Resting the pointer on a card fetches its page ahead of the click.

## Library sync

Apple is the source of truth. Songs or stars that Apple had at the last sync and no longer has are removed here; what was only ever on this computer stays. Changes made in Canto are written to Apple and undone here if Apple refuses. `LibraryDb::sync_apple_library` holds the rules and their test.

## Updates

`updater.rs` asks GitHub for the latest release. The AppImage downloads the new file, verifies its minisign signature against `packaging/canto.pub`, and swaps itself in one rename. Other installations only learn that there is a new version.

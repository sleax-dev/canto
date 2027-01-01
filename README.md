<div align="center">

<img src="packaging/linux/canto.svg" width="96" alt="">

# Canto

**A fast, native home for Apple Music and your own files on Linux.**

[![CI](https://github.com/sleax-dev/canto/actions/workflows/ci.yml/badge.svg)](https://github.com/sleax-dev/canto/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/sleax-dev/canto?label=release&color=0A84FF)](https://github.com/sleax-dev/canto/releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-lightgrey)](LICENSE)

[Install](#install) · [Features](#features) · [FAQ](#faq) · [Build](#build-from-source) · [Contribute](CONTRIBUTING.md)

<img src="assets/screenshots/home.png" width="100%" alt="The Home page of Canto with album artwork and the sidebar">

</div>

There is no Apple Music app for Linux. Canto gives subscribers a real desktop player instead of a browser tab: written in Rust and Qt Quick, quick to start, quiet in the background, and at home next to your other apps. It plays your local music just as well.

> [!NOTE]
> Canto is in beta and is an independent project. It is not affiliated with, endorsed by or sponsored by Apple Inc. You need your own Apple Music subscription to play full songs.

## Install

**Any distribution (x86_64)**

```bash
curl -fsSL https://raw.githubusercontent.com/sleax-dev/canto/main/install.sh | sh
```

The script downloads the newest AppImage to `~/.local/bin`, checks its signature when `minisign` is installed and its checksum otherwise, and adds Canto to your menu. No root, nothing else is touched. You can also download `Canto-x86_64.AppImage` from the [releases page](https://github.com/sleax-dev/canto/releases/latest), make it executable and start it.

**Arch Linux**

```bash
git clone https://github.com/sleax-dev/canto && cd canto/packaging/linux && makepkg -si
```

**Full songs need Widevine.** Apple protects its streams with it. Canto does not include Widevine; it uses the copy that comes with an installed browser: Google Chrome, Brave, Edge, or Firefox once it has played a protected video. Without it you hear previews, and Canto tells you so.

The AppImage updates itself. Turn that off, or check by hand, in **Settings > About**.

## Features

<table>
<tr>
<td width="50%"><img src="assets/screenshots/lyrics.png" alt="Full player with lyrics"></td>
<td width="50%"><img src="assets/screenshots/album.png" alt="Album page in the colors of its cover"></td>
</tr>
<tr>
<td><b>Lyrics that sing along.</b> Word by word, with duets and backing vocals. Click a line to jump there.</td>
<td><b>Pages in the color of the music.</b> Albums, playlists and artists color the whole window.</td>
</tr>
<tr>
<td><img src="assets/screenshots/artist.png" alt="Artist page"></td>
<td><img src="assets/screenshots/settings.png" alt="Settings window"></td>
</tr>
<tr>
<td><b>All of the catalog.</b> Home, New, Radio, search, artists and the rows below them.</td>
<td><b>Yours to set.</b> Dark, light or like your system. English and Turkish.</td>
</tr>
</table>

- **Your library, in sync.** Songs, playlists and favorites come from your account, and what you change in Canto is saved there: names, order, folders, songs you add or delete.
- **Local music.** FLAC, ALAC, WAV, AIFF, MP3, AAC, Ogg and Opus, with tag editing. Drop files on the window to keep them in your offline folder.
- **A player worth looking at.** Full screen with the cover, a cover that melts into the window, or a turning record, beside synced lyrics.
- **Your listening.** Minutes, songs, artists and albums by month and year, counted on your computer only.
- **Your way.** 10 band equalizer, sleep timer, smooth transitions, your own shortcuts and highlight color, the player at the top or the bottom.
- **Keeps playing.** Close the window and the music goes on from the system tray. Canto remembers the song, the second and the queue.
- **Part of your desktop.** Media keys and MPRIS, window blur on KDE Plasma, start at login, mini player.
- **Connected.** Discord status with “Listen Along”, ListenBrainz and Last.fm.
- **Links.** `music.apple.com` links can open in Canto, all others stay in your browser.
- **Moving in.** Bring your music from Spotify or YouTube through Apple's own transfer page.

<details>
<summary><b>Keyboard shortcuts</b></summary>

| Keys | Action |
|---|---|
| `Space` | Play or pause |
| `Ctrl` `←` / `→` | Previous or next song |
| `Alt` `←` / `→` | Back or forward, also the side buttons of the mouse |
| `Ctrl` `F` | Search |
| `Ctrl` `L` / `Ctrl` `U` | Lyrics / Up Next |
| `Ctrl` `Shift` `F` | Full player |
| `Ctrl` `I` | Song info |
| `Ctrl` `,` | Settings |
| `Esc` | Close or go back |

</details>

## Privacy

- You sign in on Apple's own page. Canto never sees your password, only the token Apple issues for your library.
- The token, your settings, your listening history and the library are stored on your computer, in `~/.local/share/canto`.
- Canto talks to Apple, and to LRCLIB when Apple has no lyrics. GitHub is asked for updates once a day. Discord, ListenBrainz and Last.fm only when you use them.
- No telemetry, no analytics, no account with us.

## FAQ

<details>
<summary><b>Does Canto download songs or remove their protection?</b></summary>

No. Full songs are streamed through Apple's own web player library, MusicKit JS, with Widevine intact, and only for accounts with an active subscription. Canto cannot save, record or convert them.
</details>

<details>
<summary><b>I only hear 30 seconds.</b></summary>

Either Widevine is missing (see [Install](#install)), you are not signed in, or the song is explicit and explicit music is turned off in your Apple Account. Canto shows which one it is.
</details>

<details>
<summary><b>Is the sound lossless?</b></summary>

Local files are played as they are. Apple's web player streams 256 kbps AAC, so that is what every player built on it gets, Canto included.
</details>

<details>
<summary><b>Windows or macOS?</b></summary>

Linux only for now. Apple offers its own apps for both.
</details>

## Build from source

You need Rust (stable), a C++ compiler, and Qt 6.8 or newer with WebEngine, Shader Tools and Linguist.

```bash
# Arch
sudo pacman -S --needed rust gcc qt6-declarative qt6-webengine qt6-shadertools qt6-tools qt6-svg kwindowsystem alsa-lib

cargo run --release
```

How the parts fit together is described in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md), how things should look and move in [docs/DESIGN.md](docs/DESIGN.md).

## Thanks

[Qt](https://www.qt.io), [cxx-qt](https://github.com/KDAB/cxx-qt), [Symphonia](https://github.com/pdeljanov/Symphonia), [LRCLIB](https://lrclib.net), [Inter](https://rsms.me/inter/) and [Anylinux AppImages](https://github.com/pkgforge-dev/Anylinux-AppImages).

## License

[MIT](LICENSE), made by [sleax](https://sleax.dev). Inter is under the [SIL Open Font License](assets/fonts/OFL.txt).

<sub>Apple, Apple Music and MusicKit are trademarks of Apple Inc. Spotify, YouTube and Discord are trademarks of their owners. Artwork in the screenshots belongs to its owners and is shown to illustrate the app.</sub>

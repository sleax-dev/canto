<div align="center">

<img src="packaging/linux/canto.svg" width="96" alt="">

# Canto

**Apple Music, at home on your desktop. For Linux and Windows.**

A real player instead of a browser tab: your library, lyrics that sing along and gapless songs,<br>next to your own files. Written in Rust and Qt Quick.

[![CI](https://github.com/sleax-dev/canto/actions/workflows/ci.yml/badge.svg)](https://github.com/sleax-dev/canto/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/sleax-dev/canto?label=release&color=0A84FF)](https://github.com/sleax-dev/canto/releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-lightgrey)](LICENSE)

[Install](#install) · [Tour](#tour) · [Features](#features) · [FAQ](#faq) · [Build](#build-from-source) · [Contribute](CONTRIBUTING.md)

<img src="assets/screenshots/home.webp" width="100%" alt="Home: what you played last, picks for you, and the floating player">

</div>

> [!NOTE]
> Canto is in beta and is an independent project. It is not affiliated with, endorsed by or sponsored by Apple Inc. You need your own Apple Music subscription to play full songs. Without one you can look around, hear previews and play your own music.

## Install

**Windows 10 and 11 (64-bit)**

Download `Canto-Setup-x86_64.exe` from the [latest release](https://github.com/sleax-dev/canto/releases/latest) and open it. It installs for your user only and asks for no administrator. Windows may warn about a program it does not know yet: choose **More info > Run anyway**.

**Linux, any distribution (x86_64)**

```bash
curl -fsSL https://raw.githubusercontent.com/sleax-dev/canto/main/install.sh | sh
```

The script downloads the newest AppImage to `~/.local/bin`, checks its signature when `minisign` is installed and its checksum otherwise, and adds Canto to your menu. No root, nothing else is touched. You can also download `Canto-x86_64.AppImage` from the [releases page](https://github.com/sleax-dev/canto/releases/latest), make it executable and start it.

**Arch Linux**

```bash
git clone https://github.com/sleax-dev/canto && cd canto/packaging/linux && makepkg -si
```

**Full songs need Widevine.** Apple protects its streams with it. On Windows it is there already, in Microsoft's WebView2. On Linux, Canto does not include Widevine; it uses the copy that comes with an installed browser: Google Chrome, Brave, Edge, or Firefox once it has played a protected video. Without it you hear previews, and Canto tells you so.

The AppImage and the Windows version update themselves. Turn that off, or check by hand, in **Settings > About**.

## Tour

<table>
<tr>
<td width="50%"><img src="assets/screenshots/player.webp" alt="Full player: a cover that melts into the window, with lyrics"></td>
<td width="50%"><img src="assets/screenshots/record.webp" alt="Full player: the cover as the label of a turning record"></td>
</tr>
<tr>
<td><b>Lyrics that sing along.</b> Word by word, with duets and backing vocals. Click a line to jump there.</td>
<td><b>Three looks.</b> The cover, a cover that melts into the window, or a turning record.</td>
</tr>
<tr>
<td><img src="assets/screenshots/playlist.webp" alt="A playlist in the colors of its cover"></td>
<td><img src="assets/screenshots/artist.webp" alt="Artist page with the newest release beside the top songs"></td>
</tr>
<tr>
<td><b>Pages in the color of the music.</b> Albums, playlists and artists color the whole window.</td>
<td><b>Artists in full.</b> The newest release, top songs, every album, and a radio made from them.</td>
</tr>
<tr>
<td><img src="assets/screenshots/wall.webp" alt="Albums as a wall of covers, sorted by color"></td>
<td><img src="assets/screenshots/summary.webp" alt="Listening summary of a year"></td>
</tr>
<tr>
<td><b>A wall of covers.</b> Your albums edge to edge, in any size, even sorted by color.</td>
<td><b>Your year in music.</b> Minutes, songs, artists and albums, counted on your computer only.</td>
</tr>
<tr>
<td><img src="assets/screenshots/search.webp" alt="Search with mixed top results"></td>
<td><img src="assets/screenshots/settings.webp" alt="Settings in the light theme"></td>
</tr>
<tr>
<td><b>Search that gets it.</b> The best matches first, then songs, artists, albums and playlists.</td>
<td><b>Yours to set.</b> Dark or light, any highlight color, player at the top or the bottom.</td>
</tr>
</table>

## Features

**Playing**

- Songs start fast, and the next one joins without a gap
- Up Next in parts: added by you, the album or list, Autoplay. Drag to reorder, see when it ends
- 10 band equalizer for everything, smooth transitions, sleep timer
- Start a radio from any song or artist
- Closes to the system tray and keeps playing; remembers the song, the second and the queue

**Your library**

- Songs, playlists and favorites stay in sync with your account, in both directions
- Edit playlists: names, order, songs, folders. Drag a song onto a list to add it
- Search and sort inside every list
- Credits of each song: who sang, wrote and produced it
- Bring your music from Spotify or YouTube through Apple's own transfer page

**Your own files**

- FLAC, ALAC, WAV, AIFF, MP3, AAC, Ogg and Opus, with tag editing
- Drop files on the window to keep them in an offline folder. No account needed

**Your desktop**

- Media keys, the media controls of your system, mini player, start at login, window blur on KDE Plasma
- Discord status with “Listen Along”, ListenBrainz and Last.fm
- `music.apple.com` links can open in Canto, all others stay in your browser (Linux)
- English and Turkish, following your system
- Your own keyboard shortcuts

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
- The token, your settings, your listening history and the library are stored on your computer: in `~/.local/share/canto` on Linux, in `%APPDATA%\sleax\canto` and `%LOCALAPPDATA%\Sleax\Canto` on Windows.
- Canto talks to Apple, and to LRCLIB when Apple has no lyrics. GitHub is asked for updates once a day. Discord, ListenBrainz and Last.fm only when you use them.
- No telemetry, no analytics, no account with us.

## FAQ

<details>
<summary><b>Does Canto download songs or remove their protection?</b></summary>

No. Full songs are streamed through Apple's own web player library, MusicKit JS, with Widevine intact, and only for accounts with an active subscription. Canto cannot save, record or convert them.
</details>

<details>
<summary><b>I only hear a short preview.</b></summary>

Either Widevine is missing (see [Install](#install)), you are not signed in, or the song is explicit and explicit music is turned off in your Apple Account. Canto shows which one it is.
</details>

<details>
<summary><b>Is the sound lossless?</b></summary>

Local files are played as they are. Apple's web player streams 256 kbps AAC, so that is what every player built on it gets, Canto included.
</details>

<details>
<summary><b>What about macOS?</b></summary>

Not for now. Apple's own app is at home there.
</details>

<details>
<summary><b>Can I use it on two devices at once?</b></summary>

That depends on your plan. With an individual subscription Apple plays on one device at a time and pauses the other.
</details>

<details>
<summary><b>How do I remove it?</b></summary>

On Windows, like every other program, in **Settings > Apps**; it asks whether your library should go too. On Linux `sh install.sh --uninstall` removes the program. Your library and settings stay in `~/.local/share/canto` until you delete that folder.
</details>

## Build from source

You need Rust (stable), a C++ compiler, and Qt 6.8 or newer with WebEngine, Shader Tools and Linguist.

```bash
# Arch
sudo pacman -S --needed rust gcc qt6-declarative qt6-webengine qt6-shadertools qt6-tools qt6-svg kwindowsystem alsa-lib

cargo run --release
```

On Windows you need the MSVC build tools and Qt without WebEngine, plus the unpacked NuGet package `Microsoft.Web.WebView2` with `WEBVIEW2_SDK` pointing to it. `packaging/windows/package.ps1` makes the setup program.

How the parts fit together is described in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md), how things should look and move in [docs/DESIGN.md](docs/DESIGN.md).

## Thanks

[Qt](https://www.qt.io), [cxx-qt](https://github.com/KDAB/cxx-qt), [Symphonia](https://github.com/pdeljanov/Symphonia), [LRCLIB](https://lrclib.net), [Inter](https://rsms.me/inter/) and [Anylinux AppImages](https://github.com/pkgforge-dev/Anylinux-AppImages).

## License

[MIT](LICENSE), made by [sleax](https://sleax.dev). Inter is under the [SIL Open Font License](assets/fonts/OFL.txt).

<sub>Apple, Apple Music and MusicKit are trademarks of Apple Inc. Spotify, YouTube and Discord are trademarks of their owners. Artwork in the screenshots belongs to its owners and is shown to illustrate the app.</sub>

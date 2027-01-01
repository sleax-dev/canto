#!/bin/sh
# Installs or updates Canto for the current user.
#   sh install.sh              newest release
#   sh install.sh --uninstall  removes the program; your library and settings stay
set -eu

repo=https://github.com/sleax-dev/canto
key=RWQdJuvG74NQOjgFh2tn7Xxs/GhVMA0NyxariQ2Aa5Ojhc5BCjLN7KLE
name=Canto-x86_64.AppImage
bin="$HOME/.local/bin"
data="${XDG_DATA_HOME:-$HOME/.local/share}"

say() { printf '%s\n' "$*"; }
fail() { say "Canto: $*" >&2; exit 1; }

if [ "${1:-}" = --uninstall ]; then
    if [ -x "$bin/canto-link" ]; then "$bin/canto-link" --uninstall 2>/dev/null || true; fi
    rm -f "$bin/canto" "$bin/canto-link" "$data/applications/canto.desktop" "$data/applications/canto-link.desktop" \
        "$data/icons/hicolor/scalable/apps/canto.svg" "${XDG_CONFIG_HOME:-$HOME/.config}/autostart/canto.desktop"
    say "Canto is removed. Your library is still in $data/canto"
    exit
fi

[ "$(uname -s)" = Linux ] || fail "only Linux is supported"
[ "$(uname -m)" = x86_64 ] || fail "only x86_64 is supported"
command -v curl >/dev/null || fail "curl is needed"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
from="$repo/releases/latest/download"

say "Downloading Canto…"
curl -fL --progress-bar -o "$tmp/$name" "$from/$name" || fail "the download failed"
curl -fsSL -o "$tmp/$name.minisig" "$from/$name.minisig" || fail "the signature is missing"
curl -fsSL -o "$tmp/SHA256SUMS" "$from/SHA256SUMS" || fail "the checksums are missing"

if command -v minisign >/dev/null; then
    minisign -Vqm "$tmp/$name" -P "$key" || fail "the signature does not match, nothing was installed"
else
    (cd "$tmp" && sha256sum -c --quiet --ignore-missing SHA256SUMS) || fail "the checksum does not match, nothing was installed"
fi

mkdir -p "$bin" "$data/applications" "$data/icons/hicolor/scalable/apps"
chmod +x "$tmp/$name"
mv "$tmp/$name" "$bin/canto"
curl -fsSL -o "$data/icons/hicolor/scalable/apps/canto.svg" "$from/canto.svg" || true
cat > "$data/applications/canto.desktop" <<EOF
[Desktop Entry]
Name=Canto
GenericName=Music Player
Comment=Apple Music and your own files
Exec="$bin/canto" %u
Icon=canto
Terminal=false
Type=Application
Categories=AudioVideo;Audio;Music;Player;
StartupWMClass=canto
MimeType=x-scheme-handler/music;x-scheme-handler/musics;x-scheme-handler/itmss;
EOF
command -v update-desktop-database >/dev/null && update-desktop-database "$data/applications" 2>/dev/null || true

say "Done. Start Canto from your menu, or run: $bin/canto"

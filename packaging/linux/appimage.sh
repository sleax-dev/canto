#!/bin/sh
# Builds dist/Canto-x86_64.AppImage, which carries its own libraries and runs on any distribution.
# Run it on Arch Linux with Canto installed to /usr (see PKGBUILD). Used by the release workflow.
set -eu

# A fixed revision of the packaging script, so a release cannot change by surprise
revision=74a3dd7e5d8c4b82ba32eb56de40e90ab257dca5
checksum=5a9b3d337f16a6c3b5d2d4cdb31f1c4540ffb077c2f865f46a9b47e490c2eb04

mkdir -p dist build-appimage
cd build-appimage
curl -fsSL -o quick-sharun "https://raw.githubusercontent.com/pkgforge-dev/Anylinux-AppImages/$revision/useful-tools/quick-sharun.sh"
echo "$checksum  quick-sharun" | sha256sum -c -

export DESKTOP=/usr/share/applications/canto.desktop
export ICON=/usr/share/icons/hicolor/scalable/apps/canto.svg
export OUTPATH="$PWD/../dist" OUTNAME=Canto-x86_64.AppImage
# The graphics driver has to match the kernel and the card, so the one of the host is used
export USE_HOST_DRIVERS=1 DEPLOY_VULKAN=0
export DEPLOY_QT=1 DEPLOY_QML=1 DEPLOY_QT_WEB_ENGINE=1 DEPLOY_PIPEWIRE=1
# Other toolkits that only happen to be installed on the build machine
export DEPLOY_GTK=0 DEPLOY_GLYCIN=0 DEPLOY_GSTREAMER=0
# Starts Canto once to see which libraries it loads while running
export STRACE_FLAGS=--self-test STRACE_TIME=8

sh ./quick-sharun /usr/bin/canto
sh ./quick-sharun --make-appimage

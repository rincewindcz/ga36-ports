#!/usr/bin/env bash
# RVGL (Re-Volt) for goodluckOS: the prebuilt armhf binary with its bundled
# libraries, the common RVGL assets in the root folder, the Debian audio
# libraries RVGL loads at run time, and settings for GLES 2 on the Mali-400.
# libga36opaque.so, preloaded by run.sh, makes the frame opaque before each
# swap. The game data is the player's: packs/default.txt loads
# packs/game_files and packs/soundtrack before the root folder, like the RVGL
# launcher.
#
# Usage: build.sh
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../../lib/cross.sh"

LINUX_URL=https://distribute.re-volt.io/packs/rvgl_linux.zip
LINUX_SHA256=ef3a23d5c85bcd7dd99ddbe017621d2e5ecdf1f396a14e2ae1765e7d83facb1c
ASSETS_URL=https://distribute.re-volt.io/packs/rvgl_assets.zip
ASSETS_SHA256=58b7afc35f34c49c2b268f5788265f9698f0028c6643903c22654a10bad97bab
AUDIO_DEBS=(libsndfile1 libvorbisfile3 libvorbis0a libvorbisenc2 libogg0 libopus0 libflac14 libmpg123-0t64
            libmp3lame0)
AUDIO_LIBS=(libsndfile.so.1 libvorbisfile.so.3 libvorbis.so.0 libvorbisenc.so.2 libogg.so.0 libopus.so.0
            libFLAC.so.14 libmpg123.so.0 libmp3lame.so.0)
linux_zip=$DL_DIR/rvgl_linux-23.1030a1.zip
assets_zip=$DL_DIR/rvgl_assets-23.1030a1.zip

cross_sysroot
deb_index
fetch_file "$LINUX_URL" "$LINUX_SHA256" "$linux_zip"
fetch_file "$ASSETS_URL" "$ASSETS_SHA256" "$assets_zip"

stage=$(stage_dir rvgl)
game=$stage/ports/rvgl
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

unzip -q "$linux_zip" -d "$tmp/linux"
cp "$tmp/linux/rvgl.armhf" "$game/"
mkdir -p "$game/lib"
cp -L "$tmp/linux/lib/libarmhf/libopenal.so.1" "$tmp/linux/lib/libarmhf/libenet.so.7" \
    "$tmp/linux/lib/libarmhf/libunistring.so.2" "$game/lib/"
unzip -q "$assets_zip" -d "$game"
$CROSS_CC $CROSS_LDFLAGS -shared -fPIC -O2 -o "$game/lib/libga36opaque.so" "$here/opaque.c" -ldl
llvm-strip "$game/lib/libga36opaque.so"

mkdir -p "$tmp/debs"
for pkg in "${AUDIO_DEBS[@]}"; do
    deb_fetch "$pkg" "$tmp/debs"
    deb_notice "$pkg" "$tmp/debs" "$game/lib/licenses"
done
for lib in "${AUDIO_LIBS[@]}"; do
    cp -L "$tmp/debs/usr/lib/arm-linux-gnueabihf/$lib" "$game/lib/"
done

cp "$here/default.txt" "$game/packs/"
cp -r "$here/defaults" "$game/"
cp "$here/run.sh" "$game/"
cp "$here/rvgl.puppy" "$stage/.local/share/applications/"
cp "$here/icon.png" "$stage/.local/share/icons/rvgl.png"

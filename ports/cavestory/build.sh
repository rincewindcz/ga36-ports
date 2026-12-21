#!/usr/bin/env bash
# Cave Story (freeware 1.0.0.6 with the Aeon Genesis translation, as libretro
# distributes it) on the NXEngine libretro core, for the RetroArch of goodluckOS.
#
# Usage: build.sh
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../../lib/cross.sh"

CORE_REPO=https://github.com/libretro/nxengine-libretro.git
CORE_COMMIT=fd1c0686f8b4c0aea9b5addbc077e3ad7da23bb7
DATA_URL="https://buildbot.libretro.com/assets/cores/Cave%20Story/Cave%20Story%20%28En%29.zip"
DATA_SHA256=b8e1b4ed667a6b075811abc52e468ef3c534e7e24e2ef0bc44d8ff95999c83fd
src=$SRC_DIR/nxengine-libretro
log=$BUILD_DIR/cavestory/build.log
data_zip=$DL_DIR/cavestory-en.zip

cross_sysroot
fetch_commit "$src" "$CORE_REPO" "$CORE_COMMIT"
fetch_file "$DATA_URL" "$DATA_SHA256" "$data_zip"

stage=$(stage_dir cavestory)
game=$stage/ports/cavestory
make -C "$src" -j"$JOBS" platform=unix CC="$CROSS_CC -fuse-ld=lld" CXX="$CROSS_CXX -fuse-ld=lld" \
    > "$log" 2>&1 || { tail -30 "$log" >&2; exit 1; }
llvm-strip -o "$game/nxengine_libretro.so" "$src/nxengine_libretro.so"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
unzip -q "$data_zip" -d "$tmp"
cp -r "$tmp/Cave Story (en)/Doukutsu.exe" "$tmp/Cave Story (en)/data" "$game/"
iconv -f cp1252 -t utf-8 "$tmp/Cave Story (en)/Readme.txt" > "$game/Readme.txt"

cp "$src/nxengine/LICENSE" "$game/LICENSE.txt"
cp "$here/run.sh" "$here/retroarch.cfg" "$game/"
cp "$here/cavestory.puppy" "$stage/.local/share/applications/"
cp "$here/icon.png" "$stage/.local/share/icons/cavestory.png"

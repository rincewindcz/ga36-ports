#!/usr/bin/env bash
# OpenJazz (Jazz Jackrabbit 1) on SDL2. The pad is read as a raw SDL joystick;
# the default buttons are set at compile time in evdev order (B 0, A 1, X 2, Y 3,
# Select 8, Start 9, dpad 13-16). Config and saves go to the working directory
# (PORTABLE). The shareware episode v1.3 ships unaltered in shareware/; a full
# version copied to data/ replaces it (run.sh).
#
# Usage: build.sh
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../../lib/cross.sh"

GAME_REPO=https://github.com/AlisterT/openjazz.git
GAME_COMMIT=a1626f4edd4a7af72c54103021790c56d8ecfced
SHAREWARE_URL=https://www.classicdosgames.com/files/games/epic/1jazz13.zip
SHAREWARE_SHA256=3e04fd2b756bdad2d96d46fddaef5567b18cb7abd9ed238afe357e7d17400e8a
DEFINES=(-DFULLSCREEN_ONLY -DDEFAULT_SCREEN_WIDTH=640 -DDEFAULT_SCREEN_HEIGHT=480
         -DDEFAULT_BUTTON_UP=13 -DDEFAULT_BUTTON_DOWN=14 -DDEFAULT_BUTTON_LEFT=15 -DDEFAULT_BUTTON_RIGHT=16
         -DDEFAULT_BUTTON_JUMP=0 -DDEFAULT_BUTTON_SWIM=0 -DDEFAULT_BUTTON_FIRE=1 -DDEFAULT_BUTTON_CHANGE=3
         -DDEFAULT_BUTTON_ENTER=1 -DDEFAULT_BUTTON_ESCAPE=8 -DDEFAULT_BUTTON_PAUSE=9
         -DDEFAULT_BUTTON_YES=1 -DDEFAULT_BUTTON_NO=0)
src=$SRC_DIR/openjazz
sw_zip=$DL_DIR/openjazz/1jazz13.zip
sw_tmp=$BUILD_DIR/openjazz/shareware
log=$BUILD_DIR/openjazz/build.log

cross_sysroot
fetch_commit "$src" "$GAME_REPO" "$GAME_COMMIT"
apply_patches "$src" "$here"/patches/*.patch
fetch_file "$SHAREWARE_URL" "$SHAREWARE_SHA256" "$sw_zip"
cross_pkgconfig

stage=$(stage_dir openjazz)
game=$stage/ports/openjazz
mkdir -p "$(dirname "$log")"
cross_cmake "$src" "$src/build-goodluck" -DSDL_VERSION=2 -DPORTABLE=ON -DSCALE=ON -DNETWORK=OFF \
    -DCMAKE_CXX_FLAGS="$CROSS_FLAGS ${DEFINES[*]}" > "$log" 2>&1 || { tail -30 "$log" >&2; exit 1; }

# JAZZ1X.EXE is a PKZIP self-extractor: unzip warns about the stub and exits 1
rm -rf "$sw_tmp"
mkdir -p "$sw_tmp" "$game/shareware" "$game/data"
unzip -q -d "$sw_tmp" "$sw_zip" JAZZ1X.EXE
unzip -qq -d "$game/shareware" "$sw_tmp/JAZZ1X.EXE" 2>> "$log" || [[ $? -eq 1 ]]

llvm-strip -o "$game/OpenJazz" "$src/build-goodluck/OpenJazz"
cp "$src/COPYING" "$game/LICENSE.txt"
cp "$src/doc/licenses.txt" "$game/"
cp "$here/data-README.txt" "$game/data/README.txt"
cp "$here/run.sh" "$game/"
cp "$here/openjazz.puppy" "$stage/.local/share/applications/"
cp "$here/icon.png" "$stage/.local/share/icons/openjazz.png"

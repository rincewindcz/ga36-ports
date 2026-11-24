#!/usr/bin/env bash
# Eye of the Beholder on ScummVM. The player puts the game data into ports/eob1/data,
# which is staged empty; run.sh keeps the config and the saves next to it.
#
# Usage: build.sh
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../../lib/cross.sh"
. "$GA36_ROOT/lib/scummvm.sh"

scummvm_build

stage=$(stage_dir eob1)
game=$stage/ports/eob1
mkdir -p "$game/data"
scummvm_stage "$game"
cp "$here/run.sh" "$here/scummvm.ini" "$game/"
cp "$here/eob1.puppy" "$stage/.local/share/applications/"
cp "$here/icon.png" "$stage/.local/share/icons/eob1.png"

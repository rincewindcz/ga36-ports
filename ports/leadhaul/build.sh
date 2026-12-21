#!/usr/bin/env bash
# Lead Haul on LOVE 11.5: the runtime of lib/love-runtime.sh and the game file of
# PortMaster's port (the itch.io LeadHaul.love with its WAV audio converted to Ogg and
# a GLES fix in the g3d shader), with layer/ga36 added and loaded at the end of
# main.lua. The game is MIT licensed by YouDoYouBuddy.
#
# Usage: build.sh
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../../lib/cross.sh"
. "$GA36_ROOT/lib/love-runtime.sh"

PM_COMMIT=d5ad068dfd94abf0f9966f136e53342f5f14bdf2
LOVE_URL=https://raw.githubusercontent.com/PortsMaster/PortMaster-New/$PM_COMMIT/ports/leadhaul/leadhaul/leadhaul.love
LOVE_SHA256=37fb0af9861f689f0964cb414cf539613f2b3fce2267820c72d2df02b4c67e41
original=$DL_DIR/leadhaul-$PM_COMMIT.love

fetch_file "$LOVE_URL" "$LOVE_SHA256" "$original"

stage=$(stage_dir leadhaul)
game=$stage/ports/leadhaul
love_runtime "$game"
# Saves go to love/ next to run.sh, the save directory of LOVE.
mv "$game/love" "$game/love-11.5"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
unzip -q "$original" -d "$work/game"
cp -r "$here/layer/ga36" "$work/game/"
printf '\nrequire("ga36")\n' >> "$work/game/main.lua"
(cd "$work/game" && zip -qrX -9 "$game/leadhaul.love" .)
cp "$work/game/LICENSE" "$game/LICENSE.txt"
cp "$work/game/g3d/LICENSE" "$game/LICENSE-g3d.txt"

cp "$here/run.sh" "$game/"
cp "$here/LICENSE-PortMaster.txt" "$game/"
cp "$here/leadhaul.puppy" "$stage/.local/share/applications/"
cp "$here/icon.png" "$stage/.local/share/icons/leadhaul.png"

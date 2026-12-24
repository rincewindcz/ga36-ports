#!/usr/bin/env bash
# Tower of Jellycho on LOVE 11.5: the runtime of lib/love-runtime.sh and the handheld
# build of the game (tools/build_handheld.sh of its repository, which renders the
# synthesized notes ahead). The repository is private: JELLYCHO_DIR names a checkout.
#
# Usage: build.sh
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../../lib/cross.sh"
. "$GA36_ROOT/lib/love-runtime.sh"

JELLYCHO_DIR=${JELLYCHO_DIR:-$HOME/Programming/jellycho}

"$JELLYCHO_DIR/tools/build_handheld.sh"

stage=$(stage_dir jellycho)
game=$stage/ports/jellycho
love_runtime "$game"
# Settings, scores and tower images go to love/ next to run.sh, the save directory of LOVE.
mv "$game/love" "$game/love-11.5"

cp "$JELLYCHO_DIR/dist/jellycho-handheld.love" "$game/jellycho.love"
cp "$JELLYCHO_DIR/assets/SIL Open Font License.txt" "$game/LICENSE-Fascinate.txt"
cp "$here/run.sh" "$game/"
cp "$here/jellycho.puppy" "$stage/.local/share/applications/"
cp "$here/icon.png" "$stage/.local/share/icons/jellycho.png"

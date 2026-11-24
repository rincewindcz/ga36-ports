#!/bin/sh
# Starts Eye of the Beholder II on ScummVM. The game data lives in data/; config.ini
# (seeded from scummvm.ini), the saves and the log are next to this script.
# Saves of the Eye of the Beholder port are copied into saves/ for the party
# transfer, which looks for them under the eob target.
here=$(dirname "$(readlink -f "$0")")
export SDL_VIDEODRIVER=kmsdrm
# The kmsdrm window never gets keyboard focus here, and SDL drops pad events without it.
export SDL_JOYSTICK_ALLOW_BACKGROUND_EVENTS=1
cd "$here" || exit 1
[ -f config.ini ] || cp scummvm.ini config.ini
mkdir -p saves
cp -p ../eob1/saves/eob.* saves/ 2> /dev/null
exec ./scummvm --config="$here/config.ini" --logfile="$here/run.log" --path="$here/data" \
    --savepath="$here/saves" --themepath="$here" --extrapath="$here" eob2 "$@" > /dev/null 2>&1

#!/bin/sh
# Starts Eye of the Beholder on ScummVM. The game data lives in data/; config.ini
# (seeded from scummvm.ini), the saves and the log are next to this script.
here=$(dirname "$(readlink -f "$0")")
export SDL_VIDEODRIVER=kmsdrm
# The kmsdrm window never gets keyboard focus here, and SDL drops pad events without it.
export SDL_JOYSTICK_ALLOW_BACKGROUND_EVENTS=1
cd "$here" || exit 1
[ -f config.ini ] || cp scummvm.ini config.ini
mkdir -p saves
exec ./scummvm --config="$here/config.ini" --logfile="$here/run.log" --path="$here/data" \
    --savepath="$here/saves" --themepath="$here" --extrapath="$here" eob "$@" > /dev/null 2>&1

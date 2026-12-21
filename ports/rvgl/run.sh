#!/bin/sh
# Starts RVGL. The settings and the player profile come from defaults/ on the first start.
here=$(dirname "$(readlink -f "$0")")
cd "$here"
[ -f profiles/rvgl.ini ] || { mkdir -p profiles && cp defaults/rvgl.ini profiles/; }
[ -f profiles/player/profile.ini ] || { mkdir -p profiles/player && cp defaults/profile.ini profiles/player/; }
export LD_LIBRARY_PATH="$here/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export LD_PRELOAD="$here/lib/libga36opaque.so"
export SDL_VIDEODRIVER=kmsdrm
# The kmsdrm window never gets keyboard focus here, and SDL drops pad events without it.
export SDL_JOYSTICK_ALLOW_BACKGROUND_EVENTS=1
exec ./rvgl.armhf -nointro -profile player "$@" > run.log 2>&1

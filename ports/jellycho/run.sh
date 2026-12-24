#!/bin/sh
# Starts Tower of Jellycho; settings, scores and tower images go to love/tower-of-jellycho.
here=$(dirname "$(readlink -f "$0")")
export LD_LIBRARY_PATH="$here/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export XDG_DATA_HOME=$here
export JELLYCHO_HANDHELD=1
export SDL_VIDEODRIVER=kmsdrm
export LOVE_GRAPHICS_USE_OPENGLES=1
# The kmsdrm window never gets keyboard focus here, and SDL drops pad events without it.
export SDL_JOYSTICK_ALLOW_BACKGROUND_EVENTS=1
exec "$here/love-11.5" "$here/jellycho.love" "$@" > "$here/run.log" 2>&1

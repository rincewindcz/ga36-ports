#!/bin/sh
# Starts Extreme Tux Racer. share/etr holds the game data; lib/ holds SFML
# (DRM/KMS backend), gl4es (libGL.so.1), which runs the game's OpenGL 1.x
# calls on Mesa lima GLES 2, and OpenAL, Vorbis and FLAC. Settings,
# players and scores go to $HOME/.config/etr.
here=$(dirname "$(readlink -f "$0")")
export LD_LIBRARY_PATH="$here/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export LIBGL_ES=2
export LIBGL_GLES=/usr/lib/libGLESv2.so.2
export LIBGL_EGL=/usr/lib/libEGL.so.1
# The game draws its own mouse cursor unless ice_cursor is off.
config=$HOME/.config/etr
[ -f "$config/options.txt" ] || { mkdir -p "$config" && echo "*[fullscreen] 1 [ice_cursor] 0" > "$config/options.txt"; }
cd "$here" || exit 1
exec ./etr "$@" > "$here/run.log" 2>&1

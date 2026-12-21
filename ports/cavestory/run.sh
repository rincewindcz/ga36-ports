#!/bin/sh
# Starts Cave Story on the NXEngine core in RetroArch.
here=$(dirname "$(readlink -f "$0")")
mkdir -p "$here/saves"
exec retroarch --appendconfig "$here/retroarch.cfg" -L "$here/nxengine_libretro.so" "$here/Doukutsu.exe" > "$here/run.log" 2>&1

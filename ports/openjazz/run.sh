#!/bin/sh
# Starts OpenJazz. A full Jazz Jackrabbit copied to data/ is used instead of the
# shareware episode in shareware/. Config, saves and openjazz.log stay here.
here=$(dirname "$(readlink -f "$0")")
export SDL_VIDEODRIVER=kmsdrm
cd "$here" || exit 1
game=shareware
ls data | grep -qix 'panel.000' && game=data
exec ./OpenJazz "$game" > "$here/run.log" 2>&1

# ScummVM for goodluckOS, sourced by the Eye of the Beholder build scripts
# after cross.sh. Only the Kyra engine with its EoB subengine; SDL2 backend
# without OpenGL, cloud, networking, TTS or optional codecs, which the DOS,
# Amiga, PC-98 and FM Towns versions of EoB 1 and 2 do not use. The patch lets
# the pad type names and save descriptions in the game's text fields.
#
# scummvm_build: configures once and builds $SCUMMVM_OUT/scummvm
# scummvm_stage GAME_DIR: copies the binary, kyra.dat, the GUI theme and the licenses

SCUMMVM_REPO=https://github.com/scummvm/scummvm.git
SCUMMVM_COMMIT=7d2709da5136866589f7602f5f5a7b17de03420e
SCUMMVM_SRC=$SRC_DIR/scummvm
SCUMMVM_OUT=$BUILD_DIR/scummvm

scummvm_build() {
    local log=$SCUMMVM_OUT/build.log
    cross_sysroot
    fetch_commit "$SCUMMVM_SRC" "$SCUMMVM_REPO" "$SCUMMVM_COMMIT"
    apply_patches "$SCUMMVM_SRC" "$GA36_ROOT/lib/scummvm-eob-pad-text-input.patch"
    cross_pkgconfig

    # configure looks for an sdl2-config script; this one answers from the sysroot.
    mkdir -p "$SCUMMVM_OUT/bin"
    cat > "$SCUMMVM_OUT/bin/sdl2-config" << 'EOF'
#!/bin/sh
case $1 in
    --prefix) echo /usr ;;
    --version) pkg-config --modversion sdl2 ;;
    --cflags) pkg-config --cflags sdl2 ;;
    --libs | --static-libs) pkg-config --libs sdl2 ;;
esac
EOF
    chmod +x "$SCUMMVM_OUT/bin/sdl2-config"

    (
        cd "$SCUMMVM_OUT"
        export PATH=$SCUMMVM_OUT/bin:$PATH
        if [[ ! -f config.mk ]]; then
            CC="$CROSS_CC" CXX="$CROSS_CXX" LDFLAGS="$CROSS_LDFLAGS" \
                "$SCUMMVM_SRC/configure" --host=arm-linux-gnueabihf --backend=sdl \
                --enable-release --disable-debug --enable-optimizations --enable-ext-neon \
                --disable-all-engines --enable-engine=kyra,eob --disable-detection-full \
                --opengl-mode=none --disable-tinygl --disable-bink --disable-lua \
                --disable-cloud --disable-libcurl --disable-sdlnet --disable-tts --disable-dlc \
                --disable-updates --disable-taskbar --disable-system-dialogs --disable-eventrecorder \
                --disable-translation \
                --disable-mt32emu --disable-fluidsynth --disable-fluidlite --disable-timidity \
                --disable-seq-midi --disable-alsa --disable-sndio --disable-nuked-opl --disable-hq-scalers \
                --disable-ogg --disable-vorbis --disable-tremor --disable-flac --disable-mad \
                --disable-mpeg2 --disable-a52 --disable-theoradec --disable-faad --disable-mikmod \
                --disable-openmpt --disable-vpx --disable-mpcdec \
                --disable-jpeg --disable-png --disable-gif --disable-freetype2 --disable-fribidi \
                --disable-discord --disable-gtk --disable-imgui
        fi
        make -j"$JOBS"
    ) > "$log" 2>&1 || { tail -30 "$log" >&2; exit 1; }
}

scummvm_stage() {
    local game=$1
    llvm-strip -o "$game/scummvm" "$SCUMMVM_OUT/scummvm"
    cp "$SCUMMVM_SRC/dists/engine-data/kyra.dat" "$SCUMMVM_SRC/gui/themes/scummremastered.zip" "$game/"
    cp "$SCUMMVM_SRC/COPYING" "$game/LICENSE.txt"
    cp "$SCUMMVM_SRC/AUTHORS" "$game/AUTHORS.txt"
}

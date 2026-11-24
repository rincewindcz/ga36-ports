#!/usr/bin/env bash
# Extreme Tux Racer: SFML 2 game with OpenGL 1.x rendering. SFML 2.6 is built
# with its DRM/KMS backend, patched to create a GLES 2 context on Mesa lima
# for gl4es (lib/gl4es.sh). OpenAL, Vorbis, Ogg and FLAC come from Debian
# trixie; goodluckOS has none of them. The few GLU calls are replaced by a patch.
#
# Usage: build.sh
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../../lib/cross.sh"
. "$GA36_ROOT/lib/gl4es.sh"

GAME_REPO=https://github.com/jcowgill/extremetuxracer.git
GAME_COMMIT=b235e2ddc0e72f327b989fb43f130364bf865db8
SFML_REPO=https://github.com/SFML/SFML.git
SFML_COMMIT=5383d2b3948f805af55c9f8a4587ac72ec5981d1
# library and the Debian package it comes from
BUNDLED_LIBS=(libopenal.so.1:libopenal1 libFLAC.so.14:libflac14
              libvorbisenc.so.2:libvorbisenc2 libvorbisfile.so.3:libvorbisfile3 libvorbis.so.0:libvorbis0a
              libogg.so.0:libogg0)
SFML_LIBS=(system window graphics audio)
src=$SRC_DIR/extremetuxracer
sfml=$SRC_DIR/sfml
out=$BUILD_DIR/tuxracer
log=$out/build.log

cross_sysroot
fetch_commit "$src" "$GAME_REPO" "$GAME_COMMIT"
fetch_commit "$sfml" "$SFML_REPO" "$SFML_COMMIT"
apply_patches "$sfml" "$here"/patches/sfml-*.patch
apply_patches "$src" "$here"/patches/0*.patch

mkdir -p "$out"
stage=$(stage_dir tuxracer)
game=$stage/ports/tuxracer
{
    gl4es_build
    cross_cmake "$sfml" "$out/sfml-build" -DCMAKE_CXX_FLAGS="$CROSS_FLAGS -DSFML_GL4ES" \
        -DCMAKE_INSTALL_PREFIX="$out/sfml" -DSFML_USE_DRM=ON -DSFML_USE_SYSTEM_DEPS=ON \
        -DSFML_BUILD_NETWORK=OFF -DOPENGL_gl_LIBRARY="$GL4ES_LIB" -DOPENGL_INCLUDE_DIR="$SYSROOT/usr/include"
    cmake --install "$out/sfml-build"

    (cd "$src" && autoreconf -fi)
    sfml_cflags="-I$out/sfml/include"
    mkdir -p "$out/etr-build" "$out/gl"
    ln -sf "$GL4ES_LIB" "$out/gl/libGL.so"
    cd "$out/etr-build"
    "$src/configure" --host=arm-linux-gnueabihf \
        CC="$CROSS_CC" CXX="$CROSS_CXX" CXXFLAGS="-O2" LDFLAGS="$CROSS_LDFLAGS -L$out/gl" \
        SFML_SYSTEM_CFLAGS="$sfml_cflags" SFML_SYSTEM_LIBS="-L$out/sfml/lib -lsfml-system" \
        SFML_WINDOW_CFLAGS="$sfml_cflags" SFML_WINDOW_LIBS="-lsfml-window" \
        SFML_GRAPHICS_CFLAGS="$sfml_cflags" SFML_GRAPHICS_LIBS="-lsfml-graphics" \
        SFML_AUDIO_CFLAGS="$sfml_cflags" SFML_AUDIO_LIBS="-lsfml-audio"
    # The data directory is share/etr next to the binary.
    make -C src clean
    make -j"$JOBS" -C src CPPFLAGS="$sfml_cflags -DETR_DATA_DIR='\"share\"'"
} > "$log" 2>&1 || { tail -30 "$log" >&2; exit 1; }

mkdir -p "$game/lib/licenses"
llvm-strip -o "$game/etr" "$out/etr-build/src/etr"
llvm-strip -o "$game/lib/libGL.so.1" "$GL4ES_LIB"
for lib in "${SFML_LIBS[@]}"; do
    llvm-strip -o "$game/lib/libsfml-$lib.so.2.6" "$out/sfml/lib/libsfml-$lib.so.2.6"
done
deb_index
for entry in "${BUNDLED_LIBS[@]}"; do
    cp -L "$SYSROOT/usr/lib/arm-linux-gnueabihf/${entry%%:*}" "$game/lib/"
    deb_notice "${entry##*:}" "$SYSROOT" "$game/lib/licenses"
done
cp "$GL4ES_SRC/LICENSE" "$game/lib/licenses/gl4es.txt"
cp "$sfml/license.md" "$game/lib/licenses/sfml.md"
(cd "$src/data" && find . -name 'Makefile*' -prune -o -type f -print | cpio -pdm --quiet "$game/share/etr")
cp "$src/COPYING" "$game/COPYING.txt"
cp "$here/run.sh" "$game/"
cp "$here/tuxracer.puppy" "$stage/.local/share/applications/"
cp "$here/icon.png" "$stage/.local/share/icons/tuxracer.png"

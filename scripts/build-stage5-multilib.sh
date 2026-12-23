#!/usr/bin/env bash
set -euo pipefail

# Запускается ВНУТРИ чистого Stage 1 chroot (/cruor смонтирован):
# Включает 32-bit multilib (binutils, GCC 16.2.0 --enable-multilib, glibc-32bit) и собирает -32bit библиотеки (Этап 5a).

if [ ! -d "/cruor/profiles" ]; then
    echo "ERROR: must run inside CruorLinux chroot (/cruor not found)" >&2
    exit 1
fi

CRUOR_ROOT="/cruor"
cd "$CRUOR_ROOT"
source "$CRUOR_ROOT/profiles/common.env"
source "$CRUOR_ROOT/profiles/${CRUOR_LIBC:-glibc}-${CRUOR_ARCH:-x86_64}.env"

STAMPS="$CRUOR_BUILD_DIR/stamps-stage5ml-${CRUOR_LIBC}"
ML_WORK="$CRUOR_BUILD_DIR/work/stage5-multilib"
ML_TOOLS="$CRUOR_BUILD_DIR/ml-tools"
mkdir -p "$STAMPS" "$CRUOR_REPO_DIR" /usr/lib32

export PATH="/usr/bin"
export PYTHONPATH="$CRUOR_ROOT/pkg"

# M1: Binutils with multilib & i686 target
if [ ! -f "$STAMPS/m1-binutils.done" ]; then
    echo "[stage5a] >>> M1: Building multilib Binutils..."
    rm -rf "$ML_WORK/binutils" && mkdir -p "$ML_WORK/binutils"
    tar --no-same-owner -xf "$CRUOR_SRC_DIR/binutils-2.47.tar.xz" -C "$ML_WORK/binutils"
    src="$ML_WORK/binutils/binutils-2.47"
    sed -i 's/deplibs="\$add_dir \$deplibs"/deplibs="\$deplibs"/' "$src/ltmain.sh"
    mkdir -p "$src/build"
    (
        cd "$src/build"
        ../configure \
            --prefix=/usr \
            --build="$CRUOR_TRIPLET" \
            --host="$CRUOR_TRIPLET" \
            --sysconfdir=/etc \
            --enable-ld=default \
            --enable-plugins \
            --enable-shared \
            --disable-werror \
            --enable-64-bit-bfd \
            --enable-new-dtags \
            --enable-default-hash-style=gnu \
            --enable-multilib \
            --enable-targets=x86_64-cruor-linux-gnu,i686-cruor-linux-gnu \
            --disable-gprofng \
            --disable-nls
        make tooldir=/usr -j"$BUILD_JOBS"
        make tooldir=/usr install
    )
    rm -rf "$ML_WORK/binutils"
    touch "$STAMPS/m1-binutils.done"
fi

# M2: Temporary multilib C+libgcc compiler in /cruor/build/ml-tools to bootstrap glibc-32bit
if [ ! -f "$STAMPS/m2-gcc-boot.done" ]; then
    echo "[stage5a] >>> M2: Building bootstrap multilib GCC in $ML_TOOLS..."
    rm -rf "$ML_WORK/gcc-boot" "$ML_TOOLS" && mkdir -p "$ML_WORK/gcc-boot"
    tar --no-same-owner -xf "$CRUOR_SRC_DIR/gcc-16.2.0.tar.xz" -C "$ML_WORK/gcc-boot"
    src="$ML_WORK/gcc-boot/gcc-16.2.0"
    tar --no-same-owner -xf "$CRUOR_SRC_DIR/mpfr-4.2.2.tar.xz" -C "$src" && mv "$src/mpfr-4.2.2" "$src/mpfr"
    tar --no-same-owner -xf "$CRUOR_SRC_DIR/gmp-6.3.0.tar.xz" -C "$src" && mv "$src/gmp-6.3.0" "$src/gmp"
    tar --no-same-owner -xf "$CRUOR_SRC_DIR/mpc-1.4.1.tar.xz" -C "$src" && mv "$src/mpc-1.4.1" "$src/mpc"
    sed -e '/m64=/s/lib64/lib/' -i.orig "$src/gcc/config/i386/t-linux64"
    mkdir -p "$src/build"
    (
        cd "$src/build"
        LDFLAGS="$LDFLAGS_LOWMEM" ../configure \
            --prefix="$ML_TOOLS" \
            --build="$CRUOR_TRIPLET" \
            --host="$CRUOR_TRIPLET" \
            --target="$CRUOR_TRIPLET" \
            --with-as=/usr/bin/as \
            --with-ld=/usr/bin/ld \
            --with-newlib \
            --without-headers \
            --disable-bootstrap \
            --disable-fixincludes \
            --enable-default-pie \
            --enable-default-ssp \
            --disable-nls \
            --disable-shared \
            --enable-multilib \
            --with-multilib-list=m64,m32 \
            --disable-threads \
            --disable-libatomic \
            --disable-libgomp \
            --disable-libquadmath \
            --disable-libsanitizer \
            --disable-libssp \
            --disable-libvtv \
            --disable-libstdcxx \
            --enable-languages=c
        touch /usr/include/gnu/stubs-32.h
        make -j"$BUILD_JOBS" all-gcc
        make -j"$BUILD_JOBS" all-target-libgcc
        make install-gcc
        make install-target-libgcc
        rm -f /usr/include/gnu/stubs-32.h
        [ -f "$ML_TOOLS/lib/gcc/$CRUOR_TRIPLET/16.2.0/32/libgcc.a" ] || {
            echo "ERROR: ml-tools missing 32/libgcc.a" >&2
            exit 1
        }
    )
    rm -rf "$ML_WORK/gcc-boot"
    touch "$STAMPS/m2-gcc-boot.done"
fi

# M3: Build glibc + glibc-32bit using ml-tools gcc -m32 and install glibc-32bit into chroot /
if [ ! -f "$STAMPS/m3-glibc.done" ]; then
    echo "[stage5a] >>> M3: Building glibc + glibc-32bit..."
    rm -f "$CRUOR_REPO_DIR"/glibc-2.44-1-* "$CRUOR_REPO_DIR"/glibc-32bit-*
    CC32="$ML_TOOLS/bin/gcc -m32" CXX32="$ML_TOOLS/bin/gcc -m32" \
        "$CRUOR_ROOT/cruor" --libc glibc --arch x86_64 pkg build glibc
    "$CRUOR_ROOT/cruor" --libc glibc --arch x86_64 pkg index "$CRUOR_REPO_DIR"
    g64="$(python3 -c 'import json; print(json.load(open("/cruor/out/repo/glibc-x86_64/INDEX.json"))["packages"]["glibc"]["filename"])')"
    g32="$(python3 -c 'import json; print(json.load(open("/cruor/out/repo/glibc-x86_64/INDEX.json"))["packages"]["glibc-32bit"]["filename"])')"
    "$CRUOR_ROOT/cruor" --libc glibc --arch x86_64 pkg install --root / --nodeps --force "$CRUOR_REPO_DIR/$g64" >/dev/null
    "$CRUOR_ROOT/cruor" --libc glibc --arch x86_64 pkg install --root / --nodeps --force "$CRUOR_REPO_DIR/$g32" >/dev/null
    ldconfig || true
    touch "$STAMPS/m3-glibc.done"
fi

# M4: Rebuild final shared multilib GCC 16.2.0 in /usr (supports -m64 & -m32 C/C++)
if [ ! -f "$STAMPS/m4-gcc-final.done" ]; then
    echo "[stage5a] >>> M4: Building final full multilib GCC 16.2.0..."
    rm -rf "$ML_WORK/gcc-final" && mkdir -p "$ML_WORK/gcc-final"
    tar --no-same-owner -xf "$CRUOR_SRC_DIR/gcc-16.2.0.tar.xz" -C "$ML_WORK/gcc-final"
    src="$ML_WORK/gcc-final/gcc-16.2.0"
    tar --no-same-owner -xf "$CRUOR_SRC_DIR/mpfr-4.2.2.tar.xz" -C "$src" && mv "$src/mpfr-4.2.2" "$src/mpfr"
    tar --no-same-owner -xf "$CRUOR_SRC_DIR/gmp-6.3.0.tar.xz" -C "$src" && mv "$src/gmp-6.3.0" "$src/gmp"
    tar --no-same-owner -xf "$CRUOR_SRC_DIR/mpc-1.4.1.tar.xz" -C "$src" && mv "$src/mpc-1.4.1" "$src/mpc"
    sed -e '/m64=/s/lib64/lib/' -i.orig "$src/gcc/config/i386/t-linux64"
    mkdir -p "$src/build"
    (
        cd "$src/build"
        LDFLAGS="$LDFLAGS_LOWMEM" ../configure \
            --prefix=/usr \
            --build="$CRUOR_TRIPLET" \
            --host="$CRUOR_TRIPLET" \
            --target="$CRUOR_TRIPLET" \
            --with-as=/usr/bin/as \
            --with-ld=/usr/bin/ld \
            --enable-languages=c,c++ \
            --enable-default-pie \
            --enable-default-ssp \
            --enable-multilib \
            --with-multilib-list=m64,m32 \
            --disable-bootstrap \
            --disable-fixincludes \
            --disable-libsanitizer \
            --disable-libvtv \
            --disable-nls
        make -j"$BUILD_JOBS"
        make install
        ln -sf gcc /usr/bin/cc
    )
    rm -rf "$ML_WORK" "$ML_TOOLS"
    ldconfig || true
    gcc -print-multi-lib
    touch "$STAMPS/m4-gcc-final.done"
fi

# M5: Package gcc-libs + gcc-libs-32bit and build all -32bit multilib libraries in dependency order
MULTILIB_PACKAGES=(
    gcc-libs
    zlib-ng
    bzip2
    zstd
    xz
    elfutils
    libxcrypt
    openssl
    ncurses
    expat
    libffi
    util-linux
    eudev
    pcre2
    libxml2
    libpng
    freetype
    fontconfig
    pixman
    wayland
    libpciaccess
    libdrm
    libxau
    libxdmcp
    libxcb
    libx11
    libxext
    libxfixes
    libxi
    libxrender
    libxrandr
    libxcursor
    libxxf86vm
    libxshmfence
    libxkbcommon
    libglvnd
    vulkan-loader
    mesa
    dbus
    alsa-lib
    pipewire
)

for pkg in "${MULTILIB_PACKAGES[@]}"; do
    if [ -f "$STAMPS/m5-${pkg}.done" ]; then
        echo "[stage5a] Skipping built multilib package: $pkg"
        continue
    fi
    echo "[stage5a] >>> Building 64+32bit package: $pkg"
    rm -f "$CRUOR_REPO_DIR/${pkg}-"[0-9]* "$CRUOR_REPO_DIR/${pkg}-32bit-"* 2>/dev/null || true
    "$CRUOR_ROOT/cruor" --libc "$CRUOR_LIBC" --arch "$CRUOR_ARCH" pkg build "$pkg"
    "$CRUOR_ROOT/cruor" --libc "$CRUOR_LIBC" --arch "$CRUOR_ARCH" pkg index "$CRUOR_REPO_DIR"
    p64="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["packages"][sys.argv[2]]["filename"])' "$CRUOR_REPO_DIR/INDEX.json" "$pkg")"
    p32="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["packages"][sys.argv[2]+"-32bit"]["filename"])' "$CRUOR_REPO_DIR/INDEX.json" "$pkg")"
    "$CRUOR_ROOT/cruor" --libc "$CRUOR_LIBC" --arch "$CRUOR_ARCH" pkg install --root / --nodeps --force "$CRUOR_REPO_DIR/$p64" >/dev/null
    "$CRUOR_ROOT/cruor" --libc "$CRUOR_LIBC" --arch "$CRUOR_ARCH" pkg install --root / --nodeps --force "$CRUOR_REPO_DIR/$p32" >/dev/null
    ldconfig || true
    touch "$STAMPS/m5-${pkg}.done"
done

# Sanity verify -m32 C and C++ compilation inside chroot
echo '#include <stdio.h>
int main(void) { puts("CRUOR_32_C_OK"); return 0; }' > /tmp/ml32.c
gcc -m32 /tmp/ml32.c -o /tmp/ml32_c
readelf -l /tmp/ml32_c | grep -F '/lib/ld-linux.so.2'
/tmp/ml32_c

echo '#include <iostream>
int main() { std::cout << "CRUOR_32_CPP_OK\n"; return 0; }' > /tmp/ml32.cpp
g++ -m32 /tmp/ml32.cpp -o /tmp/ml32_cpp
/tmp/ml32_cpp
rm -f /tmp/ml32.c /tmp/ml32.cpp /tmp/ml32_c /tmp/ml32_cpp

echo "[stage5a] Multilib 32-bit stack ready!"

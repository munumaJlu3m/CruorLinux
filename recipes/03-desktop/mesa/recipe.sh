pkgname="mesa"
pkgver="26.3.2"
pkgrel="1"
pkgdesc="Open-source OpenGL/EGL/GBM drivers (virgl/softpipe for QEMU & GLVND host layer)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc gcc-libs expat zlib-ng zstd elfutils libdrm libglvnd wayland libx11 libxcb libxext libxshmfence libxxf86vm libxrandr libdisplay-info"
depends_musl="musl gcc-libs expat zlib-ng zstd elfutils libdrm libglvnd wayland libx11 libxcb libxext libxshmfence libxxf86vm libxrandr libdisplay-info"
triggers="ldconfig"

source="https://archive.mesa3d.org/mesa-${pkgver}.tar.xz"
sha256="a517285df253e605b5f5cb3ed600c2b2d44540e32ce46aa118d244bec89b103d"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --sysconfdir=/etc \
        --buildtype=release \
        -Dplatforms=x11,wayland \
        -Dgallium-drivers=softpipe,virgl \
        -Dvulkan-drivers= \
        -Dglvnd=enabled \
        -Degl=enabled \
        -Dgbm=enabled \
        -Dglx=dri \
        -Dgles1=disabled \
        -Dgles2=enabled \
        -Dopengl=true \
        -Dllvm=disabled \
        -Ddraw-use-llvm=false \
        -Dgallium-va=disabled \
        -Dspirv-tools=disabled \
        -Dlibunwind=disabled \
        -Dlmsensors=disabled \
        -Dvalgrind=disabled
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}

build_32() {
    rm -rf build32
    CC="${CC:-gcc} -m32" CXX="${CXX:-g++} -m32" \
    CFLAGS="$CFLAGS_32" CXXFLAGS="$CFLAGS_32" LDFLAGS="$LDFLAGS_COMMON" \
    PKG_CONFIG_LIBDIR="/usr/lib32/pkgconfig" \
    meson setup build32 \
        --prefix=/usr \
        --libdir=lib32 \
        --sysconfdir=/etc \
        --buildtype=release \
        -Dplatforms=x11,wayland \
        -Dgallium-drivers=softpipe,virgl \
        -Dvulkan-drivers= \
        -Dglvnd=enabled \
        -Degl=enabled \
        -Dgbm=enabled \
        -Dglx=dri \
        -Dgles1=disabled \
        -Dgles2=enabled \
        -Dopengl=true \
        -Dllvm=disabled \
        -Ddraw-use-llvm=false \
        -Dgallium-va=disabled \
        -Dspirv-tools=disabled \
        -Dlibunwind=disabled \
        -Dlmsensors=disabled \
        -Dvalgrind=disabled
    meson compile -C build32 -j"$BUILD_JOBS"
}

package_32() {
    DESTDIR="$PKGDIR" meson install -C build32
    rm -rf "$PKGDIR/usr/include" "$PKGDIR/usr/share"
}

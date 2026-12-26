pkgname="pipewire"
pkgver="1.6.12"
pkgrel="2"
pkgdesc="Low-latency multimedia and PulseAudio server (started only inside desktop session)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc gcc-libs dbus alsa-lib ncurses readline bluez sbc"
depends_musl="musl gcc-libs dbus alsa-lib ncurses readline bluez sbc"
triggers="ldconfig"

source="https://gitlab.freedesktop.org/pipewire/pipewire/-/archive/${pkgver}/pipewire-${pkgver}.tar.gz"
sha256="73dd5d5c7e67993d33de0930df5189bd5cb8883d8e3c81ab7866b1370f029eb3"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --sysconfdir=/etc \
        --buildtype=release \
        -Ddocs=disabled \
        -Dman=disabled \
        -Dexamples=disabled \
        -Dtests=disabled \
        -Dinstalled_tests=disabled \
        -Dsystemd-system-service=disabled \
        -Dsystemd-user-service=disabled \
        -Dlogind=disabled \
        -Dlibsystemd=disabled \
        -Dselinux=disabled \
        -Dgstreamer=disabled \
        -Dgstreamer-device-provider=disabled \
        -Dbluez5=enabled \
        -Dlibcamera=disabled \
        -Dflatpak=enabled \
        -Dsnap=disabled \
        -Dpipewire-v4l2=disabled \
        -Dpipewire-jack=disabled \
        -Dalsa=enabled \
        -Dpipewire-alsa=enabled \
        -Ddbus=enabled \
        -Dudev=enabled \
        -Dsession-managers='[]'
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
        --buildtype=release \
        -Ddocs=disabled -Dman=disabled -Dexamples=disabled -Dtests=disabled \
        -Dsystemd-system-service=disabled -Dsystemd-user-service=disabled \
        -Dlogind=disabled -Dlibsystemd=disabled -Dselinux=disabled \
        -Dgstreamer=disabled -Dbluez5=disabled -Dlibcamera=disabled \
        -Dflatpak=disabled -Dsnap=disabled \
        -Dpipewire-v4l2=disabled -Dpipewire-jack=disabled -Dpipewire-alsa=disabled -Dalsa=disabled \
        -Ddbus=enabled -Dudev=disabled -Dsession-managers='[]'
    meson compile -C build32 -j"$BUILD_JOBS"
}

package_32() {
    DESTDIR="$PKGDIR" meson install -C build32
    rm -rf "$PKGDIR/usr/bin" "$PKGDIR/usr/include" "$PKGDIR/usr/share" "$PKGDIR/etc"
}

pkgname="dbus"
pkgver="1.16.6"
pkgrel="2"
pkgdesc="Freedesktop message bus system"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc expat"
depends_musl="musl expat"
triggers="ldconfig"

source="https://dbus.freedesktop.org/releases/dbus/dbus-${pkgver}.tar.xz"
sha256="b22886548ec21a2a8347b47f32f0b97ec911c4cac86c421dc1e9ac52ed4d354a"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --sysconfdir=/etc \
        --localstatedir=/var \
        --buildtype=release \
        -Dsystemd=disabled \
        -Dapparmor=disabled \
        -Dselinux=disabled \
        -Dlibaudit=disabled \
        -Ddoxygen_docs=disabled \
        -Dducktype_docs=disabled \
        -Dxml_docs=disabled \
        -Dmodular_tests=disabled \
        -Dx11_autolaunch=disabled \
        -Ddbus_user=dbus \
        -Druntime_dir=/run \
        -Dsystem_pid_file=/run/dbus/pid \
        -Dsystem_socket=/run/dbus/system_bus_socket \
        -Dsession_socket_dir=/tmp \
        -Dtest_socket_dir=/tmp
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
    install -d "$PKGDIR/var/lib/dbus" "$PKGDIR/usr/share/dbus-1/services" "$PKGDIR/usr/share/dbus-1/system-services"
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
        --localstatedir=/var \
        --buildtype=release \
        -Dmessage_bus=false \
        -Dtools=false \
        -Dsystemd=disabled \
        -Dapparmor=disabled \
        -Dselinux=disabled \
        -Dlibaudit=disabled \
        -Ddoxygen_docs=disabled \
        -Dducktype_docs=disabled \
        -Dxml_docs=disabled \
        -Dmodular_tests=disabled \
        -Dx11_autolaunch=disabled
    meson compile -C build32 -j"$BUILD_JOBS"
}

package_32() {
    DESTDIR="$PKGDIR" meson install -C build32
    rm -rf "$PKGDIR/usr/include" "$PKGDIR/usr/share" "$PKGDIR/etc" "$PKGDIR/usr/bin" "$PKGDIR/var"
}

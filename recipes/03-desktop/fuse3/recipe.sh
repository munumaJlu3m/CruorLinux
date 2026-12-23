pkgname="fuse3"
pkgver="3.18.3"
pkgrel="1"
pkgdesc="Filesystem in Userspace (v3)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"
makedepends="meson ninja"
triggers="ldconfig"

source="https://github.com/libfuse/libfuse/releases/download/fuse-${pkgver}/fuse-${pkgver}.tar.gz"
sha256="bcd19582c5e30f7fe45dd86a5540e998590aa01903afc7ebcbeea6c8ac5421ee"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --sbindir=bin \
        --buildtype=release \
        -Duseroot=false \
        -Dexamples=false \
        -Dtests=false \
        -Dudevrulesdir=/usr/lib/udev/rules.d
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
    if [ -d "$PKGDIR/usr/sbin" ]; then
        install -d "$PKGDIR/usr/bin"
        mv "$PKGDIR/usr/sbin"/* "$PKGDIR/usr/bin/" 2>/dev/null || true
        rmdir "$PKGDIR/usr/sbin" 2>/dev/null || true
    fi
    rm -rf "$PKGDIR/etc/init.d" "$PKGDIR/dev"
}

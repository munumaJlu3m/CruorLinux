pkgname="wireplumber"
pkgver="0.5.21"
pkgrel="1"
pkgdesc="Session and policy manager for PipeWire (no systemd/elogind)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc glib lua pipewire"
depends_musl="musl glib lua pipewire"
triggers="ldconfig"

source="https://gitlab.freedesktop.org/pipewire/wireplumber/-/archive/${pkgver}/wireplumber-${pkgver}.tar.gz"
sha256="163f8e49725a1d442c7223799fad4764b1e07b18fd8218d6a4f9b2ac3096f844"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --sysconfdir=/etc \
        --buildtype=release \
        -Dsystem-lua=true \
        -Dsystem-lua-version=5.4 \
        -Dintrospection=disabled \
        -Ddoc=disabled \
        -Delogind=disabled \
        -Dsystemd=disabled \
        -Dsystemd-system-service=false \
        -Dsystemd-user-service=false \
        -Dtests=false \
        -Ddbus-tests=false
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}

pkgname="at-spi2-core"
pkgver="2.62.2"
pkgrel="1"
pkgdesc="Protocol definitions, daemon, ATK and AT-SPI client libraries"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc dbus glib libxml2 libx11 libxi libxtst"
depends_musl="musl dbus glib libxml2 libx11 libxi libxtst"
triggers="ldconfig"

source="https://download.gnome.org/sources/at-spi2-core/2.62/at-spi2-core-${pkgver}.tar.xz"
sha256="7ce81820ddf873b8d930177e0790f730f60d22d8e0acee9ba8f75d8202598de3"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --sysconfdir=/etc \
        --buildtype=release \
        -Ddefault_bus=dbus-daemon \
        -Duse_systemd=false \
        -Dgtk2_atk_adaptor=false \
        -Ddocs=false \
        -Dintrospection=disabled \
        -Dx11=enabled
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}

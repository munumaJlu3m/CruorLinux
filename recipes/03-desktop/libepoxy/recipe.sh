pkgname="libepoxy"
pkgver="1.5.10"
pkgrel="1"
pkgdesc="OpenGL function pointer management library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc libglvnd libx11"
depends_musl="musl libglvnd libx11"
triggers="ldconfig"

source="https://download.gnome.org/sources/libepoxy/1.5/libepoxy-${pkgver}.tar.xz"
sha256="072cda4b59dd098bba8c2363a6247299db1fa89411dc221c8b81b8ee8192e623"

build() {
    rm -rf build
    meson setup build --prefix=/usr --libdir=lib --buildtype=release -Dtests=false -Ddocs=false
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}

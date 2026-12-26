pkgname="inih"
pkgver="r63"
pkgrel="1"
pkgdesc="Simple INI file parser in C"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"
triggers="ldconfig"

source="inih-${pkgver}.tar.gz::https://github.com/benhoyt/inih/archive/refs/tags/${pkgver}.tar.gz"
sha256="5d7967de62c5bfdc4f9f5ab06ce44c9e498bae021c7dac5792c0696e76aa9963"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Ddistro_install=true \
        -Dwith_INIReader=false
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}

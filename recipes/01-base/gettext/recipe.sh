pkgname="gettext"
pkgver="1.0"
pkgrel="1"
pkgdesc="GNU internationalization utilities (msgfmt, autopoint)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"
triggers="ldconfig"

source="https://mirrors.kernel.org/gnu/gettext/gettext-${pkgver}.tar.xz"
sha256="71132a3fb71e68245b8f2ac4e9e97137d3e5c02f415636eb508ae607bc01add7"

build() {
    ./configure --prefix=/usr --libdir=/usr/lib --disable-static
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}

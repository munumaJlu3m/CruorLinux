pkgname="patch"
pkgver="2.8.1"
pkgrel="1"
pkgdesc="GNU patch utility"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"

source="https://mirrors.kernel.org/gnu/patch/patch-${pkgver}.tar.xz"
sha256="3240c7959c5347c8ed347e3c4201c0337bf4240d5cf09d68889e58eeaba30e17"

build() {
    ./configure --prefix=/usr
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}

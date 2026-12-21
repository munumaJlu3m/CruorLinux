pkgname="flex"
pkgver="2.7.24"
pkgrel="1"
pkgdesc="Fast lexical analyzer generator"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc m4"
depends_musl="musl m4"
triggers="ldconfig"

source="https://github.com/westes/flex/releases/download/v${pkgver}/flex-${pkgver}.tar.gz"
sha256="d680ebfea5d955693cc0a61076962cac547403d79c041208677c4a98ffee749b"

build() {
    ./configure --prefix=/usr --disable-static
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
    ln -sfn flex "$PKGDIR/usr/bin/lex"
}

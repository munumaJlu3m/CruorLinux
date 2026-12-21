pkgname="python"
pkgver="3.14.11"
pkgrel="1"
pkgdesc="Python 3 runtime (used by cruor-pkg inside target OS)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc openssl zlib-ng"
depends_musl="musl openssl zlib-ng"
triggers="ldconfig"

source="https://www.python.org/ftp/python/${pkgver}/Python-${pkgver}.tar.xz"
sha256="SKIP"

build() {
    ./configure \
        --prefix=/usr \
        --enable-shared \
        --with-system-expat=no \
        --without-ensurepip \
        --disable-test-modules
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
    ln -sfn python3 "$PKGDIR/usr/bin/python"
}

pkgname="python"
pkgver="3.14.11"
pkgrel="2"
pkgdesc="Python 3 runtime (used by cruor-pkg and meson inside target OS)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc openssl zlib-ng expat libffi readline"
depends_musl="musl openssl zlib-ng expat libffi readline"
triggers="ldconfig"

source="https://www.python.org/ftp/python/${pkgver}/Python-${pkgver}.tar.xz"
sha256="700b6544c39dab58dcde2d9358e77a3408995aa1bf9fa6eb51105432fe4e6335"

build() {
    ./configure \
        --prefix=/usr \
        --enable-shared \
        --with-system-expat \
        --without-ensurepip \
        --disable-test-modules
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
    ln -sfn python3 "$PKGDIR/usr/bin/python"
    find "$PKGDIR/usr/lib" -name 'libpython*.a' -delete
    rm -rf "$PKGDIR/usr/lib/python3.14"/{idlelib,pydoc_data,tkinter,turtledemo,turtle.py}
    find "$PKGDIR/usr/lib" -type d -name '__pycache__' -exec rm -rf {} +
    LD_LIBRARY_PATH="$PKGDIR/usr/lib" "$PKGDIR/usr/bin/python3" -m compileall -f -q -s "$PKGDIR" --invalidation-mode=checked-hash "$PKGDIR/usr/lib"
}

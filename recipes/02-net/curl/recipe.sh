pkgname="curl"
pkgver="8.24.0"
pkgrel="1"
pkgdesc="Command line tool and library for transferring data with URLs"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc openssl zlib-ng zstd ca-certificates"
depends_musl="musl openssl zlib-ng zstd ca-certificates"
triggers="ldconfig"

source="https://curl.se/download/curl-${pkgver}.tar.xz"
sha256="fc2186817a3966cc99567da5d7284bcd5ed0538d654a634f666ebeeeebe4b174"

build() {
    ./configure \
        --prefix=/usr \
        --libdir=/usr/lib \
        --disable-static \
        --with-openssl \
        --with-ca-bundle=/etc/ssl/certs/ca-certificates.crt \
        --without-libpsl \
        --without-libidn2
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}

pkgname="exfatprogs"
pkgver="1.4.5"
pkgrel="1"
pkgdesc="exFAT filesystem userspace utilities"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"

source="https://github.com/exfatprogs/exfatprogs/releases/download/${pkgver}/exfatprogs-${pkgver}.tar.xz"
sha256="68464a07d90e9fda5475df68800b88eac2bc76076d157fd13cd8d936e0c369b0"

build() {
    ./configure --prefix=/usr --sbindir=/usr/bin --disable-static
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}

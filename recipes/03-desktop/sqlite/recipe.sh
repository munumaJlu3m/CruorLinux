pkgname="sqlite"
pkgver="3.55.0"
pkgrel="1"
pkgdesc="C library implementing a self-contained SQL database engine"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc zlib-ng"
depends_musl="musl zlib-ng"
triggers="ldconfig"

source="https://sqlite.org/2026/sqlite-autoconf-3550000.tar.gz"
sha256="1d9c4569215c99f8e8e1c4a8aa405a89105de45bb1ce010a6bfba9dfa74049e8"

build() {
    CFLAGS="${CFLAGS:-} -DSQLITE_ENABLE_COLUMN_METADATA=1 -DSQLITE_ENABLE_UNLOCK_NOTIFY=1 -DSQLITE_ENABLE_DBSTAT_VTAB=1 -DSQLITE_SECURE_DELETE=1" \
    ./configure \
        --prefix=/usr \
        --libdir=/usr/lib \
        --disable-static \
        --disable-static-shell \
        --enable-fts4 \
        --enable-fts5 \
        --enable-rtree
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}

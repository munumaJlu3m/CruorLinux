pkgname="shadow"
pkgver="4.20.5"
pkgrel="1"
pkgdesc="Shadow password utilities (login, su, passwd, useradd)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc libxcrypt"
depends_musl="musl libxcrypt"
triggers="ldconfig"

source="https://github.com/shadow-maint/shadow/releases/download/${pkgver}/shadow-${pkgver}.tar.xz"
sha256="31bd734264278d49e6098282274a20f6bc2fe7224ccecd722a4d21cc45dc980b"

build() {
    ./configure \
        --prefix=/usr \
        --bindir=/usr/bin \
        --sbindir=/usr/bin \
        --sysconfdir=/etc \
        --disable-static \
        --disable-logind \
        --with-group-name-max-length=32 \
        --without-libbsd \
        --without-libpam
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" exec_prefix=/usr install
    if [ -d "$PKGDIR/usr/sbin" ]; then
        install -d "$PKGDIR/usr/bin"
        mv "$PKGDIR/usr/sbin"/* "$PKGDIR/usr/bin/" 2>/dev/null || true
        rmdir "$PKGDIR/usr/sbin" 2>/dev/null || true
    fi
    rm -f "$PKGDIR/usr/bin/groups" "$PKGDIR/usr/share/man/man1/groups.1"
}

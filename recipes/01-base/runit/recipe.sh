pkgname="runit"
pkgver="2.3.1"
pkgrel="1"
pkgdesc="Lightweight UNIX init scheme with service supervision"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"
provides="init"

source="https://smarden.org/runit/runit-${pkgver}.tar.gz"
sha256="SKIP"

prepare() {
    if [ -d "$SRCDIR/admin/runit-${pkgver}" ]; then
        cd "$SRCDIR/admin/runit-${pkgver}"
    fi
}

build() {
    local rdir="$SRCDIR"
    [ -d "$SRCDIR/admin/runit-${pkgver}" ] && rdir="$SRCDIR/admin/runit-${pkgver}"
    cd "$rdir/src"
    echo "${CC:-gcc} ${CFLAGS} -std=gnu17 -D_GNU_SOURCE" > conf-cc
    echo "${CC:-gcc} ${LDFLAGS}" > conf-ld
    package/compile || ../package/compile
}

package() {
    local rdir="$SRCDIR"
    [ -d "$SRCDIR/admin/runit-${pkgver}" ] && rdir="$SRCDIR/admin/runit-${pkgver}"
    install -d "$PKGDIR/usr/bin"
    for cmd in chpst runit runit-init runsv runsvchdir runsvdir sv svlogd utmpset; do
        install -m755 "$rdir/command/$cmd" "$PKGDIR/usr/bin/$cmd"
    done
    ln -sfn runit-init "$PKGDIR/usr/bin/init"
}

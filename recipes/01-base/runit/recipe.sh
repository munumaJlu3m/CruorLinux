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
sha256="634f23c8c4d1d440043be0fe928ddf904626289e97bfe7c5826e93aaf2cc6fe9"

_runit_root() {
    if [ -d "$SRCDIR/runit-${pkgver}" ]; then
        printf '%s\n' "$SRCDIR/runit-${pkgver}"
    elif [ -d "$SRCDIR/admin/runit-${pkgver}" ]; then
        printf '%s\n' "$SRCDIR/admin/runit-${pkgver}"
    else
        printf '%s\n' "$SRCDIR"
    fi
}

build() {
    local rdir
    rdir="$(_runit_root)"
    cd "$rdir"
    if [ "$CRUOR_LIBC" = "glibc" ]; then
        sed -i 's/ -static//g' src/Makefile
    fi
    echo "${CC:-gcc} ${CFLAGS} -std=gnu17 -D_GNU_SOURCE" > src/conf-cc
    echo "${CC:-gcc} ${LDFLAGS}" > src/conf-ld
    ./package/compile
}

package() {
    local rdir
    rdir="$(_runit_root)"
    install -d "$PKGDIR/usr/bin"
    for cmd in chpst runit runit-init runsv runsvchdir runsvdir sv svlogd utmpset; do
        install -m755 "$rdir/command/$cmd" "$PKGDIR/usr/bin/$cmd"
    done
    ln -sfn runit-init "$PKGDIR/usr/bin/init"
    cat > "$PKGDIR/usr/bin/poweroff" <<'EOF'
#!/bin/sh
exec /usr/bin/runit-init 0
EOF
    cat > "$PKGDIR/usr/bin/reboot" <<'EOF'
#!/bin/sh
exec /usr/bin/runit-init 6
EOF
    chmod 0755 "$PKGDIR/usr/bin/poweroff" "$PKGDIR/usr/bin/reboot"
    ln -sfn poweroff "$PKGDIR/usr/bin/halt"
}

pkgname="openntpd"
pkgver="7.9p1"
pkgrel="1"
pkgdesc="Portable OpenBSD NTP time synchronization daemon"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc openssl"
depends_musl="musl openssl"
conffiles="etc/ntpd.conf"

source="https://cdn.openbsd.org/pub/OpenBSD/OpenNTPD/openntpd-${pkgver}.tar.gz"
sha256="091eeb3f4e358e28c3ab2ea58f93d7a0b5758a20d7c8a0418e162e9b2c27addc"

build() {
    ./configure \
        --prefix=/usr \
        --sbindir=/usr/bin \
        --sysconfdir=/etc \
        --localstatedir=/var \
        --with-privsep-user=_ntp \
        --with-privsep-path=/var/empty
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
    install -d "$PKGDIR/etc"
    cat > "$PKGDIR/etc/ntpd.conf" <<'EOF'
servers pool.ntp.org
sensor *
constraints from "https://www.google.com/"
EOF
}

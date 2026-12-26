pkgname="opendoas"
pkgver="6.8.2"
pkgrel="2"
conffiles="etc/doas.conf"
pkgdesc="Portable OpenBSD doas utility for clean privilege escalation"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc shadow libxcrypt"
depends_musl="musl shadow"
makedepends="bison"

source="opendoas-${pkgver}.tar.gz::https://github.com/Duncaen/OpenDoas/archive/refs/tags/v${pkgver}.tar.gz"
sha256="6da058a0e70b7543bc60624389b0b00b686189ec933828c522bf8b2600495a67"

build() {
    ./configure \
        --prefix=/usr \
        --sysconfdir=/etc \
        --without-pam \
        --with-timestamp
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
    chmod 4755 "$PKGDIR/usr/bin/doas"
    install -d "$PKGDIR/etc"
    cat > "$PKGDIR/etc/doas.conf" <<'EOF'
permit persist :wheel
permit nopass root
EOF
    chmod 0600 "$PKGDIR/etc/doas.conf"
}

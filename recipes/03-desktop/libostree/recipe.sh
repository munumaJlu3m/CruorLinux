pkgname="libostree"
pkgver="2026.7"
pkgrel="1"
pkgdesc="Operating system and container binary deployment and upgrades"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc glib xz zlib-ng e2fsprogs curl gpgme openssl libarchive util-linux fuse3"
depends_musl="musl glib xz zlib-ng e2fsprogs curl gpgme openssl libarchive util-linux fuse3"
makedepends="bison"
triggers="ldconfig"

source="https://github.com/ostreedev/ostree/releases/download/v${pkgver}/libostree-${pkgver}.tar.xz"
sha256="43e0295e869927edfd41e7cb9cdf5ca8f8515a6f1460af4b381f1f701168494c"

build() {
    ./configure \
        --prefix=/usr \
        --libdir=/usr/lib \
        --sysconfdir=/etc \
        --localstatedir=/var \
        --disable-static \
        --with-curl \
        --without-soup \
        --without-soup3 \
        --with-gpgme \
        --without-composefs \
        --without-ed25519-libsodium \
        --with-crypto=openssl \
        --without-avahi \
        --without-selinux \
        --without-smack \
        --without-libsystemd \
        --with-libarchive \
        --disable-man
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
    rm -rf "$PKGDIR/usr/share/gtk-doc"
}

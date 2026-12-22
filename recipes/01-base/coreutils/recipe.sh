pkgname="coreutils"
pkgver="9.12"
pkgrel="1"
pkgdesc="Basic file, shell and text manipulation utilities of the GNU OS"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc libcap"
depends_musl="musl libcap"

source="https://mirrors.kernel.org/gnu/coreutils/coreutils-${pkgver}.tar.xz"
sha256="a480198559733e9b3da999e90543ac6f888a2caa544d8d664c5a1f17e528e210"

build() {
    FORCE_UNSAFE_CONFIGURE=1 ./configure \
        --prefix=/usr \
        --enable-install-program=hostname \
        --enable-no-install-program=kill,uptime
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}

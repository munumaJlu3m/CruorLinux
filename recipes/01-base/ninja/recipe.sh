pkgname="ninja"
pkgver="1.13.2"
pkgrel="1"
pkgdesc="Small build system with a focus on speed"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc python"
depends_musl="musl python"

source="https://github.com/ninja-build/ninja/archive/refs/tags/v${pkgver}.tar.gz"
sha256="974d6b2f4eeefa25625d34da3cb36bdcebe7fbce40f4c16ac0835fd1c0cbae17"

build() {
    python3 configure.py --bootstrap
}

package() {
    install -Dm755 ninja "$PKGDIR/usr/bin/ninja"
}

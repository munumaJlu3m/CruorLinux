pkgname="dejavu-fonts"
pkgver="2.37"
pkgrel="1"
pkgdesc="DejaVu TrueType font family"
pkgtype="repack"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="fontconfig"
depends_musl="fontconfig"
triggers="fontcache"

source="https://downloads.sourceforge.net/project/dejavu/dejavu/${pkgver}/dejavu-fonts-ttf-${pkgver}.tar.bz2"
sha256="fa9ca4d13871dd122f61258a80d01751d603b4d3ee14095d65453b4e846e17d7"

package() {
    install -d "$PKGDIR/usr/share/fonts/TTF"
    install -m644 ttf/*.ttf "$PKGDIR/usr/share/fonts/TTF/"
}

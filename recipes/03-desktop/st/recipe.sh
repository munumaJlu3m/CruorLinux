pkgname="st"
pkgver="0.9.3"
pkgrel="1"
pkgdesc="Simple terminal emulator for X11"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc libx11 libxft fontconfig freetype"
depends_musl="musl libx11 libxft fontconfig freetype"

source="https://dl.suckless.org/st/st-${pkgver}.tar.gz"
sha256="9ed9feabcded713d4ded38c8cebf36a3b08f0042ef7934a0e2b2409da56e649b"

prepare() {
    sed -i 's|/usr/X11R6/include|/usr/include|; s|/usr/X11R6/lib|/usr/lib|; s|^PREFIX = /usr/local|PREFIX = /usr|' config.mk
    sed -i 's|#000000|#0a0a0a|; s|Liberation Mono:pixelsize=12|DejaVu Sans Mono:pixelsize=14|' config.def.h
    sed -i '/tic -sx st.info/d' Makefile
}

build() {
    make PREFIX=/usr CC=cc -j"$BUILD_JOBS"
}

package() {
    make PREFIX=/usr CC=cc DESTDIR="$PKGDIR" install
}

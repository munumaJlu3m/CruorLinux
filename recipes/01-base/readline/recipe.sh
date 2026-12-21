pkgname="readline"
pkgver="8.3"
pkgrel="1"
pkgdesc="GNU line editing and command history library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc ncurses"
depends_musl="musl ncurses"
triggers="ldconfig"

source="https://mirrors.kernel.org/gnu/readline/readline-${pkgver}.tar.gz"
sha256="fe5383204467828cd495ee8d1d3c037a7eba1389c22bc6a041f627976f9061cc"

build() {
    ./configure --prefix=/usr --libdir=/usr/lib --disable-static --with-curses
    make -j"$BUILD_JOBS" SHLIB_LIBS="-lncursesw"
}

package() {
    make DESTDIR="$PKGDIR" install
}

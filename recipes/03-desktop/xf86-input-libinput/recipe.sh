pkgname="xf86-input-libinput"
pkgver="1.5.0"
pkgrel="1"
pkgdesc="Generic X.Org input driver based on libinput"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc xorg-server libinput"
depends_musl="musl xorg-server libinput"

source="https://www.x.org/releases/individual/driver/xf86-input-libinput-${pkgver}.tar.xz"
sha256="2524c35f196554ea11aef3bba1cf324759454e1d49f98ac026ace2f6003580e6"

build() {
    ./configure \
        --prefix=/usr \
        --libdir=/usr/lib \
        --disable-static
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}

pkgname="busybox"
pkgver="1.37.0"
pkgrel="1"
pkgdesc="Minimal static BusyBox binary used solely for CruorLinux Live ISO initramfs"
pkgtype="source"
arch="x86_64"
libc_support="glibc"
multilib="no"
depends=""
makedepends="make"

source="https://busybox.net/downloads/busybox-${pkgver}.tar.bz2"
sha256="3311dff32e746499f4df0d5df04d7eb396382d7e108bb9250e7b519b837043a4"

build() {
    make defconfig
    sed -i 's/# CONFIG_STATIC is not set/CONFIG_STATIC=y/' .config
    # Avoid tc/CBQ kernel header incompatibility on modern Linux 6.18+
    sed -i 's/CONFIG_TC=y/# CONFIG_TC is not set/' .config
    sed -i 's/CONFIG_SHA1_HWACCEL=y/# CONFIG_SHA1_HWACCEL is not set/' .config
    sed -i 's/CONFIG_SHA256_HWACCEL=y/# CONFIG_SHA256_HWACCEL is not set/' .config
    make -j"$BUILD_JOBS"
}

package() {
    install -Dm755 busybox "$PKGDIR/usr/libexec/cruor/busybox"
}

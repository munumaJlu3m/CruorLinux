pkgname="linux-firmware"
pkgver="20261124"
pkgrel="2"
pkgdesc="Full firmware meta-package (net/audio + AMD/Intel/NVIDIA GPUs)"
pkgtype="repack"
arch="x86_64"
libc_support="glibc"
multilib="no"
depends="linux-firmware-net linux-firmware-amdgpu linux-firmware-intel linux-firmware-nvidia"

source=""
sha256=""

package() {
    install -d "$PKGDIR/usr/lib/firmware"
}

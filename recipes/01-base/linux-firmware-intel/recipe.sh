pkgname="linux-firmware-intel"
pkgver="20261124"
pkgrel="1"
pkgdesc="Compressed Intel i915 & Xe GPU firmware"
pkgtype="repack"
arch="x86_64"
libc_support="glibc"
multilib="no"
depends="filesystem"

source="https://cdn.kernel.org/pub/linux/kernel/firmware/linux-firmware-${pkgver}.tar.xz"
sha256="2cabe10253005f55bf4bbc0ebb25c0964d66f7c4121ffa47853ff1e70ea1aa54"

prepare() {
    bash "$CRUOR_ROOT/scripts/pack-firmware.sh" prepare \
        "$CRUOR_SRC_DIR/linux-firmware-${pkgver}.tar.xz" "$pkgver" "$PWD" "$PKGDIR" "$pkgname" \
        "i915/*" "xe/*"
}

package() {
    bash "$CRUOR_ROOT/scripts/pack-firmware.sh" package \
        "$CRUOR_SRC_DIR/linux-firmware-${pkgver}.tar.xz" "$pkgver" "$PWD" "$PKGDIR" "$pkgname"
}

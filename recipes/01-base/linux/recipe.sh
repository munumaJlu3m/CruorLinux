pkgname="linux"
pkgver="6.18.70"
pkgrel="1"
pkgdesc="CruorLinux Linux kernel (initramfs-free Btrfs, zram, KVM/hardware)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="kmod"
depends_musl="kmod"
makedepends="bc bison flex perl elfutils openssl"
triggers="depmod"

source="https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-${pkgver}.tar.xz"
sha256="92226180b2aebb92a50e71842f84d94d032ac5bbca38adbb9fd975ddeba4c31c"

prepare() {
    make mrproper
    make x86_64_defconfig
    scripts/kconfig/merge_config.sh -m .config \
        "$CRUOR_ROOT/kernel/base.config" \
        "$CRUOR_ROOT/kernel/qemu.config"
    make olddefconfig
}

build() {
    make -j"$BUILD_JOBS" bzImage modules
}

package() {
    local krel
    krel="$(make -s kernelrelease)"
    install -Dm644 arch/x86/boot/bzImage "$PKGDIR/boot/vmlinuz-cruor"
    install -Dm644 System.map "$PKGDIR/boot/System.map-${krel}"
    install -Dm644 .config "$PKGDIR/boot/config-${krel}"
    make INSTALL_MOD_PATH="$PKGDIR/usr" INSTALL_MOD_STRIP=1 modules_install
    rm -f "$PKGDIR/usr/lib/modules/${krel}"/{build,source}
}

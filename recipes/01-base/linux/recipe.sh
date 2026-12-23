pkgname="linux"
pkgver="6.18.70"
pkgrel="3"
pkgdesc="CruorLinux Linux kernel (initramfs-free Btrfs, zram, KVM + desktop/gaming hardware)"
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
        "$CRUOR_ROOT/kernel/hardware.config" \
        "$CRUOR_ROOT/kernel/qemu.config"
    # Keep HDA controller built-in alongside generic/Realtek/HDMI codecs for fast initramfs-free boot
    scripts/config --enable SOUND --enable SND --enable SND_HDA_INTEL --enable SND_HDA_GENERIC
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

    # Save minimal Kbuild tree for out-of-tree modules (nvidia-open) without bloating image packages
    local kbuild="$CRUOR_BUILD_DIR/kbuild-${CRUOR_LIBC}"
    rm -rf "$kbuild"
    install -d "$kbuild" "$kbuild/arch/x86" "$kbuild/kernel" "$kbuild/tools"
    cp -a Makefile .config Module.symvers System.map "$kbuild/"
    [ -e Kconfig ] && cp -a Kconfig "$kbuild/" || true
    [ -e Kbuild ] && cp -a Kbuild "$kbuild/" || true
    cp -a include scripts "$kbuild/"
    [ -d certs ] && cp -a certs "$kbuild/" || true
    cp -a arch/x86/include arch/x86/Makefile* "$kbuild/arch/x86/"
    [ -d arch/x86/tools ] && cp -a arch/x86/tools "$kbuild/arch/x86/" || true
    [ -d tools/objtool ] && cp -a tools/objtool "$kbuild/tools/" || true
    [ -d arch/x86/kernel ] && mkdir -p "$kbuild/arch/x86/kernel" && find arch/x86/kernel -maxdepth 1 -name 'asm-offsets*' -exec cp -a {} "$kbuild/arch/x86/kernel/" \;
}

pkgname="limine"
pkgver="12.12.0"
pkgrel="1"
pkgdesc="Modern, lightweight UEFI/BIOS bootloader (CLI from source + official EFI/BIOS binaries)"
pkgtype="repack"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"

source="https://github.com/Limine-Bootloader/Limine/releases/download/v${pkgver}/limine-binary.tar.xz"
sha256="112c67884dcd7c9d3c2305fa039776915ac1bd7d3eb971cb3e744ebb9218ad30"

package() {
    cd "$SRCDIR"
    make CC="${CC:-gcc}" CFLAGS="$CFLAGS" LDFLAGS="$LDFLAGS" limine
    install -Dm755 limine "$PKGDIR/usr/bin/limine"
    install -d "$PKGDIR/usr/share/limine"
    for f in BOOTX64.EFI BOOTIA32.EFI limine-bios.sys limine-bios-cd.bin limine-bios-pxe.bin limine-uefi-cd.bin; do
        [ -f "$f" ] && install -m644 "$f" "$PKGDIR/usr/share/limine/$f"
    done
}

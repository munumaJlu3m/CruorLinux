pkgname="limine"
pkgver="12.12.0"
pkgrel="1"
pkgdesc="Modern, lightweight UEFI/BIOS bootloader (source CLI + official EFI binary)"
pkgtype="repack"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"

source="https://github.com/Limine-Bootloader/Limine/releases/download/v${pkgver}/limine-${pkgver}.tar.xz https://github.com/Limine-Bootloader/Limine/releases/download/v${pkgver}/limine-binary.tar.xz"
sha256="SKIP SKIP"

package() {
    # Собираем утилиту limine из исходников (только host/target CLI без LLVM)
    if [ -d "$WORKDIR/src/limine-${pkgver}" ]; then
        cd "$WORKDIR/src/limine-${pkgver}"
        ./configure --prefix=/usr --disable-uefi-ia32 --disable-uefi-x86-64 --disable-uefi-aarch64 --disable-uefi-riscv64 --disable-uefi-loongarch64
        make -j"$BUILD_JOBS"
        make DESTDIR="$PKGDIR" install
    fi
    # Устанавливаем официальные UEFI/BIOS бинарники Limine
    local bindir="$WORKDIR/src/limine-binary"
    if [ -d "$bindir" ]; then
        install -d "$PKGDIR/usr/share/limine"
        cp -a "$bindir"/* "$PKGDIR/usr/share/limine/"
    fi
}

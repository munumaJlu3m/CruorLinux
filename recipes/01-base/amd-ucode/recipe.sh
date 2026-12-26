pkgname="amd-ucode"
pkgver="20261124"
pkgrel="1"
pkgdesc="Microcode update files for AMD CPUs"
pkgtype="repack"
arch="x86_64"
libc_support="glibc"
multilib="no"
depends=""

source="https://cdn.kernel.org/pub/linux/kernel/firmware/linux-firmware-${pkgver}.tar.xz"
sha256="2cabe10253005f55bf4bbc0ebb25c0964d66f7c4121ffa47853ff1e70ea1aa54"

prepare() {
    rm -rf "$WORKDIR/amd-ucode-src"
    mkdir -p "$WORKDIR/amd-ucode-src"
    tar -xf "$CRUOR_SRC_DIR/linux-firmware-${pkgver}.tar.xz" \
        -C "$WORKDIR/amd-ucode-src" --strip-components=1 --wildcards \
        "linux-firmware-${pkgver}/amd-ucode/*.bin"
}

package() {
    install -d "$PKGDIR/boot" "$PKGDIR/usr/lib/firmware/amd-ucode"
    cp -a "$WORKDIR/amd-ucode-src/amd-ucode"/*.bin "$PKGDIR/usr/lib/firmware/amd-ucode/"
    local work="$WORKDIR/ucode-cpio"
    rm -rf "$work"
    mkdir -p "$work/kernel/x86/microcode"
    cat "$WORKDIR/amd-ucode-src/amd-ucode"/microcode_amd*.bin > "$work/kernel/x86/microcode/AuthenticAMD.bin"
    python3 - "$PKGDIR/boot/amd-ucode.img" "$work/kernel/x86/microcode/AuthenticAMD.bin" <<'PY'
import sys

out_path, bin_path = sys.argv[1], sys.argv[2]
data = open(bin_path, "rb").read()

def rec(ino, mode, nlink, name, payload=b""):
    nb = name.encode("ascii") + b"\0"
    hdr = f"070701{ino:08x}{mode:08x}{0:08x}{0:08x}{nlink:08x}{0:08x}{len(payload):08x}{0:08x}{0:08x}{0:08x}{0:08x}{len(nb):08x}{0:08x}".encode("ascii")
    out = hdr + nb
    if len(out) % 4:
        out += b"\0" * (4 - len(out) % 4)
    out += payload
    if len(payload) % 4:
        out += b"\0" * (4 - len(payload) % 4)
    return out

blob = b"".join([
    rec(1, 0o040755, 2, "kernel"),
    rec(2, 0o040755, 2, "kernel/x86"),
    rec(3, 0o040755, 2, "kernel/x86/microcode"),
    rec(4, 0o100644, 1, "kernel/x86/microcode/AuthenticAMD.bin", data),
    rec(0, 0, 1, "TRAILER!!!"),
])
if len(blob) % 512:
    blob += b"\0" * (512 - len(blob) % 512)
open(out_path, "wb").write(blob)
PY
}

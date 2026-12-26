pkgname="intel-ucode"
pkgver="20251111"
pkgrel="1"
pkgdesc="Microcode update files for Intel CPUs"
pkgtype="repack"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends=""
depends_musl=""

source="intel-microcode-${pkgver}.tar.gz::https://github.com/intel/Intel-Linux-Processor-Microcode-Data-Files/archive/refs/tags/microcode-${pkgver}.tar.gz"
sha256="5a9a0d17240f486461bc101ef74f2b8c10675cdd02d0ba0bd6168b061c62e970"

package() {
    install -d "$PKGDIR/boot" "$PKGDIR/usr/lib/firmware/intel-ucode"
    cp -a intel-ucode/. "$PKGDIR/usr/lib/firmware/intel-ucode/"
    local work="$WORKDIR/ucode-cpio"
    rm -rf "$work"
    mkdir -p "$work/kernel/x86/microcode"
    cat intel-ucode/* > "$work/kernel/x86/microcode/GenuineIntel.bin"
    python3 - "$PKGDIR/boot/intel-ucode.img" "$work/kernel/x86/microcode/GenuineIntel.bin" <<'PY'
import os, sys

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
    rec(4, 0o100644, 1, "kernel/x86/microcode/GenuineIntel.bin", data),
    rec(0, 0, 1, "TRAILER!!!"),
])
if len(blob) % 512:
    blob += b"\0" * (512 - len(blob) % 512)
open(out_path, "wb").write(blob)
PY
}

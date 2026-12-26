#!/usr/bin/env bash
set -euo pipefail

CRUOR_ROOT="${CRUOR_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
source "$CRUOR_ROOT/profiles/common.env"
source "$CRUOR_ROOT/profiles/${CRUOR_LIBC:-glibc}-${CRUOR_ARCH:-x86_64}.env"

ROOTFS="${CRUOR_ROOTFS_DIR}"
OUT_ISO="${CRUOR_OUT_DIR}/cruor-${CRUOR_ARCH}.iso"
LIVE_DEPS=(cruor-desktop cruor-wm e2fsprogs)

while [ $# -gt 0 ]; do
    case "$1" in
        --rootfs) ROOTFS="$2"; shift 2 ;;
        --out) OUT_ISO="$2"; shift 2 ;;
        *) echo "Unknown option: $1" >&2; exit 2 ;;
    esac
done

for tool in mksquashfs cpio zstd gzip mkfs.fat mcopy mmd truncate limine; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "ERROR: required host tool missing for mkiso: $tool" >&2
        exit 1
    fi
done

if [ ! -f "$ROOTFS/boot/vmlinuz-cruor" ]; then
    echo "ERROR: kernel missing at $ROOTFS/boot/vmlinuz-cruor" >&2
    exit 1
fi

LIMINE_DIR="$ROOTFS/usr/share/limine"
[ -d "$LIMINE_DIR" ] || LIMINE_DIR="$CRUOR_STAGE1_DIR/usr/share/limine"
if [ ! -f "$LIMINE_DIR/BOOTX64.EFI" ] || [ ! -f "$LIMINE_DIR/limine-uefi-cd.bin" ] || [ ! -f "$LIMINE_DIR/limine-bios-cd.bin" ]; then
    echo "ERROR: Limine CD/EFI binaries not found in $LIMINE_DIR" >&2
    exit 1
fi

BUSYBOX_BIN="$CRUOR_STAGE1_DIR/usr/libexec/cruor/busybox"
if [ ! -x "$BUSYBOX_BIN" ]; then
    echo "ERROR: static busybox missing at $BUSYBOX_BIN (build Stage 2 busybox first)" >&2
    exit 1
fi

if [ ! -x "$CRUOR_STAGE1_DIR/usr/bin/xorriso" ]; then
    echo "ERROR: xorriso missing at $CRUOR_STAGE1_DIR/usr/bin/xorriso (build Stage 2 xorriso first)" >&2
    exit 1
fi

WORK="$CRUOR_BUILD_DIR/iso-work"
LIVE_ROOT="$WORK/live-rootfs"
INITRAMFS_DIR="$WORK/initramfs"
ISO_DIR="$WORK/iso"
rm -rf "$WORK"
mkdir -p "$LIVE_ROOT" "$INITRAMFS_DIR" "$ISO_DIR/live" "$ISO_DIR/boot/limine" "$ISO_DIR/EFI/BOOT"

echo "[mkiso] 1/5 Preparing Live rootfs..."
cp -a "$ROOTFS"/. "$LIVE_ROOT/"
"$CRUOR_ROOT/cruor" --libc "$CRUOR_LIBC" --arch "$CRUOR_ARCH" pkg install \
    --root "$LIVE_ROOT" "${LIVE_DEPS[@]}" >/dev/null

for br in ungoogled-chromium firefox; do
    if [ -d "$LIVE_ROOT/var/db/cruor/installed/$br" ]; then
        "$CRUOR_ROOT/cruor" --libc "$CRUOR_LIBC" --arch "$CRUOR_ARCH" pkg remove --root "$LIVE_ROOT" --force "$br" >/dev/null || true
    fi
done

if command -v depmod >/dev/null 2>&1 && [ -d "$LIVE_ROOT/usr/lib/modules" ]; then
    for kdir in "$LIVE_ROOT/usr/lib/modules"/*; do
        [ -d "$kdir" ] && depmod -b "$LIVE_ROOT" "$(basename "$kdir")" 2>/dev/null || true
    done
fi

cp -a "$CRUOR_ROOT/overlay"/. "$LIVE_ROOT/"
sed -i "s|repo-glibc-x86_64|repo-${CRUOR_LIBC}-${CRUOR_ARCH}|g" "$LIVE_ROOT/etc/cruor-pkg.conf" || true
[ -f "$LIVE_ROOT/etc/shadow" ] && chmod 0600 "$LIVE_ROOT/etc/shadow"
for tool_bin in cruor-install cruor-snap cruor-clean cruor-check cruor-update cruor-ctl cruor-etc cruor-game cruor-power cruor-menu cruor-proton gpu-on gpu-off gpu-status; do
    [ -f "$LIVE_ROOT/usr/bin/$tool_bin" ] && chmod 0755 "$LIVE_ROOT/usr/bin/$tool_bin"
done
chmod +x "$LIVE_ROOT/etc/runit"/{1,2,3,ctrlaltdel}
find "$LIVE_ROOT/etc/sv" -name 'run' -exec chmod +x {} +

cat > "$LIVE_ROOT/etc/fstab" <<'EOF'
# Generated after install via cruor-install.
EOF
printf 'cruor-live\n' > "$LIVE_ROOT/etc/hostname"
touch "$LIVE_ROOT/etc/cruor-live-autologin"

mkdir -p "$LIVE_ROOT/etc/profile.d"
cat > "$LIVE_ROOT/etc/profile.d/live-motd.sh" <<'EOF'
if [ -f /etc/cruor-live-autologin ] && [ -z "${CRUOR_LIVE_MOTD_SHOWN:-}" ] && [ "${TERM:-}" != "dumb" ]; then
    export CRUOR_LIVE_MOTD_SHOWN=1
    printf '\n\033[1;31mCruorLinux Live\033[0m — run \033[1mcruor-install\033[0m\n'
    printf '  cruor-check | iwctl | lsblk\n\n'
fi
EOF

rm -rf "$LIVE_ROOT/var/service"
mkdir -p "$LIVE_ROOT/var/service"
for svc in agetty-tty1 agetty-ttyS0 dhcpcd dbus iwd; do
    [ -d "$LIVE_ROOT/etc/sv/$svc" ] && ln -sfn "/etc/sv/$svc" "$LIVE_ROOT/var/service/$svc"
done

cp -a "$LIVE_ROOT/boot/vmlinuz-cruor" "$ISO_DIR/boot/vmlinuz-cruor"
UCODE_LINES=""
for ucode in intel-ucode.img amd-ucode.img; do
    if [ -f "$LIVE_ROOT/boot/$ucode" ]; then
        cp -a "$LIVE_ROOT/boot/$ucode" "$ISO_DIR/boot/$ucode"
        UCODE_LINES="${UCODE_LINES}    module_path: boot():/boot/${ucode}"$'\n'
    fi
done
rm -rf "$LIVE_ROOT/boot"/*

echo "[mkiso] 2/5 Building minimal BusyBox Live initramfs..."
mkdir -p "$INITRAMFS_DIR"/{bin,dev,proc,sys,newroot,run/live/medium,run/live/rootfs,run/live/cow}
cp -f "$BUSYBOX_BIN" "$INITRAMFS_DIR/bin/busybox"
chmod 0755 "$INITRAMFS_DIR/bin/busybox"
for cmd in sh ash mount umount mkdir sleep switch_root blkid ls cat mdev seq grep awk modprobe cp; do
    ln -sf busybox "$INITRAMFS_DIR/bin/$cmd"
done

cat > "$INITRAMFS_DIR/init" <<'EOF'
#!/bin/sh
export PATH=/bin
mount -t proc proc /proc
mount -t sysfs sysfs /sys
mount -t devtmpfs devtmpfs /dev
mkdir -p /dev/pts
mdev -s

MED="/run/live/medium"
SQFS="$MED/live/filesystem.squashfs"

echo ">>> CruorLinux Live: searching boot media..."
found=0
i=0
while [ "$i" -lt 40 ]; do
    mdev -s
    for dev in /dev/sd* /dev/vd* /dev/nvme*n* /dev/mmcblk* /dev/sr*; do
        [ -b "$dev" ] || continue
        bname="${dev#/dev/}"
        if [ -r "/sys/block/${bname}/size" ] && [ "$(cat "/sys/block/${bname}/size" 2>/dev/null || echo 0)" -eq 0 ]; then
            continue
        fi
        if mount -o ro "$dev" "$MED" 2>/dev/null; then
            if [ -f "$SQFS" ]; then
                found=1
                break 2
            fi
            umount "$MED" 2>/dev/null || true
        fi
    done
    i=$(( i + 1 ))
    sleep 0.25
done

if [ "$found" -ne 1 ]; then
    echo "ERROR: Could not locate live media (/live/filesystem.squashfs)!"
    exec /bin/sh
fi

TORAM=0
for arg in $(cat /proc/cmdline); do
    [ "$arg" = "toram" ] && TORAM=1
done

if [ "$TORAM" -eq 1 ]; then
    echo ">>> CruorLinux Live: copying SquashFS into RAM..."
    mkdir -p /run/live/toram
    mount -t tmpfs -o size=80% tmpfs /run/live/toram
    cp "$SQFS" /run/live/toram/filesystem.squashfs
    mount -t squashfs -o loop,ro /run/live/toram/filesystem.squashfs /run/live/rootfs
    umount "$MED" 2>/dev/null || true
else
    mount -t squashfs -o loop,ro "$SQFS" /run/live/rootfs
fi
mount -t tmpfs -o size=60% tmpfs /run/live/cow
mkdir -p /run/live/cow/upper /run/live/cow/work
mount -t overlay overlay -o lowerdir=/run/live/rootfs,upperdir=/run/live/cow/upper,workdir=/run/live/cow/work /newroot

mkdir -p /newroot/run
mount -t tmpfs -o mode=0755,nosuid,nodev run /newroot/run
mkdir -p /newroot/run/live/medium /newroot/run/live/rootfs /newroot/run/live/cow
if [ "$TORAM" -eq 1 ]; then
    mkdir -p /newroot/run/live/toram
    mount --move /run/live/toram /newroot/run/live/toram
else
    mount --move "$MED" /newroot/run/live/medium
fi
mount --move /run/live/rootfs /newroot/run/live/rootfs
mount --move /run/live/cow /newroot/run/live/cow

mount --move /dev /newroot/dev
mount --move /sys /newroot/sys
mount --move /proc /newroot/proc

exec switch_root /newroot /usr/bin/runit-init
EOF
chmod 0755 "$INITRAMFS_DIR/init"

(
    cd "$INITRAMFS_DIR"
    find . -print0 | cpio --null -o --format=newc --owner=0:0 2>/dev/null | zstd -q -10 > "$ISO_DIR/boot/initramfs.img"
)

echo "[mkiso] 3/5 Compressing rootfs into SquashFS (zstd)..."
python3 - "$LIVE_ROOT" <<'PY'
import os, sys
from pathlib import Path
root = Path(sys.argv[1])
db = root / "var" / "db" / "cruor" / "installed"
if db.is_dir():
    for files_txt in db.glob("*/FILES"):
        for line in files_txt.read_text(encoding="utf-8", errors="ignore").splitlines():
            parts = line.split("\t")
            if len(parts) == 6 and parts[0] == "f":
                mode = parts[1]
                relpath = parts[5].replace("\\\\", "\\").replace("\\t", "\t").replace("\\n", "\n")
                if len(mode) == 4 and mode[0] in ("2", "4", "6", "7"):
                    p = root / relpath
                    if p.is_file() and not p.is_symlink():
                        os.chmod(p, int(mode, 8))
PY
mksquashfs "$LIVE_ROOT" "$ISO_DIR/live/filesystem.squashfs" \
    -comp zstd -Xcompression-level 9 -b 262144 -all-root -noappend -quiet

echo "[mkiso] 4/5 Installing Limine ISO bootloader..."
cp -f "$LIMINE_DIR/limine-bios.sys" "$ISO_DIR/boot/limine/"
cp -f "$LIMINE_DIR/limine-bios-cd.bin" "$ISO_DIR/boot/limine/"
cp -f "$LIMINE_DIR/limine-uefi-cd.bin" "$ISO_DIR/boot/limine/"
cp -f "$LIMINE_DIR/BOOTX64.EFI" "$ISO_DIR/EFI/BOOT/BOOTX64.EFI"

cat > "$ISO_DIR/boot/limine/limine.conf" <<EOF
timeout: 3
default_entry: 1

/CruorLinux Live & Installer
    protocol: linux
    path: boot():/boot/vmlinuz-cruor
${UCODE_LINES}    module_path: boot():/boot/initramfs.img
    cmdline: quiet console=tty0 console=ttyS0,115200

/CruorLinux Live (Copy to RAM)
    protocol: linux
    path: boot():/boot/vmlinuz-cruor
${UCODE_LINES}    module_path: boot():/boot/initramfs.img
    cmdline: quiet toram console=tty0 console=ttyS0,115200

/CruorLinux Live (Verbose Debug)
    protocol: linux
    path: boot():/boot/vmlinuz-cruor
${UCODE_LINES}    module_path: boot():/boot/initramfs.img
    cmdline: loglevel=7 console=tty0 console=ttyS0,115200
EOF
cp -f "$ISO_DIR/boot/limine/limine.conf" "$ISO_DIR/EFI/BOOT/limine.conf"

echo "[mkiso] 5/5 Writing UEFI+BIOS hybrid ISO via xorriso..."
mkdir -p "$CRUOR_OUT_DIR"
rm -f "$OUT_ISO"

# Build ISO inside chroot using Cruor's compiled xorriso, then install BIOS stage on host
"$CRUOR_ROOT/scripts/enter-chroot.sh" bash -c "
set -euo pipefail
/usr/bin/xorriso -as mkisofs \
    -R -r -J -V CRUOR_ISO \
    -b boot/limine/limine-bios-cd.bin \
    -no-emul-boot -boot-load-size 4 -boot-info-table \
    -hfsplus -apm-block-size 2048 \
    --efi-boot boot/limine/limine-uefi-cd.bin \
    -efi-boot-part --efi-boot-image --protective-msdos-label \
    '/cruor/${WORK#"$CRUOR_ROOT"/}/iso' \
    -o '/cruor/${OUT_ISO#"$CRUOR_ROOT"/}' >/dev/null
"
limine bios-install "$OUT_ISO"
(cd "$(dirname "$OUT_ISO")" && sha256sum "$(basename "$OUT_ISO")" > "$(basename "$OUT_ISO").sha256")

rm -rf "$WORK"
ls -lh "$OUT_ISO"
echo "[mkiso] Ready: $OUT_ISO (write to USB with Rufus DD/ISO mode or Ventoy, or boot directly in QEMU)"

#!/usr/bin/env bash
set -euo pipefail

CRUOR_ROOT="${CRUOR_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
source "$CRUOR_ROOT/profiles/common.env"
source "$CRUOR_ROOT/profiles/${CRUOR_LIBC:-glibc}-${CRUOR_ARCH:-x86_64}.env"

ROOTFS="${CRUOR_ROOTFS_DIR}"
DESKTOP="no"
OUT_IMG="${CRUOR_OUT_DIR}/cruor-${CRUOR_LIBC}-${CRUOR_ARCH}.img"
OUT_SET="no"
DISK_SIZE_MB=4096
SIZE_SET="no"
ESP_SIZE_MB=256

while [ $# -gt 0 ]; do
    case "$1" in
        --desktop) DESKTOP="yes"; shift ;;
        --rootfs) ROOTFS="$2"; shift 2 ;;
        --out) OUT_IMG="$2"; OUT_SET="yes"; shift 2 ;;
        --size-mb) DISK_SIZE_MB="$2"; SIZE_SET="yes"; shift 2 ;;
        *) echo "Unknown option: $1" >&2; exit 2 ;;
    esac
done

if [ "$DESKTOP" = "yes" ]; then
    [ "$OUT_SET" = "no" ] && OUT_IMG="${CRUOR_OUT_DIR}/cruor-${CRUOR_LIBC}-${CRUOR_ARCH}-desktop.img"
    [ "$SIZE_SET" = "no" ] && DISK_SIZE_MB=8192
fi

for tool in sgdisk mkfs.fat mcopy mmd mkfs.btrfs dd truncate; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "ERROR: required host tool missing for mkimage: $tool" >&2
        exit 1
    fi
done

if [ ! -f "$ROOTFS/boot/vmlinuz-cruor" ]; then
    echo "ERROR: kernel missing at $ROOTFS/boot/vmlinuz-cruor" >&2
    exit 1
fi

LIMINE_EFI=""
for candidate in \
    "$ROOTFS/usr/share/limine/BOOTX64.EFI" \
    "/usr/share/limine/BOOTX64.EFI"; do
    if [ -f "$candidate" ]; then
        LIMINE_EFI="$candidate"
        break
    fi
done
if [ -z "$LIMINE_EFI" ]; then
    echo "ERROR: Limine BOOTX64.EFI not found in rootfs or /usr/share/limine" >&2
    exit 1
fi

mkdir -p "$CRUOR_OUT_DIR" "$CRUOR_BUILD_DIR/img-work"
WORK="$CRUOR_BUILD_DIR/img-work"
rm -rf "$WORK"/*

ESP_START_SEC=2048
ESP_SECTORS=$(( ESP_SIZE_MB * 2048 ))
ROOT_START_SEC=$(( ESP_START_SEC + ESP_SECTORS ))
TOTAL_SECTORS=$(( DISK_SIZE_MB * 2048 ))
ROOT_SECTORS=$(( TOTAL_SECTORS - ROOT_START_SEC - 2048 ))

if [ "$ROOT_SECTORS" -le 524288 ]; then
    echo "ERROR: --size-mb too small ($DISK_SIZE_MB MB)" >&2
    exit 1
fi

EFI_UUID="$(cat /proc/sys/kernel/random/uuid)"
ROOT_UUID="$(cat /proc/sys/kernel/random/uuid)"

echo "[mkimage] Creating GPT image $OUT_IMG (${DISK_SIZE_MB} MiB)..."
rm -f "$OUT_IMG"
truncate -s "${DISK_SIZE_MB}M" "$OUT_IMG"
sgdisk --zap-all "$OUT_IMG" >/dev/null
sgdisk \
    -n "1:${ESP_START_SEC}:+${ESP_SECTORS}" -t 1:ef00 -c 1:"CRUOR_EFI" -u "1:${EFI_UUID}" \
    -n "2:${ROOT_START_SEC}:+${ROOT_SECTORS}" -t 2:8300 -c 2:"CRUOR_ROOT" -u "2:${ROOT_UUID}" \
    "$OUT_IMG" >/dev/null

# 1. Собираем FAT32 ESP-раздел без root
ESP_IMG="$WORK/esp.img"
truncate -s "${ESP_SIZE_MB}M" "$ESP_IMG"
mkfs.fat -F 32 -n "CRUOR_EFI" "$ESP_IMG" >/dev/null

LIMINE_CONF="$WORK/limine.conf"
UCODE_LINES=""
for ucode in intel-ucode.img amd-ucode.img; do
    if [ -f "$ROOTFS/boot/$ucode" ]; then
        UCODE_LINES="${UCODE_LINES}    module_path: boot():/${ucode}\n"
    fi
done
python3 - "$CRUOR_ROOT/overlay/boot/limine.conf" "$LIMINE_CONF" "$ROOT_UUID" "$UCODE_LINES" <<'PY'
import sys
from pathlib import Path
src, dst, puuid, ucode = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4].replace("\\n", "\n")
txt = Path(src).read_text(encoding="utf-8").replace("__ROOT_PARTUUID__", puuid)
out = []
for line in txt.splitlines(True):
    out.append(line)
    if line.lstrip().startswith("path: boot():/vmlinuz-cruor") and ucode:
        out.append(ucode)
Path(dst).write_text("".join(out), encoding="utf-8")
PY

mmd -i "$ESP_IMG" ::/EFI ::/EFI/BOOT
mcopy -i "$ESP_IMG" "$LIMINE_EFI" ::/EFI/BOOT/BOOTX64.EFI
mcopy -i "$ESP_IMG" "$LIMINE_CONF" ::/limine.conf
for bf in "$ROOTFS"/boot/*; do
    [ -e "$bf" ] && mcopy -i "$ESP_IMG" "$bf" "::/$(basename "$bf")"
done

# 2. Собираем Btrfs-раздел с subvolumes @, @home, @snapshots без mount -o loop
BTRFS_STAGE="$WORK/btrfs-stage"
mkdir -p "$BTRFS_STAGE/@" "$BTRFS_STAGE/@home" "$BTRFS_STAGE/@games" "$BTRFS_STAGE/@persist" "$BTRFS_STAGE/@snapshots"
cp -a "$ROOTFS"/. "$BTRFS_STAGE/@/"
if [ "$DESKTOP" = "yes" ]; then
    echo "[mkimage] Installing cruor-desktop stack into staging rootfs..."
    "$CRUOR_ROOT/cruor" --libc "$CRUOR_LIBC" --arch "$CRUOR_ARCH" pkg install \
        --root "$BTRFS_STAGE/@" cruor-desktop >/dev/null
fi
mkdir -p "$BTRFS_STAGE/@/.snapshots" "$BTRFS_STAGE/@/home" "$BTRFS_STAGE/@/games" "$BTRFS_STAGE/@/persist" "$BTRFS_STAGE/@/boot"
rm -rf "$BTRFS_STAGE/@/boot"/*

# Обеспечиваем актуальный modules.dep даже если rootfs собирался без host depmod
if command -v depmod >/dev/null 2>&1 && [ -d "$BTRFS_STAGE/@/usr/lib/modules" ]; then
    for kdir in "$BTRFS_STAGE/@/usr/lib/modules"/*; do
        [ -d "$kdir" ] && depmod -b "$BTRFS_STAGE/@" "$(basename "$kdir")" 2>/dev/null || true
    done
fi

# Копируем системный overlay поверх rootfs и подставляем реальные PARTUUID
cp -a "$CRUOR_ROOT/overlay"/. "$BTRFS_STAGE/@/"
sed -i "s|repo-glibc-x86_64|repo-${CRUOR_LIBC}-${CRUOR_ARCH}|g" "$BTRFS_STAGE/@/etc/cruor-pkg.conf" || true
[ -f "$BTRFS_STAGE/@/etc/shadow" ] && chmod 0600 "$BTRFS_STAGE/@/etc/shadow"
for tool_bin in cruor-install cruor-snap cruor-check cruor-update; do
    [ -f "$BTRFS_STAGE/@/usr/bin/$tool_bin" ] && chmod 0755 "$BTRFS_STAGE/@/usr/bin/$tool_bin"
done
chmod +x "$BTRFS_STAGE/@/etc/runit"/{1,2,3,ctrlaltdel}
find "$BTRFS_STAGE/@/etc/sv" -name 'run' -exec chmod +x {} +

sed -e "s/__ROOT_PARTUUID__/${ROOT_UUID}/g" \
    -e "s/__EFI_PARTUUID__/${EFI_UUID}/g" \
    "$CRUOR_ROOT/overlay/etc/fstab" > "$BTRFS_STAGE/@/etc/fstab"

mkdir -p "$BTRFS_STAGE/@/var/service"
ENABLED_SERVICES=(agetty-tty1 agetty-ttyS0 dhcpcd)
if [ "$DESKTOP" = "yes" ]; then
    ENABLED_SERVICES+=(dbus seatd ly)
    if ! grep -q '^cruor:' "$BTRFS_STAGE/@/etc/passwd"; then
        echo 'cruor:x:1000:1000:Cruor User:/home/cruor:/bin/bash' >> "$BTRFS_STAGE/@/etc/passwd"
    fi
    if ! grep -q '^cruor:' "$BTRFS_STAGE/@/etc/group"; then
        echo 'cruor:x:1000:' >> "$BTRFS_STAGE/@/etc/group"
    fi
    python3 - "$BTRFS_STAGE/@/etc/group" <<'PY'
import sys
from pathlib import Path
p = Path(sys.argv[1])
targets = {"audio", "video", "input", "render", "seat", "wheel", "users"}
lines = []
for ln in p.read_text(encoding="utf-8").splitlines():
    parts = ln.split(":")
    if len(parts) == 4 and parts[0] in targets:
        members = [m for m in parts[3].split(",") if m]
        if "cruor" not in members:
            members.append("cruor")
        parts[3] = ",".join(members)
        lines.append(":".join(parts))
    else:
        lines.append(ln)
p.write_text("\n".join(lines) + "\n", encoding="utf-8")
PY
    if ! grep -q '^cruor:' "$BTRFS_STAGE/@/etc/shadow"; then
        cruor_hash="$(openssl passwd -6 -salt cruordesk cruor)"
        echo "cruor:${cruor_hash}:20000:0:99999:7:::" >> "$BTRFS_STAGE/@/etc/shadow"
        chmod 0600 "$BTRFS_STAGE/@/etc/shadow"
    fi
    mkdir -p "$BTRFS_STAGE/@home/cruor"
    [ -d "$BTRFS_STAGE/@/etc/skel" ] && cp -a "$BTRFS_STAGE/@/etc/skel"/. "$BTRFS_STAGE/@home/cruor/"
fi
for svc in "${ENABLED_SERVICES[@]}"; do
    if [ -d "$BTRFS_STAGE/@/etc/sv/$svc" ]; then
        ln -sfn "/etc/sv/$svc" "$BTRFS_STAGE/@/var/service/$svc"
    fi
done

ROOT_IMG="$WORK/root.btrfs.img"
ROOT_IMG_BYTES=$(( ROOT_SECTORS * 512 ))
truncate -s "$ROOT_IMG_BYTES" "$ROOT_IMG"

# Создаём Btrfs с владельцем 0:0 (root:root) и сохранением setuid-прав даже при сборке без sudo
_run_btrfs_mkfs() {
    mkfs.btrfs -f -L "CRUOR_ROOT" \
        --rootdir "$BTRFS_STAGE" \
        --subvol "rw:@" \
        --subvol "rw:@home" \
        --subvol "rw:@games" \
        --subvol "rw:@persist" \
        --subvol "rw:@snapshots" \
        "$ROOT_IMG" >/dev/null
}

if [ "$(id -u)" -eq 0 ]; then
    _run_btrfs_mkfs
else
    unshare --user --map-root-user bash -c '
        set -euo pipefail
        [ -f "$1/@/etc/shadow" ] && chmod 0600 "$1/@/etc/shadow"
        mkfs.btrfs -f -L "CRUOR_ROOT" \
            --rootdir "$1" \
            --subvol "rw:@" \
            --subvol "rw:@home" \
            --subvol "rw:@games" \
            --subvol "rw:@persist" \
            --subvol "rw:@snapshots" \
            "$2" >/dev/null
    ' _ "$BTRFS_STAGE" "$ROOT_IMG"
fi

# 3. Записываем оба раздела в GPT-образ (conv=sparse экономит место на диске хоста)
dd if="$ESP_IMG" of="$OUT_IMG" bs=512 seek="$ESP_START_SEC" conv=sparse,notrunc status=none
dd if="$ROOT_IMG" of="$OUT_IMG" bs=512 seek="$ROOT_START_SEC" conv=sparse,notrunc status=none

if command -v limine >/dev/null 2>&1; then
    limine bios-install "$OUT_IMG" >/dev/null 2>&1 || true
fi

rm -rf "$WORK"
echo "[mkimage] Ready: $OUT_IMG"
echo "[mkimage] EFI PARTUUID=$EFI_UUID  ROOT PARTUUID=$ROOT_UUID"

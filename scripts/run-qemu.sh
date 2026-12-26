#!/usr/bin/env bash
set -euo pipefail

CRUOR_ROOT="${CRUOR_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
source "$CRUOR_ROOT/profiles/common.env"
source "$CRUOR_ROOT/profiles/${CRUOR_LIBC:-glibc}-${CRUOR_ARCH:-x86_64}.env"

IMG="${CRUOR_OUT_DIR}/cruor-${CRUOR_LIBC}-${CRUOR_ARCH}.img"
IMG_SET="no"
ISO="${CRUOR_OUT_DIR}/cruor-${CRUOR_ARCH}.iso"
ISO_MODE="no"
USB_MODE="no"
ATTACH_DISK=""
MEM="512M"
MEM_SET="no"
CPUS="2"
DESKTOP="no"
HEADLESS="no"
MEASURE="no"

while [ $# -gt 0 ]; do
    case "$1" in
        --desktop) DESKTOP="yes"; shift ;;
        --iso) ISO_MODE="yes"; shift ;;
        --iso-path) ISO_MODE="yes"; ISO="$2"; shift 2 ;;
        --usb) ISO_MODE="yes"; USB_MODE="yes"; shift ;;
        --disk) ATTACH_DISK="$2"; shift 2 ;;
        --img) IMG="$2"; IMG_SET="yes"; shift 2 ;;
        --mem) MEM="$2"; MEM_SET="yes"; shift 2 ;;
        --cpus) CPUS="$2"; shift 2 ;;
        --headless) HEADLESS="yes"; shift ;;
        --measure) HEADLESS="yes"; MEASURE="yes"; shift ;;
        *) echo "Unknown option: $1" >&2; exit 2 ;;
    esac
done

if [ "$DESKTOP" = "yes" ]; then
    [ "$IMG_SET" = "no" ] && IMG="${CRUOR_OUT_DIR}/cruor-${CRUOR_LIBC}-${CRUOR_ARCH}-desktop.img"
    [ "$MEM_SET" = "no" ] && MEM="1536M"
fi

if [ "$ISO_MODE" = "yes" ] && [ "$MEM_SET" = "no" ]; then
    MEM="2048M"
fi

if ! command -v qemu-system-x86_64 >/dev/null 2>&1; then
    echo "ERROR: qemu-system-x86_64 not installed on host (pacman -S qemu-base edk2-ovmf)" >&2
    exit 1
fi
if [ "$ISO_MODE" = "yes" ]; then
    if [ ! -f "$ISO" ]; then
        echo "ERROR: ISO image not found: $ISO" >&2
        exit 1
    fi
elif [ ! -f "$IMG" ]; then
    echo "ERROR: disk image not found: $IMG" >&2
    exit 1
fi

OVMF_CODE=""
OVMF_VARS_SRC=""
for pair in \
    "/usr/share/edk2/x64/OVMF_CODE.4m.fd:/usr/share/edk2/x64/OVMF_VARS.4m.fd" \
    "/usr/share/edk2/x64/OVMF_CODE.fd:/usr/share/edk2/x64/OVMF_VARS.fd" \
    "/usr/share/OVMF/OVMF_CODE.fd:/usr/share/OVMF/OVMF_VARS.fd"; do
    c="${pair%%:*}"
    v="${pair##*:}"
    if [ -f "$c" ] && [ -f "$v" ]; then
        OVMF_CODE="$c"
        OVMF_VARS_SRC="$v"
        break
    fi
done

if [ -z "$OVMF_CODE" ]; then
    echo "ERROR: OVMF firmware not found (install edk2-ovmf)" >&2
    exit 1
fi

mkdir -p "$CRUOR_BUILD_DIR/qemu"
OVMF_VARS="$CRUOR_BUILD_DIR/qemu/OVMF_VARS.fd"
[ "$DESKTOP" = "yes" ] && OVMF_VARS="$CRUOR_BUILD_DIR/qemu/OVMF_VARS-desktop.fd"
cp -f "$OVMF_VARS_SRC" "$OVMF_VARS"

ACCEL_ARGS=("-cpu" "max")
if [ -r /dev/kvm ] && [ -w /dev/kvm ]; then
    ACCEL_ARGS=("-enable-kvm" "-cpu" "host")
fi

DISPLAY_ARGS=("-vga" "none" "-device" "virtio-gpu-pci")
if [ "$HEADLESS" = "yes" ]; then
    if [ "$DESKTOP" = "yes" ]; then
        DISPLAY_ARGS=("-vga" "none" "-device" "virtio-gpu-pci" "-display" "none" "-serial" "stdio")
    else
        DISPLAY_ARGS=("-nographic")
    fi
fi

AUDIO_ARGS=()
if [ "$DESKTOP" = "yes" ]; then
    AUDIO_ARGS=("-audiodev" "none,id=snd0" "-device" "intel-hda" "-device" "hda-duplex,audiodev=snd0")
fi

MEDIA_ARGS=()
if [ "$ISO_MODE" = "yes" ]; then
    if [ "$USB_MODE" = "yes" ]; then
        MEDIA_ARGS+=(-drive "if=none,id=cruor_usb,format=raw,readonly=on,file=$ISO" -device "qemu-xhci,id=xhci" -device "usb-storage,drive=cruor_usb,bootindex=1")
    else
        MEDIA_ARGS+=(-drive "if=none,id=cruor_cd,media=cdrom,readonly=on,file=$ISO" -device "ide-cd,drive=cruor_cd,bootindex=1")
    fi
    if [ -n "$ATTACH_DISK" ]; then
        MEDIA_ARGS+=(-drive "if=virtio,format=raw,file=$ATTACH_DISK")
    fi
else
    MEDIA_ARGS+=(-drive "if=virtio,format=raw,file=$IMG")
fi

QEMU_CMD=(
    qemu-system-x86_64
    "${ACCEL_ARGS[@]}"
    -smp "$CPUS"
    -m "$MEM"
    -drive "if=pflash,format=raw,readonly=on,file=$OVMF_CODE"
    -drive "if=pflash,format=raw,file=$OVMF_VARS"
    "${MEDIA_ARGS[@]}"
    -netdev "user,id=net0"
    -device "virtio-net-pci,netdev=net0,romfile="
    "${AUDIO_ARGS[@]}"
    "${DISPLAY_ARGS[@]}"
)

if [ "$MEASURE" = "no" ]; then
    exec "${QEMU_CMD[@]}"
fi

# Автоматизированный тест загрузки + замер ОЗУ через серийную консоль
exec python3 - "${QEMU_CMD[@]}" <<'PY'
import os
import pty
import select
import subprocess
import sys
import time

cmd = sys.argv[1:]
master, slave = pty.openpty()
proc = subprocess.Popen(cmd, stdin=slave, stdout=slave, stderr=slave, close_fds=True)
os.close(slave)

buf = bytearray()
deadline = time.time() + 90

def read_until(needle: bytes, timeout: float = 45.0) -> str:
    end = time.time() + timeout
    while time.time() < end:
        r, _, _ = select.select([master], [], [], 0.5)
        if master in r:
            try:
                chunk = os.read(master, 4096)
            except OSError:
                break
            if not chunk:
                break
            buf.extend(chunk)
            sys.stdout.buffer.write(chunk)
            sys.stdout.buffer.flush()
            if needle in buf:
                return buf.decode("utf-8", "replace")
    raise TimeoutError(f"Timed out waiting for {needle!r}")

try:
    read_until(b"login:", timeout=60.0)
    os.write(master, b"root\n")
    time.sleep(1.5)
    os.write(master, b"uname -a; free -m; cat /proc/swaps; ps -eo pid,comm,rss; printf 'CRUOR_%s\\n' DONE\n")
    read_until(b"CRUOR_DONE", timeout=20.0)
    os.write(master, b"poweroff\n")
    proc.wait(timeout=20)
finally:
    os.close(master)
    if proc.poll() is None:
        proc.terminate()
PY

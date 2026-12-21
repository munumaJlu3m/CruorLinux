#!/usr/bin/env bash
set -euo pipefail

CRUOR_ROOT="${CRUOR_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
source "$CRUOR_ROOT/profiles/common.env"
source "$CRUOR_ROOT/profiles/${CRUOR_LIBC:-glibc}-${CRUOR_ARCH:-x86_64}.env"

IMG="${CRUOR_OUT_DIR}/cruor-${CRUOR_LIBC}-${CRUOR_ARCH}.img"
MEM="512M"
CPUS="2"
HEADLESS="no"
MEASURE="no"

while [ $# -gt 0 ]; do
    case "$1" in
        --img) IMG="$2"; shift 2 ;;
        --mem) MEM="$2"; shift 2 ;;
        --cpus) CPUS="$2"; shift 2 ;;
        --headless) HEADLESS="yes"; shift ;;
        --measure) HEADLESS="yes"; MEASURE="yes"; shift ;;
        *) echo "Unknown option: $1" >&2; exit 2 ;;
    esac
done

if ! command -v qemu-system-x86_64 >/dev/null 2>&1; then
    echo "ERROR: qemu-system-x86_64 not installed on host (pacman -S qemu-base edk2-ovmf)" >&2
    exit 1
fi
if [ ! -f "$IMG" ]; then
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
[ -f "$OVMF_VARS" ] || cp "$OVMF_VARS_SRC" "$OVMF_VARS"

ACCEL_ARGS=("-cpu" "max")
if [ -r /dev/kvm ] && [ -w /dev/kvm ]; then
    ACCEL_ARGS=("-enable-kvm" "-cpu" "host")
fi

DISPLAY_ARGS=("-device" "virtio-gpu-pci")
if [ "$HEADLESS" = "yes" ]; then
    DISPLAY_ARGS=("-nographic")
fi

QEMU_CMD=(
    qemu-system-x86_64
    "${ACCEL_ARGS[@]}"
    -smp "$CPUS"
    -m "$MEM"
    -drive "if=pflash,format=raw,readonly=on,file=$OVMF_CODE"
    -drive "if=pflash,format=raw,file=$OVMF_VARS"
    -drive "if=virtio,format=raw,file=$IMG"
    -netdev "user,id=net0"
    -device "virtio-net-pci,netdev=net0"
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
    os.write(master, b"poweroff -f\n")
    proc.wait(timeout=20)
finally:
    os.close(master)
    if proc.poll() is None:
        proc.terminate()
PY

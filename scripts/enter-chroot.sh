#!/usr/bin/env bash
set -euo pipefail

CRUOR_ROOT="${CRUOR_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
source "$CRUOR_ROOT/profiles/common.env"
source "$CRUOR_ROOT/profiles/${CRUOR_LIBC:-glibc}-${CRUOR_ARCH:-x86_64}.env"

ROOTFS="${CRUOR_CHROOT_ROOTFS:-$CRUOR_STAGE1_DIR}"
TOOLS_DIR="${CRUOR_STAGE0_DIR}"

if [ "${1:-}" = "--rootfs" ]; then
    ROOTFS="$2"
    shift 2
fi

if [ ! -d "$ROOTFS/usr/bin" ]; then
    echo "ERROR: rootfs does not look initialized: $ROOTFS" >&2
    exit 1
fi

mkdir -p "$ROOTFS"/{dev,proc,sys,run,tmp,cruor,tools}

CHROOT_CMD=("$@")
if [ ${#CHROOT_CMD[@]} -eq 0 ]; then
    CHROOT_CMD=("/usr/bin/bash" "--login")
fi

exec unshare --user --map-root-user --mount --pid --fork --ipc --uts \
    --mount-proc="$ROOTFS/proc" \
    bash -c '
        set -euo pipefail
        ROOTFS="$1"
        CRUOR_ROOT="$2"
        TOOLS_DIR="$3"
        CRUOR_LIBC="$4"
        CRUOR_ARCH="$5"
        BUILD_JOBS="$6"
        LINK_JOBS="$7"
        shift 7

        mount --rbind /dev "$ROOTFS/dev"
        mount --make-rslave "$ROOTFS/dev"
        mount --rbind /sys "$ROOTFS/sys"
        mount --make-rslave "$ROOTFS/sys"
        mount -t tmpfs -o mode=1777 tmpfs "$ROOTFS/tmp"
        mount -t tmpfs -o mode=0755 tmpfs "$ROOTFS/run"
        mount --bind "$CRUOR_ROOT" "$ROOTFS/cruor"
        if [ -d "$TOOLS_DIR/bin" ]; then
            mount --bind "$TOOLS_DIR" "$ROOTFS/tools"
        fi

        exec chroot "$ROOTFS" /usr/bin/env -i \
            HOME=/root \
            TERM="${TERM:-xterm-256color}" \
            PS1="(cruor-${CRUOR_LIBC}-chroot) \u:\w\$ " \
            PATH="/usr/bin:/tools/bin" \
            CRUOR_ROOT="/cruor" \
            CRUOR_LIBC="$CRUOR_LIBC" \
            CRUOR_ARCH="$CRUOR_ARCH" \
            BUILD_JOBS="$BUILD_JOBS" \
            LINK_JOBS="$LINK_JOBS" \
            "$@"
    ' _ "$ROOTFS" "$CRUOR_ROOT" "$TOOLS_DIR" "$CRUOR_LIBC" "$CRUOR_ARCH" "$BUILD_JOBS" "$LINK_JOBS" "${CHROOT_CMD[@]}"

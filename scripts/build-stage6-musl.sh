#!/usr/bin/env bash
set -euo pipefail

# Host-side orchestrator for building the complete Stage 6 musl edition of CruorLinux.
CRUOR_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$CRUOR_ROOT"

export CRUOR_LIBC="musl"
export CRUOR_ARCH="x86_64"

echo "[stage6] >>> Fetching musl-specific sources..."
"$CRUOR_ROOT/scripts/fetch-sources.sh" "$CRUOR_ROOT/scripts/sources-stage6-musl.list"

echo "[stage6] >>> Stage 0 + Stage 1 cross-toolchain (musl)..."
CRUOR_LIBC=musl "$CRUOR_ROOT/scripts/stage0-toolchain.sh"

echo "[stage6] >>> Entering musl chroot to build Stage 1b, 2, 3, 4, Flatpak, and cruor-compat..."
CRUOR_LIBC=musl "$CRUOR_ROOT/scripts/enter-chroot.sh" /cruor/scripts/stage1-chroot-prep.sh
CRUOR_LIBC=musl "$CRUOR_ROOT/scripts/enter-chroot.sh" /cruor/scripts/build-stage2.sh
CRUOR_LIBC=musl "$CRUOR_ROOT/scripts/enter-chroot.sh" /cruor/scripts/build-stage3.sh
CRUOR_LIBC=musl "$CRUOR_ROOT/scripts/enter-chroot.sh" /cruor/scripts/build-stage4.sh
CRUOR_LIBC=musl "$CRUOR_ROOT/scripts/enter-chroot.sh" /cruor/scripts/build-flatpak.sh
CRUOR_LIBC=musl "$CRUOR_ROOT/scripts/enter-chroot.sh" /cruor/scripts/build-stage5-apps.sh
CRUOR_LIBC=musl "$CRUOR_ROOT/scripts/enter-chroot.sh" bash -ec '
    export PATH=/usr/bin PYTHONPATH=/cruor/pkg
    /cruor/cruor --libc musl --arch x86_64 pkg build --no-32bit cruor-compat
    /cruor/cruor --libc musl --arch x86_64 pkg index /cruor/out/repo/musl-x86_64
'

echo "[stage6] >>> Building musl minimal and desktop disk images..."
CRUOR_LIBC=musl "$CRUOR_ROOT/scripts/mkimage.sh"
CRUOR_LIBC=musl "$CRUOR_ROOT/scripts/mkimage.sh" --desktop

echo "[stage6] musl edition build complete!"
ls -lh "$CRUOR_ROOT/out/cruor-musl-x86_64"*.img

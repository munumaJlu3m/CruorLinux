#!/usr/bin/env bash
set -euo pipefail

# Shared helper to extract and zstd-compress firmware subsets cleanly.
# Usage: pack-firmware.sh <mode:prepare|package> <tarball> <pkgver> <workdir> <pkgdir> <licname> <patterns...>

MODE="$1"
ARC="$2"
VER="$3"
WORK="$4"
PKGDIR="$5"
LICNAME="$6"
shift 6

TOP="linux-firmware-${VER}"

if [ "$MODE" = "prepare" ]; then
    rm -rf "$WORK/fw"
    mkdir -p "$WORK/fw"
    ARGS=()
    for pat in "$@"; do
        ARGS+=("${TOP}/${pat}")
    done
    tar -xf "$ARC" -C "$WORK/fw" --strip-components=1 --wildcards \
        "${TOP}/LICEN*" "${TOP}/WHENCE" "${ARGS[@]}" 2>/dev/null || true
    exit 0
fi

if [ "$MODE" = "package" ]; then
    DST="$PKGDIR/usr/lib/firmware"
    install -d "$DST" "$PKGDIR/usr/share/licenses/${LICNAME}"
    cp -a "$WORK/fw"/LICEN* "$WORK/fw/WHENCE" "$PKGDIR/usr/share/licenses/${LICNAME}/" 2>/dev/null || true
    rm -rf "$WORK/fw"/LICEN* "$WORK/fw/WHENCE"
    cp -a "$WORK/fw"/. "$DST/" 2>/dev/null || true

    python3 - "$DST" <<'PY'
import os, subprocess, sys
from pathlib import Path

root = Path(sys.argv[1])
targets = []
symlinks = []
for p in sorted(root.rglob("*")):
    if p.is_symlink():
        symlinks.append(p)
    elif p.is_file() and not p.name.endswith(".zst"):
        targets.append(p)

if targets:
    batch = []
    for p in targets:
        batch.append(str(p))
        if len(batch) >= 200:
            subprocess.run(["zstd", "-q", "-T0", "-19", "--rm", *batch], check=True)
            batch.clear()
    if batch:
        subprocess.run(["zstd", "-q", "-T0", "-19", "--rm", *batch], check=True)

for link in symlinks:
    if link.name.endswith(".zst"):
        continue
    orig_tgt = os.readlink(link)
    new_tgt = orig_tgt if orig_tgt.endswith(".zst") else orig_tgt + ".zst"
    new_link = Path(str(link) + ".zst")
    link.unlink()
    new_link.symlink_to(new_tgt)
PY
fi

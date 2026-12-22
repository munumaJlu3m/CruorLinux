#!/usr/bin/env bash
set -euo pipefail

# Запускается ВНУТРИ чистого Stage 1 chroot:
# Добавляет meson/ninja в chroot и собирает пакеты Stage 3 (ell, dbus, iwd) в репозиторий.

if [ ! -d "/cruor/profiles" ]; then
    echo "ERROR: must run inside CruorLinux chroot (/cruor not found)" >&2
    exit 1
fi

CRUOR_ROOT="/cruor"
cd "$CRUOR_ROOT"
source "$CRUOR_ROOT/profiles/common.env"
source "$CRUOR_ROOT/profiles/${CRUOR_LIBC:-glibc}-${CRUOR_ARCH:-x86_64}.env"

STAMPS="$CRUOR_BUILD_DIR/stamps-stage3-${CRUOR_LIBC}"
mkdir -p "$STAMPS" "$CRUOR_REPO_DIR"

export PATH="/usr/bin"
export PYTHONPATH="$CRUOR_ROOT/pkg"

install_to_chroot() {
    local pkg="$1"
    local pkg_file
    pkg_file="$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d["packages"][sys.argv[2]]["filename"])' "$CRUOR_REPO_DIR/INDEX.json" "$pkg")"
    "$CRUOR_ROOT/cruor" --libc "$CRUOR_LIBC" --arch "$CRUOR_ARCH" pkg install --root / --nodeps --force \
        "$CRUOR_REPO_DIR/$pkg_file" >/dev/null
    ldconfig || true
}

for tool in ninja meson; do
    if [ ! -f "$STAMPS/tool-${tool}.done" ]; then
        echo "[stage3] >>> Building chroot build-tool: $tool"
        "$CRUOR_ROOT/cruor" --libc "$CRUOR_LIBC" --arch "$CRUOR_ARCH" pkg build --no-32bit "$tool"
        install_to_chroot "$tool"
        touch "$STAMPS/tool-${tool}.done"
    fi
done

STAGE3_PACKAGES=(
    ell
    dbus
    iwd
)

for pkg in "${STAGE3_PACKAGES[@]}"; do
    if [ -f "$STAMPS/${pkg}.done" ]; then
        echo "[stage3] Skipping built package: $pkg"
        continue
    fi
    echo "[stage3] >>> Building package: $pkg"
    "$CRUOR_ROOT/cruor" --libc "$CRUOR_LIBC" --arch "$CRUOR_ARCH" pkg build --no-32bit "$pkg"
    case "$pkg" in
        ell|dbus)
            install_to_chroot "$pkg"
            ;;
    esac
    touch "$STAMPS/${pkg}.done"
done

"$CRUOR_ROOT/cruor" --libc "$CRUOR_LIBC" --arch "$CRUOR_ARCH" pkg index "$CRUOR_REPO_DIR"
echo "[stage3] Repository ready at $CRUOR_REPO_DIR ($(ls -1 "$CRUOR_REPO_DIR"/*.cruor.tar.zst | wc -l) packages)"

#!/usr/bin/env bash
set -euo pipefail

if [ ! -d "/cruor/profiles" ]; then
    echo "ERROR: must run inside CruorLinux chroot (/cruor not found)" >&2
    exit 1
fi

CRUOR_ROOT="/cruor"
cd "$CRUOR_ROOT"
source "$CRUOR_ROOT/profiles/common.env"
source "$CRUOR_ROOT/profiles/${CRUOR_LIBC:-glibc}-${CRUOR_ARCH:-x86_64}.env"

STAMPS="$CRUOR_BUILD_DIR/stamps-stage5b-${CRUOR_LIBC}"
mkdir -p "$STAMPS" "$CRUOR_REPO_DIR"

export PATH="/usr/bin"
export PYTHONPATH="$CRUOR_ROOT/pkg"

STAGE5B_PACKAGES=(
    linux
    nvidia-open
    libxcomposite
    libxdamage
    libxtst
    libxscrnsaver
    sqlite
    nspr
    nss
    cups
    at-spi2-core
    gtk3
    eglexternalplatform
    egl-wayland
    egl-gbm
    egl-x11
    vulkan-tools
    nvidia-utils
    ungoogled-chromium
    firefox
    steam
    cruor-aur
    cruor-desktop
)

for pkg in "${STAGE5B_PACKAGES[@]}"; do
    if [ "${CRUOR_LIBC}" != "glibc" ]; then
        case "$pkg" in
            nvidia-utils|ungoogled-chromium|firefox|steam)
                echo "[stage5b] Skipping glibc-only repack for ${CRUOR_LIBC}: $pkg"
                continue
                ;;
        esac
    fi
    if [ "$pkg" = "linux" ] && [ -f "$CRUOR_BUILD_DIR/stamps-stage2-${CRUOR_LIBC}/linux.done" ] && [ -f "$CRUOR_BUILD_DIR/kbuild-${CRUOR_LIBC}/Module.symvers" ]; then
        echo "[stage5b] Reusing Stage 2 kernel & kbuild tree for ${CRUOR_LIBC}"
        touch "$STAMPS/linux.done"
        continue
    fi
    if [ -f "$STAMPS/${pkg}.done" ]; then
        echo "[stage5b] Skipping built package: $pkg"
        continue
    fi
    echo "[stage5b] >>> Building Stage 5b package: $pkg"
    rm -f "$CRUOR_REPO_DIR/${pkg}-"[0-9]* "$CRUOR_REPO_DIR/${pkg}-32bit-"* 2>/dev/null || true
    "$CRUOR_ROOT/cruor" --libc "$CRUOR_LIBC" --arch "$CRUOR_ARCH" pkg build "$pkg"

    pkg_file="$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d["packages"][sys.argv[2]]["filename"])' "$CRUOR_REPO_DIR/INDEX.json" "$pkg")"
    "$CRUOR_ROOT/cruor" --libc "$CRUOR_LIBC" --arch "$CRUOR_ARCH" pkg install --root / --nodeps --force \
        "$CRUOR_REPO_DIR/$pkg_file" >/dev/null

    if [ "${CRUOR_MULTILIB:-no}" = "yes" ]; then
        pkg32_file="$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d["packages"].get(sys.argv[2],{}).get("filename",""))' "$CRUOR_REPO_DIR/INDEX.json" "${pkg}-32bit")"
        if [ -n "$pkg32_file" ]; then
            echo "[stage5b] >>> Installing 32-bit companion: ${pkg}-32bit"
            "$CRUOR_ROOT/cruor" --libc "$CRUOR_LIBC" --arch "$CRUOR_ARCH" pkg install --root / --nodeps --force \
                "$CRUOR_REPO_DIR/$pkg32_file" >/dev/null
        fi
    fi

    ldconfig || true
    touch "$STAMPS/${pkg}.done"
done

"$CRUOR_ROOT/cruor" --libc "$CRUOR_LIBC" --arch "$CRUOR_ARCH" pkg index "$CRUOR_REPO_DIR"
echo "[stage5b] Built and indexed all Stage 5b packages in $CRUOR_REPO_DIR"

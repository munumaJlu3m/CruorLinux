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

STAMPS="$CRUOR_BUILD_DIR/stamps-flatpak-${CRUOR_LIBC}"
mkdir -p "$STAMPS" "$CRUOR_REPO_DIR"

export PATH="/usr/bin"
export PYTHONPATH="$CRUOR_ROOT/pkg"

FLATPAK_PACKAGES=(
    gperf
    python-pyparsing
    bubblewrap
    e2fsprogs
    libgpg-error
    libassuan
    npth
    libksba
    libgcrypt
    gnupg
    gpgme
    libarchive
    fuse3
    libseccomp
    json-glib
    libfyaml
    libxmlb
    appstream
    gdk-pixbuf
    xdg-dbus-proxy
    libostree
    flatpak
)

for pkg in "${FLATPAK_PACKAGES[@]}"; do
    if [ -f "$STAMPS/${pkg}.done" ]; then
        echo "[flatpak] Skipping built package: $pkg"
        continue
    fi
    echo "[flatpak] >>> Building package: $pkg"
    "$CRUOR_ROOT/cruor" --libc "$CRUOR_LIBC" --arch "$CRUOR_ARCH" pkg build --no-32bit "$pkg"
    pkg_file="$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d["packages"][sys.argv[2]]["filename"])' "$CRUOR_REPO_DIR/INDEX.json" "$pkg")"
    "$CRUOR_ROOT/cruor" --libc "$CRUOR_LIBC" --arch "$CRUOR_ARCH" pkg install --root / --nodeps --force \
        "$CRUOR_REPO_DIR/$pkg_file" >/dev/null
    ldconfig || true
    touch "$STAMPS/${pkg}.done"
done

"$CRUOR_ROOT/cruor" --libc "$CRUOR_LIBC" --arch "$CRUOR_ARCH" pkg index "$CRUOR_REPO_DIR"
echo "[flatpak] Built all Flatpak/bubblewrap packages into $CRUOR_REPO_DIR"

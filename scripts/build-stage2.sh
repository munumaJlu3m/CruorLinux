#!/usr/bin/env bash
set -euo pipefail

# Запускается ВНУТРИ чистого Stage 1 chroot:
# 1. Собирает все базовые пакеты и ядро через ./cruor pkg build
# 2. Разворачивает чистый rootfs из .cruor.tar.zst пакетов с полной БД cruor-pkg

if [ ! -d "/cruor/profiles" ]; then
    echo "ERROR: must run inside CruorLinux chroot (/cruor not found)" >&2
    exit 1
fi

CRUOR_ROOT="/cruor"
cd "$CRUOR_ROOT"
source "$CRUOR_ROOT/profiles/common.env"
source "$CRUOR_ROOT/profiles/${CRUOR_LIBC:-glibc}-${CRUOR_ARCH:-x86_64}.env"

STAMPS="$CRUOR_BUILD_DIR/stamps-stage2-${CRUOR_LIBC}"
mkdir -p "$STAMPS" "$CRUOR_REPO_DIR"

export PATH="/usr/bin"
export PYTHONPATH="$CRUOR_ROOT/pkg"

LIBC_PKGS=(glibc)
if [ "$CRUOR_LIBC" = "musl" ]; then
    LIBC_PKGS=(musl argp-standalone musl-fts musl-obstack)
fi

PACKAGES=(
    filesystem
    iana-etc
    tzdata
    wireless-regdb
    linux-headers
    "${LIBC_PKGS[@]}"
    gcc-libs
    zlib-ng
    bzip2
    zstd
    xz
    elfutils
    libxcrypt
    openssl
    ca-certificates
    libcap
    ncurses
    readline
    bash
    coreutils
    grep
    sed
    gawk
    findutils
    diffutils
    tar
    gzip
    file
    procps-ng
    util-linux
    kmod
    eudev
    btrfs-progs
    dosfstools
    exfatprogs
    shadow
    opendoas
    popt
    efivar
    efibootmgr
    runit
    dhcpcd
    iproute2
    libmnl
    libnftnl
    nftables
    openntpd
    wireguard-tools
    curl
    expat
    libffi
    libsodium
    minisign
    python
    cruor-pkg
    limine
    intel-ucode
    amd-ucode
    linux-firmware-net
    linux
)

STAGE2_EXTRA_REPO=(
    xorriso
    busybox
    linux-firmware-amdgpu
    linux-firmware-intel
    linux-firmware-nvidia
    linux-firmware
)

for pkg in "${PACKAGES[@]}"; do
    if [ -f "$STAMPS/${pkg}.done" ]; then
        echo "[stage2] Skipping built package: $pkg"
        continue
    fi
    echo "[stage2] >>> Building package: $pkg"
    "$CRUOR_ROOT/cruor" --libc "$CRUOR_LIBC" --arch "$CRUOR_ARCH" pkg build --no-32bit "$pkg"
    # Нативные базовые библиотеки делаем доступными для последующих рецептов в этом же chroot
    case "$pkg" in
        musl|argp-standalone|musl-fts|musl-obstack|elfutils|eudev|kmod|openssl|zlib-ng|bzip2|zstd|xz|libxcrypt|libcap|util-linux|ncurses|readline|expat|libffi|popt|efivar)
            pkg_file="$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d["packages"][sys.argv[2]]["filename"])' "$CRUOR_REPO_DIR/INDEX.json" "$pkg")"
            "$CRUOR_ROOT/cruor" --libc "$CRUOR_LIBC" --arch "$CRUOR_ARCH" pkg install --root / --nodeps --force \
                "$CRUOR_REPO_DIR/$pkg_file" >/dev/null
            ldconfig || true
            ;;
    esac
    touch "$STAMPS/${pkg}.done"
done

for pkg in "${STAGE2_EXTRA_REPO[@]}"; do
    if [ "$CRUOR_LIBC" != "glibc" ]; then
        continue
    fi
    if [ -f "$STAMPS/${pkg}.done" ]; then
        echo "[stage2] Skipping repo package: $pkg"
        continue
    fi
    echo "[stage2] >>> Building repo/ISO package: $pkg"
    "$CRUOR_ROOT/cruor" --libc "$CRUOR_LIBC" --arch "$CRUOR_ARCH" pkg build --no-32bit "$pkg"
    if [ "$pkg" = "xorriso" ] || [ "$pkg" = "busybox" ]; then
        pkg_file="$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d["packages"][sys.argv[2]]["filename"])' "$CRUOR_REPO_DIR/INDEX.json" "$pkg")"
        "$CRUOR_ROOT/cruor" --libc "$CRUOR_LIBC" --arch "$CRUOR_ARCH" pkg install --root / --nodeps --force \
            "$CRUOR_REPO_DIR/$pkg_file" >/dev/null
    fi
    touch "$STAMPS/${pkg}.done"
done

echo "[stage2] Rebuilding clean target rootfs at $CRUOR_ROOTFS_DIR..."
rm -rf "$CRUOR_ROOTFS_DIR"
mkdir -p "$CRUOR_ROOTFS_DIR"
"$CRUOR_ROOT/cruor" --libc "$CRUOR_LIBC" --arch "$CRUOR_ARCH" pkg install --root "$CRUOR_ROOTFS_DIR" "${PACKAGES[@]}"
"$CRUOR_ROOT/cruor" --libc "$CRUOR_LIBC" --arch "$CRUOR_ARCH" pkg verify --root "$CRUOR_ROOTFS_DIR"

echo "[stage2] Clean rootfs ready at $CRUOR_ROOTFS_DIR!"

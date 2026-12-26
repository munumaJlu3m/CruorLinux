#!/usr/bin/env bash
set -euo pipefail

# Запускается ВНУТРИ чистого Stage 1 chroot:
# Собирает полный Wayland + labwc + XWayland + PipeWire + Mesa + ly стек (Этап 4).

if [ ! -d "/cruor/profiles" ]; then
    echo "ERROR: must run inside CruorLinux chroot (/cruor not found)" >&2
    exit 1
fi

CRUOR_ROOT="/cruor"
cd "$CRUOR_ROOT"
source "$CRUOR_ROOT/profiles/common.env"
source "$CRUOR_ROOT/profiles/${CRUOR_LIBC:-glibc}-${CRUOR_ARCH:-x86_64}.env"

STAMPS="$CRUOR_BUILD_DIR/stamps-stage4-${CRUOR_LIBC}"
mkdir -p "$STAMPS" "$CRUOR_REPO_DIR"

export PATH="/usr/bin"
export PYTHONPATH="$CRUOR_ROOT/pkg"

STAGE4_PACKAGES=(
    # Phase 4A: build tools, PAM, runtime dir, seatd
    cmake
    python-markupsafe
    python-mako
    python-yaml
    python-packaging
    hwdata
    linux-pam
    pam_rundir
    seatd

    # Phase 4B: Core libs, Fonts, Wayland, DRM, Input, X11 base
    pcre2
    libxml2
    glib
    libpng
    freetype
    fontconfig
    dejavu-fonts
    fribidi
    harfbuzz
    pixman
    wayland
    wayland-protocols
    libpciaccess
    libdrm
    mtdev
    libevdev
    libinput
    xkeyboard-config
    xorgproto
    libxau
    libxdmcp
    xcb-proto
    libxcb
    xcb-util
    xcb-util-wm
    xcb-util-errors
    xcb-util-renderutil
    xcb-util-keysyms
    xtrans
    libx11
    libxext
    libxfixes
    libxi
    libxrender
    libxrandr
    libxcursor
    libxxf86vm
    libxshmfence
    libxkbcommon
    libxkbfile
    libfontenc
    libxfont2
    libxcvt
    libice
    libsm
    libxt
    libxmu
    xkbcomp
    xeyes
    libdisplay-info
    libliftoff
    lcms2
    libsfdo
    tllist
    utf8proc
    fcft
    cairo
    pango

    # Phase 4C: GLVND, Vulkan loader, Mesa, XWayland, wlroots, labwc, PipeWire, Net, DM, Apps
    libglvnd
    libepoxy
    vulkan-headers
    vulkan-loader
    glslang
    llvm
    spirv-headers
    spirv-tools
    spirv-llvm-translator
    mesa
    xorg-xwayland
    wlroots
    labwc
    alsa-lib
    lua
    pipewire
    wireplumber
    inih
    basu
    libjpeg-turbo
    wl-clipboard
    grim
    slurp
    brightnessctl
    mako
    swaylock
    xdg-desktop-portal
    xdg-desktop-portal-wlr
    json-c
    libev
    yajl
    xcb-util-image
    xcb-util-cursor
    xcb-util-xrm
    startup-notification
    libxft
    st
    xorg-server
    xf86-input-libinput
    ell
    iwd
    bluez
    foot
    fuzzel
    fastfetch
    cruor-wm
    sway
    dwl
    i3
    ly
    cruor-desktop
)

for pkg in "${STAGE4_PACKAGES[@]}"; do
    if [ -f "$STAMPS/${pkg}.done" ]; then
        echo "[stage4] Skipping built package: $pkg"
        continue
    fi
    echo "[stage4] >>> Building package: $pkg"
    "$CRUOR_ROOT/cruor" --libc "$CRUOR_LIBC" --arch "$CRUOR_ARCH" pkg build --no-32bit "$pkg"
    # Устанавливаем библиотеки и протоколы в chroot /, чтобы следующие рецепты линкуются на них
    case "$pkg" in
        dejavu-fonts|xeyes|labwc|foot|fuzzel|ly|iwd|bluez|wl-clipboard|grim|slurp|brightnessctl|mako|swaylock|xdg-desktop-portal|xdg-desktop-portal-wlr|sway|dwl|st|i3|cruor-desktop)
            ;;
        *)
            pkg_file="$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d["packages"][sys.argv[2]]["filename"])' "$CRUOR_REPO_DIR/INDEX.json" "$pkg")"
            "$CRUOR_ROOT/cruor" --libc "$CRUOR_LIBC" --arch "$CRUOR_ARCH" pkg install --root / --nodeps --force \
                "$CRUOR_REPO_DIR/$pkg_file" >/dev/null
            ldconfig || true
            ;;
    esac
    touch "$STAMPS/${pkg}.done"
done

"$CRUOR_ROOT/cruor" --libc "$CRUOR_LIBC" --arch "$CRUOR_ARCH" pkg index "$CRUOR_REPO_DIR"
echo "[stage4] Desktop repository ready at $CRUOR_REPO_DIR ($(ls -1 "$CRUOR_REPO_DIR"/*.cruor.tar.zst | wc -l) packages)"

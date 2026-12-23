pkgname="steam"
pkgver="1.0.0.87"
pkgrel="2"
pkgdesc="Valve Steam digital distribution client (repacked official deb + Cruor multilib deps)"
pkgtype="repack"
arch="x86_64"
libc_support="glibc"
multilib="no"
depends="glibc glibc-32bit gcc-libs gcc-libs-32bit bash python tar xz xz-32bit bzip2 bzip2-32bit zlib-ng zlib-ng-32bit zstd zstd-32bit curl coreutils expat expat-32bit libffi libffi-32bit libxml2 libxml2-32bit pcre2 pcre2-32bit libpng libpng-32bit ncurses ncurses-32bit libxcrypt libxcrypt-32bit openssl openssl-32bit elfutils elfutils-32bit util-linux util-linux-32bit eudev eudev-32bit pixman pixman-32bit wayland wayland-32bit libpciaccess libpciaccess-32bit libdrm libdrm-32bit libxau libxau-32bit libxdmcp libxdmcp-32bit libxcb libxcb-32bit libx11 libx11-32bit libxext libxext-32bit libxi libxi-32bit libxfixes libxfixes-32bit libxrender libxrender-32bit libxrandr libxrandr-32bit libxcursor libxcursor-32bit libxxf86vm libxxf86vm-32bit libxshmfence libxshmfence-32bit libxkbcommon libxkbcommon-32bit libglvnd libglvnd-32bit mesa mesa-32bit vulkan-loader vulkan-loader-32bit alsa-lib alsa-lib-32bit pipewire pipewire-32bit dbus dbus-32bit freetype freetype-32bit fontconfig fontconfig-32bit nspr nss"

source="https://repo.steampowered.com/steam/archive/stable/steam_latest.deb"
sha256="765aba9a0ed339a50226ceb614fcc9879a991ba184098bc8de920efb12c714a4"

package() {
    rm -rf extract
    mkdir -p extract
    (
        cd extract
        ar x "$CRUOR_SRC_DIR/steam_latest.deb"
        tar --no-same-owner -xf data.tar.* -C "$PKGDIR"
    )
    rm -rf extract "$PKGDIR/etc/apt" "$PKGDIR/usr/share/keyrings"

    if [ -d "$PKGDIR/lib/udev/rules.d" ]; then
        install -d "$PKGDIR/usr/lib/udev/rules.d"
        mv "$PKGDIR/lib/udev/rules.d/"* "$PKGDIR/usr/lib/udev/rules.d/"
        rm -rf "$PKGDIR/lib"
    fi

    # Provide non-X11-only desktop entry fallback and safe PATH wrapper
    if [ -f "$PKGDIR/usr/lib/steam/bin_steam.sh" ]; then
        ln -sfn ../lib/steam/bin_steam.sh "$PKGDIR/usr/bin/steam"
    fi
}

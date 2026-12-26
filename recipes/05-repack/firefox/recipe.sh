pkgname="firefox"
pkgver="162.0.2"
pkgrel="1"
pkgdesc="Mozilla Firefox web browser (repacked official Linux x64 release)"
pkgtype="repack"
arch="x86_64"
libc_support="glibc"
multilib="no"
depends="glibc gcc-libs gtk3 glib nspr nss dbus cairo pango freetype fontconfig gdk-pixbuf alsa-lib libx11 libxext libxfixes libxi libxrandr libxcursor libxdamage libxcomposite dejavu-fonts"

source="firefox-${pkgver}.tar.xz::https://download-installer.cdn.mozilla.net/pub/firefox/releases/${pkgver}/linux-x86_64/en-US/firefox-${pkgver}.tar.xz"
sha256="3d49013a713e8b3d17782bfc691fc1990f8a29b95c6548b6916b9c7a15106a31"

package() {
    install -d "$PKGDIR/usr/lib/firefox" "$PKGDIR/usr/bin" \
        "$PKGDIR/usr/share/applications" "$PKGDIR/usr/share/icons/hicolor/128x128/apps"

    cp -a ./* "$PKGDIR/usr/lib/firefox/"
    chmod 0755 "$PKGDIR/usr/lib/firefox/firefox" "$PKGDIR/usr/lib/firefox/firefox-bin"
    if [ -f "$PKGDIR/usr/lib/firefox/browser/chrome/icons/default/default128.png" ]; then
        install -m644 "$PKGDIR/usr/lib/firefox/browser/chrome/icons/default/default128.png" \
            "$PKGDIR/usr/share/icons/hicolor/128x128/apps/firefox.png"
    fi

    cat > "$PKGDIR/usr/bin/firefox" <<'EOF'
#!/bin/sh
if [ -n "${WAYLAND_DISPLAY:-}" ] && [ -z "${MOZ_ENABLE_WAYLAND:-}" ]; then
    export MOZ_ENABLE_WAYLAND=1
fi
exec /usr/lib/firefox/firefox "$@"
EOF
    chmod 0755 "$PKGDIR/usr/bin/firefox"

    cat > "$PKGDIR/usr/share/applications/firefox.desktop" <<'EOF'
[Desktop Entry]
Version=1.0
Name=Firefox
GenericName=Web Browser
Comment=Browse the Web
Exec=/usr/bin/firefox %u
Terminal=false
Type=Application
Icon=firefox
Categories=Network;WebBrowser;
MimeType=text/html;text/xml;application/xhtml+xml;x-scheme-handler/http;x-scheme-handler/https;
EOF
}

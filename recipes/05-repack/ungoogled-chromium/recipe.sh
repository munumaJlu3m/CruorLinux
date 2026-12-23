pkgname="ungoogled-chromium"
pkgver="159.0.8154.112"
pkgrel="1"
pkgdesc="Ungoogled Chromium web browser (repacked official portable Linux build)"
pkgtype="repack"
arch="x86_64"
libc_support="glibc"
multilib="no"
depends="glibc gcc-libs glib nspr nss at-spi2-core dbus cups expat libxcb libxkbcommon alsa-lib mesa libx11 libxext cairo pango eudev libxcomposite libxdamage libxfixes libxrandr dejavu-fonts"

source="ungoogled-chromium-${pkgver}-${pkgrel}-x86_64.tar.xz::https://github.com/ungoogled-software/ungoogled-chromium-portablelinux/releases/download/${pkgver}-${pkgrel}/ungoogled-chromium-${pkgver}-${pkgrel}-x86_64_linux.tar.xz"
sha256="d80a20197637712e6d93d28803e7dc24fff72e567571284d6c6c5a5f3bceff1c"

package() {
    install -d "$PKGDIR/usr/lib/ungoogled-chromium" "$PKGDIR/usr/bin" \
        "$PKGDIR/usr/share/applications" "$PKGDIR/usr/share/icons/hicolor/48x48/apps"

    cp -a ./* "$PKGDIR/usr/lib/ungoogled-chromium/"
    for exe in chrome chrome_crashpad_handler chrome_sandbox chrome-wrapper chromedriver; do
        [ -e "$PKGDIR/usr/lib/ungoogled-chromium/$exe" ] && chmod 0755 "$PKGDIR/usr/lib/ungoogled-chromium/$exe"
    done
    if [ -f "$PKGDIR/usr/lib/ungoogled-chromium/product_logo_48.png" ]; then
        install -m644 "$PKGDIR/usr/lib/ungoogled-chromium/product_logo_48.png" \
            "$PKGDIR/usr/share/icons/hicolor/48x48/apps/ungoogled-chromium.png"
    fi

    cat > "$PKGDIR/usr/bin/ungoogled-chromium" <<'EOF'
#!/bin/sh
exec /usr/lib/ungoogled-chromium/chrome --ozone-platform-hint=auto "$@"
EOF
    chmod 0755 "$PKGDIR/usr/bin/ungoogled-chromium"
    ln -sfn ungoogled-chromium "$PKGDIR/usr/bin/chromium"

    cat > "$PKGDIR/usr/share/applications/ungoogled-chromium.desktop" <<'EOF'
[Desktop Entry]
Version=1.0
Name=Ungoogled Chromium
GenericName=Web Browser
Comment=Chromium without Google integration
Exec=/usr/bin/ungoogled-chromium %U
Terminal=false
Type=Application
Icon=ungoogled-chromium
Categories=Network;WebBrowser;
MimeType=text/html;text/xml;application/xhtml+xml;x-scheme-handler/http;x-scheme-handler/https;
EOF
}

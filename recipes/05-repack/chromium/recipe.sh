pkgname="chromium"
pkgver="1780194"
pkgrel="1"
pkgdesc="Chromium web browser (repacked official Linux x64 snapshot)"
pkgtype="repack"
arch="x86_64"
libc_support="glibc"
multilib="no"
depends="glibc gcc-libs glib nspr nss at-spi2-core dbus cups expat libxcb libxkbcommon alsa-lib mesa libx11 libxext cairo pango eudev libxcomposite libxdamage libxfixes libxrandr dejavu-fonts"

source="chromium-${pkgver}-linux-x64.zip::https://commondatastorage.googleapis.com/chromium-browser-snapshots/Linux_x64/${pkgver}/chrome-linux.zip"
sha256="667d699411ee9c3cccc09dc38c8c417453802fbd076b1de904336840011ae277"

package() {
    install -d "$PKGDIR/usr/lib/chromium" "$PKGDIR/usr/bin" \
        "$PKGDIR/usr/share/applications" "$PKGDIR/usr/share/icons/hicolor/48x48/apps"

    cp -a ./* "$PKGDIR/usr/lib/chromium/"
    chmod 0755 "$PKGDIR/usr/lib/chromium/chrome" \
        "$PKGDIR/usr/lib/chromium/chrome_crashpad_handler" \
        "$PKGDIR/usr/lib/chromium/chrome_sandbox" \
        "$PKGDIR/usr/lib/chromium/chrome-wrapper"
    install -m644 "$PKGDIR/usr/lib/chromium/product_logo_48.png" \
        "$PKGDIR/usr/share/icons/hicolor/48x48/apps/chromium.png"

    cat > "$PKGDIR/usr/bin/chromium" <<'EOF'
#!/bin/sh
exec /usr/lib/chromium/chrome --ozone-platform-hint=auto "$@"
EOF
    chmod 0755 "$PKGDIR/usr/bin/chromium"

    cat > "$PKGDIR/usr/share/applications/chromium.desktop" <<'EOF'
[Desktop Entry]
Version=1.0
Name=Chromium
GenericName=Web Browser
Comment=Browse the Web
Exec=/usr/bin/chromium %U
Terminal=false
Type=Application
Icon=chromium
Categories=Network;WebBrowser;
MimeType=text/html;text/xml;application/xhtml+xml;x-scheme-handler/http;x-scheme-handler/https;
EOF
}

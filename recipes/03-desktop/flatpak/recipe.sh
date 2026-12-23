pkgname="flatpak"
pkgver="1.18.6"
pkgrel="1"
pkgdesc="Linux application sandboxing and distribution framework (user-mode, Flathub ready)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc bubblewrap xdg-dbus-proxy libarchive glib curl libxml2 zstd fuse3 libostree json-glib appstream gdk-pixbuf libseccomp gpgme libxau wayland"
depends_musl="musl bubblewrap xdg-dbus-proxy libarchive glib curl libxml2 zstd fuse3 libostree json-glib appstream gdk-pixbuf libseccomp gpgme libxau wayland"
makedepends="meson ninja python-packaging python-pyparsing wayland-protocols"
triggers="ldconfig"

source="https://github.com/flatpak/flatpak/releases/download/${pkgver}/flatpak-${pkgver}.tar.xz"
sha256="a822afacfc3a36196dbf7fa567f8d366114779564146903fceef0805b5147a14"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --sysconfdir=/etc \
        --localstatedir=/var \
        --buildtype=release \
        -Dsystem_helper=disabled \
        -Dsystemd=disabled \
        -Ddconf=disabled \
        -Dmalcontent=disabled \
        -Dman=disabled \
        -Ddocbook_docs=disabled \
        -Dgtkdoc=disabled \
        -Dgir=disabled \
        -Dtests=false \
        -Dauto_sideloading=false \
        -Dgdm_env_file=false \
        -Dsystem_bubblewrap=/usr/bin/bwrap \
        -Dsystem_dbus_proxy=/usr/bin/xdg-dbus-proxy \
        -Dsystem_fusermount=/usr/bin/fusermount3
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
    rm -rf "$PKGDIR/usr/lib/systemd" "$PKGDIR/usr/share/doc"
}

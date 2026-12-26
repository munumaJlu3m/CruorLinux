pkgname="gtk3"
pkgver="3.24.43"
pkgrel="2"
pkgdesc="Multi-platform toolkit for creating graphical user interfaces (GTK+ 3)"
pkgtype="source"
arch="x86_64"
libc_support="glibc"
multilib="no"
depends="glibc glib pango cairo gdk-pixbuf at-spi2-core libepoxy fontconfig freetype fribidi harfbuzz wayland libxkbcommon libx11 libxext libxfixes libxi libxrandr libxcursor libxdamage libxcomposite cups"
makedepends="meson ninja pkgconf wayland-protocols"
triggers="ldconfig"

source="https://download.gnome.org/sources/gtk+/3.24/gtk+-${pkgver}.tar.xz"
sha256="7e04f0648515034b806b74ae5d774d87cffb1a2a96c468cb5be476d51bf2f3c7"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Dx11_backend=true \
        -Dwayland_backend=true \
        -Dbroadway_backend=false \
        -Dintrospection=false \
        -Ddemos=false \
        -Dexamples=false \
        -Dtests=false \
        -Dman=false \
        -Dgtk_doc=false
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
    rm -rf "$PKGDIR/usr/share/locale"
    if [ -x /usr/bin/glib-compile-schemas ] && [ -d "$PKGDIR/usr/share/glib-2.0/schemas" ]; then
        /usr/bin/glib-compile-schemas "$PKGDIR/usr/share/glib-2.0/schemas"
    fi
    if [ -x /usr/bin/gio-querymodules ] && [ -d "$PKGDIR/usr/lib/gtk-3.0/3.0.0/immodules" ]; then
        /usr/bin/gio-querymodules "$PKGDIR/usr/lib/gtk-3.0/3.0.0/immodules"
    fi
}

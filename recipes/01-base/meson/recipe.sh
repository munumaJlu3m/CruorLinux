pkgname="meson"
pkgver="1.13.0"
pkgrel="1"
pkgdesc="Open source build system meant to be both extremely fast and user friendly"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="python ninja"
depends_musl="python ninja"

source="https://github.com/mesonbuild/meson/releases/download/${pkgver}/meson-${pkgver}.tar.gz"
sha256="9c689a80a73bd51d98868f463f3554a64e4def838a609c2bfd223f048b0c2d02"

package() {
    local pyver
    pyver="$(python3 -c 'import sys; print(f"{sys.version_info.major}.{sys.version_info.minor}")')"
    install -d "$PKGDIR/usr/lib/python${pyver}/site-packages" "$PKGDIR/usr/bin"
    cp -a mesonbuild "$PKGDIR/usr/lib/python${pyver}/site-packages/"
    python3 -m compileall -f -q -s "$PKGDIR" --invalidation-mode=checked-hash "$PKGDIR/usr/lib/python${pyver}/site-packages/mesonbuild"
    install -Dm755 meson.py "$PKGDIR/usr/bin/meson"
}

pkgname="python-pyparsing"
pkgver="3.3.4"
pkgrel="1"
pkgdesc="Python parsing module (build dependency for Flatpak)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="python"
depends_musl="python"

source="https://files.pythonhosted.org/packages/c7/e0/19c8f1e51bdf2c0d288cf7a626aaec489fe1f523510b9a2844bbbc36b74e/pyparsing-${pkgver}.tar.gz"
sha256="dc235457bb2f8ec8dd7c902195634c4287a65c7a8cd616570a530538299fc260"

package() {
    local pyver
    pyver="$(python3 -c 'import sys; print(f"{sys.version_info.major}.{sys.version_info.minor}")')"
    install -d "$PKGDIR/usr/lib/python${pyver}/site-packages"
    cp -a pyparsing "$PKGDIR/usr/lib/python${pyver}/site-packages/"
    python3 -m compileall -q --invalidation-mode=checked-hash "$PKGDIR/usr/lib/python${pyver}/site-packages/pyparsing"
}

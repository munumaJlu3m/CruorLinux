pkgname="python-packaging"
pkgver="26.4"
pkgrel="1"
pkgdesc="Core utilities for Python packages (version parsing required by Mesa)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="python"
depends_musl="python"

source="https://files.pythonhosted.org/packages/source/p/packaging/packaging-${pkgver}.tar.gz"
sha256="c4b671c41ddb9bf26e543c37723610d28fb6bf7affc4da17cf048d419d2c062a"

package() {
    local pyver sp
    pyver="$(python3 -c 'import sys; print(f"{sys.version_info.major}.{sys.version_info.minor}")')"
    sp="$PKGDIR/usr/lib/python${pyver}/site-packages"
    install -d "$sp"
    cp -a src/packaging "$sp/"
    python3 -m compileall -f -q -s "$PKGDIR" --invalidation-mode=checked-hash "$sp/packaging"
}

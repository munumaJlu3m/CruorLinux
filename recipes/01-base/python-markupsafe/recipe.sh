pkgname="python-markupsafe"
pkgver="3.0.4"
pkgrel="1"
pkgdesc="Safely add untrusted strings to HTML/XML markup (Python library)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="python"
depends_musl="python"

source="https://files.pythonhosted.org/packages/source/M/MarkupSafe/markupsafe-${pkgver}.tar.gz"
sha256="2e9ad7dd851bf45fab9f75cbff4cb493fee9979e8d8c7c9c3ee119022518edd6"

package() {
    local pyver sp
    pyver="$(python3 -c 'import sys; print(f"{sys.version_info.major}.{sys.version_info.minor}")')"
    sp="$PKGDIR/usr/lib/python${pyver}/site-packages"
    install -d "$sp"
    cp -a src/markupsafe "$sp/"
    python3 -m compileall -f -q -s "$PKGDIR" --invalidation-mode=checked-hash "$sp/markupsafe"
}

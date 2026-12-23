pkgname="python-mako"
pkgver="1.4.3"
pkgrel="1"
pkgdesc="Super-fast templating language for Python (required by Mesa)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="python python-markupsafe"
depends_musl="python python-markupsafe"

source="https://files.pythonhosted.org/packages/source/M/Mako/mako-${pkgver}.tar.gz"
sha256="cd6537fe88d5fec315c55c2f8529bc4ce7a9a352ad7db3eeaa6a66e2dd4ec37a"

package() {
    local pyver sp
    pyver="$(python3 -c 'import sys; print(f"{sys.version_info.major}.{sys.version_info.minor}")')"
    sp="$PKGDIR/usr/lib/python${pyver}/site-packages"
    install -d "$sp"
    cp -a mako "$sp/"
    python3 -m compileall -f -q -s "$PKGDIR" --invalidation-mode=checked-hash "$sp/mako"
}

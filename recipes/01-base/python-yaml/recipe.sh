pkgname="python-yaml"
pkgver="6.0.5"
pkgrel="1"
pkgdesc="YAML parser and emitter for Python (required by Mesa)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="python"
depends_musl="python"

source="https://files.pythonhosted.org/packages/source/P/PyYAML/pyyaml-${pkgver}.tar.gz"
sha256="0a4ff1cc504d5eb9d6b29df2b701379809d9a98a6d30c09a0ae135feb9b3b5f4"

package() {
    local pyver sp
    pyver="$(python3 -c 'import sys; print(f"{sys.version_info.major}.{sys.version_info.minor}")')"
    sp="$PKGDIR/usr/lib/python${pyver}/site-packages"
    install -d "$sp"
    cp -a lib/yaml "$sp/"
    python3 -m compileall -f -q -s "$PKGDIR" --invalidation-mode=checked-hash "$sp/yaml"
}

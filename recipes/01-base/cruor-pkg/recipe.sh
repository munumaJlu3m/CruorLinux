pkgname="cruor-pkg"
pkgver="0.3.0"
pkgrel="6"
pkgdesc="CruorLinux native package manager"
pkgtype="repack"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="python zstd tar"
depends_musl="python zstd tar"

source=""
sha256=""

package() {
    install -d "$PKGDIR/usr/lib/cruor-pkg" "$PKGDIR/usr/bin"
    cp -a "$CRUOR_ROOT/pkg/cruor_pkg" "$PKGDIR/usr/lib/cruor-pkg/"
    find "$PKGDIR" -type d -name '__pycache__' -exec rm -rf {} +
    python3 -m compileall -f -q -s "$PKGDIR" --invalidation-mode=checked-hash "$PKGDIR/usr/lib/cruor-pkg"
    cat > "$PKGDIR/usr/bin/cruor-pkg" <<'EOF'
#!/bin/sh
export PYTHONPATH="/usr/lib/cruor-pkg${PYTHONPATH:+:$PYTHONPATH}"
exec /usr/bin/python3 -m cruor_pkg.cli pkg "$@"
EOF
    chmod 0755 "$PKGDIR/usr/bin/cruor-pkg"
}

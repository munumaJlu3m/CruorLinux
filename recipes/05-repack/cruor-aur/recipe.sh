pkgname="cruor-aur"
pkgver="0.1.0"
pkgrel="3"
pkgdesc="Arch Linux / AUR integration layer via bubblewrap"
pkgtype="repack"
arch="x86_64"
libc_support="glibc"
multilib="no"
depends="python bubblewrap curl tar zstd"

source="cruor-aur"
sha256="70ab99fc6ad129f1c9bdb532dbc0c7facdf84dd2a3ea195fe250522468f53cce"

package() {
    install -Dm755 "$RECIPE_DIR/cruor-aur" "$PKGDIR/usr/bin/cruor-aur"
    install -d "$PKGDIR/var/lib/cruor-arch"
}

pkgname="wireless-regdb"
pkgver="2026.09.03"
pkgrel="1"
pkgdesc="Central regulatory domain database for Wi-Fi adapters"
pkgtype="repack"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends=""
depends_musl=""

source="https://mirrors.edge.kernel.org/pub/software/network/wireless-regdb/wireless-regdb-${pkgver}.tar.xz"
sha256="b22e0901227b820cd1c280abe681a15b773a5103a5e10dc442e94ebb34cbf58d"

package() {
    install -Dm644 regulatory.db "$PKGDIR/usr/lib/firmware/regulatory.db"
    install -Dm644 regulatory.db.p7s "$PKGDIR/usr/lib/firmware/regulatory.db.p7s"
    install -Dm644 LICENSE "$PKGDIR/usr/share/licenses/$pkgname/LICENSE"
}

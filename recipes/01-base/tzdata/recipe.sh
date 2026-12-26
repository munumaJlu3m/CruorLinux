pkgname="tzdata"
pkgver="2026f"
pkgrel="1"
pkgdesc="Time zone and daylight saving time database"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends=""
depends_musl=""

source="https://data.iana.org/time-zones/releases/tzdata${pkgver}.tar.gz"
sha256="01b4a91cec5167ed48c11e8ab78f2048cead78ce94b0cafcad0ae8c5a3044d3d"

package() {
    local zone_files=(africa antarctica asia australasia europe northamerica southamerica etcetera factory backward)
    install -d "$PKGDIR/usr/share/zoneinfo" "$PKGDIR/usr/share/licenses/$pkgname"
    zic -b fat -d "$PKGDIR/usr/share/zoneinfo" "${zone_files[@]}"
    zic -b fat -d "$PKGDIR/usr/share/zoneinfo/posix" "${zone_files[@]}"
    zic -b fat -L leapseconds -d "$PKGDIR/usr/share/zoneinfo/right" "${zone_files[@]}"
    zic -b fat -d "$PKGDIR/usr/share/zoneinfo" -p America/New_York
    install -m 644 iso3166.tab zone.tab zone1970.tab zonenow.tab leap-seconds.list "$PKGDIR/usr/share/zoneinfo/"
    install -m 644 LICENSE "$PKGDIR/usr/share/licenses/$pkgname/LICENSE"
}

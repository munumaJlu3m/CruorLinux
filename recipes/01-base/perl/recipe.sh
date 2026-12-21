pkgname="perl"
pkgver="5.44.0"
pkgrel="1"
pkgdesc="Practical Extraction and Report Language (build dep for OpenSSL/base)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"

source="https://www.cpan.org/src/5.0/perl-${pkgver}.tar.xz"
sha256="SKIP"

build() {
    sh Configure -des \
        -Dprefix=/usr \
        -Dvendorprefix=/usr \
        -Dprivlib=/usr/lib/perl5/core_perl \
        -Darchlib=/usr/lib/perl5/core_perl \
        -Dsitelib=/usr/lib/perl5/site_perl \
        -Dsitearch=/usr/lib/perl5/site_perl \
        -Dvendorlib=/usr/lib/perl5/vendor_perl \
        -Dvendorarch=/usr/lib/perl5/vendor_perl \
        -Duseshrplib \
        -Dusethreads
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}

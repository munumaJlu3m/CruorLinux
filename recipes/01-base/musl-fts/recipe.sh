pkgname="musl-fts"
pkgver="1.2.7"
pkgrel="1"
pkgdesc="BSD fts(3) implementation for musl"
pkgtype="source"
arch="x86_64"
libc_support="musl"
multilib="no"
depends_musl="musl"
triggers="ldconfig"

source="musl-fts-${pkgver}.tar.gz::https://github.com/void-linux/musl-fts/archive/refs/tags/v${pkgver}.tar.gz"
sha256="49ae567a96dbab22823d045ffebe0d6b14b9b799925e9ca9274d47d26ff482a6"

build() {
    cat > config.h <<'EOF'
#define HAVE_ASSERT_H 1
#define HAVE_DIRENT_H 1
#define HAVE_DIRFD 1
#define HAVE_ERRNO_H 1
#define HAVE_FCNTL_H 1
#define HAVE_STDLIB_H 1
#define HAVE_STRING_H 1
#define HAVE_SYS_PARAM_H 1
#define HAVE_SYS_STAT_H 1
#define HAVE_UNISTD_H 1
#define HAVE_DECL_MAX 1
#define HAVE_DECL_UINTMAX_MAX 1
EOF
    "${CC:-gcc}" ${CFLAGS:- -O2 -pipe} -fPIC -DHAVE_CONFIG_H -I. -c fts.c -o fts.o
    "${AR:-ar}" rcs libfts.a fts.o
    "${CC:-gcc}" -shared -Wl,-soname,libfts.so.0 ${LDFLAGS:-} -o libfts.so.0 fts.o
}

package() {
    install -d "$PKGDIR/usr/lib/pkgconfig" "$PKGDIR/usr/include"
    install -m755 libfts.so.0 "$PKGDIR/usr/lib/libfts.so.0"
    ln -sfn libfts.so.0 "$PKGDIR/usr/lib/libfts.so"
    install -m644 libfts.a "$PKGDIR/usr/lib/libfts.a"
    install -m644 fts.h "$PKGDIR/usr/include/fts.h"
    cat > "$PKGDIR/usr/lib/pkgconfig/musl-fts.pc" <<EOF
prefix=/usr
exec_prefix=\${prefix}
libdir=\${exec_prefix}/lib
includedir=\${prefix}/include

Name: musl-fts
Description: Implementation of fts(3) functions for musl libc
Version: ${pkgver}
Libs: -L\${libdir} -lfts
Cflags: -I\${includedir}
EOF
}

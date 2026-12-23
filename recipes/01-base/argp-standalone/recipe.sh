pkgname="argp-standalone"
pkgver="1.4.1"
pkgrel="1"
pkgdesc="Standalone hierarchical argument parsing library for musl"
pkgtype="source"
arch="x86_64"
libc_support="musl"
multilib="no"
depends_musl="musl"
triggers="ldconfig"

source="argp-standalone-${pkgver}.tar.gz::https://github.com/ericonr/argp-standalone/archive/refs/tags/${pkgver}.tar.gz"
sha256="879d76374424dce051b812f16f43c6d16de8dbaddd76002f83fd1b6e57d39e0b"

build() {
    cat > config.h <<'EOF'
#define _GNU_SOURCE 1
#define HAVE_ALLOCA_H 1
#define HAVE_ASPRINTF 1
#define HAVE_DECL_PROGRAM_INVOCATION_NAME 1
#define HAVE_DECL_PROGRAM_INVOCATION_SHORT_NAME 1
#define HAVE_FLOCKFILE 1
#define HAVE_LIMITS_H 1
#define HAVE_MALLOC_H 1
#define HAVE_MEMPCPY 1
#define HAVE_PUTC_UNLOCKED 1
#define HAVE_STRCHRNUL 1
#define HAVE_STRDUP 1
#define HAVE_STRERROR 1
#define HAVE_STRNDUP 1
#define HAVE_UNISTD_H 1
EOF
    local srcs="argp-ba.c argp-eexst.c argp-fmtstream.c argp-help.c argp-parse.c argp-pv.c argp-pvh.c"
    for f in $srcs; do
        "${CC:-gcc}" ${CFLAGS:- -O2 -pipe} -fPIC -DHAVE_CONFIG_H -D_GNU_SOURCE -I. -c "$f" -o "${f%.c}.o"
    done
    local objs="argp-ba.o argp-eexst.o argp-fmtstream.o argp-help.o argp-parse.o argp-pv.o argp-pvh.o"
    "${AR:-ar}" rcs libargp.a $objs
    "${CC:-gcc}" -shared -Wl,-soname,libargp.so.0 ${LDFLAGS:-} -o libargp.so.0 $objs
}

package() {
    install -d "$PKGDIR/usr/lib" "$PKGDIR/usr/include"
    install -m755 libargp.so.0 "$PKGDIR/usr/lib/libargp.so.0"
    ln -sfn libargp.so.0 "$PKGDIR/usr/lib/libargp.so"
    install -m644 libargp.a "$PKGDIR/usr/lib/libargp.a"
    install -m644 argp.h "$PKGDIR/usr/include/argp.h"
}

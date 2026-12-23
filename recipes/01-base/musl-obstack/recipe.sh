pkgname="musl-obstack"
pkgver="1.2.3"
pkgrel="1"
pkgdesc="GNU obstack implementation for musl"
pkgtype="source"
arch="x86_64"
libc_support="musl"
multilib="no"
depends_musl="musl"
triggers="ldconfig"

source="musl-obstack-${pkgver}.tar.gz::https://github.com/void-linux/musl-obstack/archive/refs/tags/v${pkgver}.tar.gz"
sha256="9ffb3479b15df0170eba4480e51723c3961dbe0b461ec289744622db03a69395"

build() {
    cat > config.h <<'EOF'
#define HAVE_INTTYPES_H 1
#define HAVE_STDDEF_H 1
#define HAVE_STDINT_H 1
#define HAVE_STDIO_H 1
EOF
    "${CC:-gcc}" ${CFLAGS:- -O2 -pipe} -fPIC -DHAVE_CONFIG_H -I. -c obstack.c -o obstack.o
    "${CC:-gcc}" ${CFLAGS:- -O2 -pipe} -fPIC -DHAVE_CONFIG_H -I. -c obstack_printf.c -o obstack_printf.o
    "${AR:-ar}" rcs libobstack.a obstack.o obstack_printf.o
    "${CC:-gcc}" -shared -Wl,-soname,libobstack.so.1 ${LDFLAGS:-} -o libobstack.so.1 obstack.o obstack_printf.o
}

package() {
    install -d "$PKGDIR/usr/lib/pkgconfig" "$PKGDIR/usr/include"
    install -m755 libobstack.so.1 "$PKGDIR/usr/lib/libobstack.so.1"
    ln -sfn libobstack.so.1 "$PKGDIR/usr/lib/libobstack.so"
    install -m644 libobstack.a "$PKGDIR/usr/lib/libobstack.a"
    install -m644 obstack.h "$PKGDIR/usr/include/obstack.h"
    cat > "$PKGDIR/usr/lib/pkgconfig/musl-obstack.pc" <<EOF
prefix=/usr
exec_prefix=\${prefix}
libdir=\${exec_prefix}/lib
includedir=\${prefix}/include

Name: musl-obstack
Description: Implementation of obstack functions for musl libc
Version: ${pkgver}
Libs: -L\${libdir} -lobstack
Cflags: -I\${includedir}
EOF
}

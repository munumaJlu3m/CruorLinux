pkgname="libfyaml"
pkgver="1.0.0-rc2"
pkgrel="2"
pkgdesc="Fully feature complete YAML parser and emitter in C"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"
triggers="ldconfig"

source="https://github.com/pantoniou/libfyaml/releases/download/v${pkgver}/libfyaml-${pkgver}.tar.gz"
sha256="8a88775eef05eaeea865f80b4a2fd5703bfa87ae46a3cc4654fe7095c5a1f6b3"

build() {
    CFLAGS="${CFLAGS:--O2 -pipe} -D_POSIX_C_SOURCE=200809L" ./configure --prefix=/usr --disable-static --disable-network
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
    sed -i 's/Version: .*/Version: 1.0.0/' "$PKGDIR/usr/lib/pkgconfig/libfyaml.pc"
    rm -rf "$PKGDIR/usr/share/man" "$PKGDIR/usr/share/doc"
}

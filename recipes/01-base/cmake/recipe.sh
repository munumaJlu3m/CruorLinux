pkgname="cmake"
pkgver="4.5.1"
pkgrel="1"
pkgdesc="Cross-platform open-source build system generator"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc gcc-libs openssl"
depends_musl="musl gcc-libs openssl"

source="https://github.com/Kitware/CMake/releases/download/v${pkgver}/cmake-${pkgver}.tar.gz"
sha256="a79bf33cbe05686fdf79c2bbbcfe5e8e62ad16d3d540fa737cbedfeed41fb69e"

build() {
    ./bootstrap \
        --prefix=/usr \
        --mandir=/share/man \
        --docdir=/share/doc/cmake \
        --parallel="$BUILD_JOBS" \
        -- -DCMAKE_USE_OPENSSL=ON
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
    rm -rf "$PKGDIR/usr/share/doc" "$PKGDIR/usr/share/man"
}

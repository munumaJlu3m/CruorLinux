pkgname="pam_rundir"
pkgver="1.0.0"
pkgrel="1"
pkgdesc="PAM module to create and manage XDG_RUNTIME_DIR without elogind/systemd"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc linux-pam"
depends_musl="musl linux-pam"

source="pam_rundir-43e71edf8474.tar.gz::https://github.com/jjk-jacky/pam_rundir/archive/43e71edf8474b28e5006b615e2f6740b66d78443.tar.gz"
sha256="24266ed707aa0b99ff4fdc5bb28f8dad1dd910920f34718797a07e05536042c1"

build() {
    ./configure \
        --prefix=/usr \
        --securedir=/usr/lib/security \
        --with-parentdir=/run/user
    make pam_rundir.so CC="${CC:-gcc}"
}

package() {
    install -Dm755 pam_rundir.so "$PKGDIR/usr/lib/security/pam_rundir.so"
}

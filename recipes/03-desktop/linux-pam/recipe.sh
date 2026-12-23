pkgname="linux-pam"
pkgver="1.7.3"
pkgrel="1"
pkgdesc="Pluggable Authentication Modules for Linux"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc libxcrypt"
depends_musl="musl libxcrypt"
triggers="ldconfig"

source="https://github.com/linux-pam/linux-pam/releases/download/v${pkgver}/Linux-PAM-${pkgver}.tar.xz"
sha256="2ce4765fd49df6693771ef2941f81e33d8ee14b94a81a5c7b369aa3b137b85a5"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --sysconfdir=/etc \
        --localstatedir=/var \
        --buildtype=release \
        -Dsecuredir=/usr/lib/security \
        -Ddocs=disabled \
        -Dexamples=false \
        -Dlogind=disabled \
        -Delogind=disabled \
        -Dselinux=disabled \
        -Daudit=disabled \
        -Deconf=disabled \
        -Dpwaccess=disabled \
        -Dnis=disabled \
        -Dpam_userdb=disabled \
        -Di18n=disabled
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
    chmod 4755 "$PKGDIR/usr/sbin/unix_chkpwd" 2>/dev/null || chmod 4755 "$PKGDIR/usr/bin/unix_chkpwd" 2>/dev/null || true
    if [ -d "$PKGDIR/usr/sbin" ]; then
        install -d "$PKGDIR/usr/bin"
        mv "$PKGDIR/usr/sbin"/* "$PKGDIR/usr/bin/" 2>/dev/null || true
        rmdir "$PKGDIR/usr/sbin" 2>/dev/null || true
    fi

    install -d "$PKGDIR/etc/pam.d"
    cat > "$PKGDIR/etc/pam.d/system-auth" <<'EOF'
#%PAM-1.0
auth      required  pam_unix.so nullok
account   required  pam_unix.so
password  required  pam_unix.so sha512 shadow nullok
session   required  pam_limits.so
session   required  pam_env.so
session   required  pam_unix.so
-session  optional  pam_rundir.so
EOF
    cat > "$PKGDIR/etc/pam.d/login" <<'EOF'
#%PAM-1.0
auth      include   system-auth
account   include   system-auth
password  include   system-auth
session   include   system-auth
EOF
    cat > "$PKGDIR/etc/pam.d/other" <<'EOF'
#%PAM-1.0
auth      required  pam_warn.so
auth      required  pam_deny.so
account   required  pam_warn.so
account   required  pam_deny.so
password  required  pam_warn.so
password  required  pam_deny.so
session   required  pam_warn.so
session   required  pam_deny.so
EOF
}

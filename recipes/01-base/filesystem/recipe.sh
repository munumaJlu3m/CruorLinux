pkgname="filesystem"
pkgver="0.1"
pkgrel="1"
pkgdesc="CruorLinux base FHS directory layout, usrmerge symlinks, and core /etc files"
pkgtype="repack"
arch="x86_64"
libc_support="glibc musl"
multilib="no"

source=""
sha256=""

package() {
    install -d "$PKGDIR"/{etc,var,usr/{bin,lib,include,share,libexec},boot,dev,home,mnt,opt,proc,root,run,srv,sys,tmp}
    install -d "$PKGDIR/var"/{db/cruor/installed,lib,log,service,tmp}
    chmod 0750 "$PKGDIR/root"
    chmod 1777 "$PKGDIR/tmp" "$PKGDIR/var/tmp"

    ln -sfn usr/bin "$PKGDIR/bin"
    ln -sfn usr/bin "$PKGDIR/sbin"
    ln -sfn bin "$PKGDIR/usr/sbin"
    ln -sfn usr/lib "$PKGDIR/lib"
    ln -sfn usr/lib "$PKGDIR/lib64"
    ln -sfn lib "$PKGDIR/usr/lib64"

    if [ "$CRUOR_LIBC" = "glibc" ]; then
        install -d "$PKGDIR/usr/lib32"
        ln -sfn usr/lib32 "$PKGDIR/lib32"
    fi

    cat > "$PKGDIR/etc/os-release" <<EOF
NAME="CruorLinux"
ID=cruor
PRETTY_NAME="CruorLinux (${CRUOR_LIBC})"
VERSION_ID="0.1"
CRUOR_LIBC="${CRUOR_LIBC}"
EOF

    cat > "$PKGDIR/etc/ld.so.conf" <<'EOF'
/usr/lib
/usr/lib32
EOF

    cat > "$PKGDIR/etc/nsswitch.conf" <<'EOF'
passwd: files
group: files
shadow: files
hosts: files dns
networks: files
protocols: files
services: files
ethers: files
rpc: files
EOF

    cat > "$PKGDIR/etc/passwd" <<'EOF'
root:x:0:0:root:/root:/bin/bash
nobody:x:65534:65534:Unprivileged User:/dev/null:/bin/false
EOF

    cat > "$PKGDIR/etc/group" <<'EOF'
root:x:0:
bin:x:1:
sys:x:2:
kmem:x:3:
tty:x:5:
tape:x:4:
daemon:x:6:
disk:x:8:
lp:x:9:
dialout:x:10:
audio:x:11:
video:x:12:
utmp:x:13:
cdrom:x:15:
input:x:24:
render:x:26:
seat:x:27:
nogroup:x:65534:
EOF
}

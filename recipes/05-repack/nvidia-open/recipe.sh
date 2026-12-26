pkgname="nvidia-open"
pkgver="620.85.02"
pkgrel="6"
conffiles="etc/modules-load.d/nvidia.conf"
pkgdesc="NVIDIA open-source GPU kernel modules (RTX 20/30/40/50+, RTX 3050)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="linux kmod"
depends_musl="linux kmod"
triggers="depmod"

source="open-gpu-kernel-modules-${pkgver}.tar.gz::https://github.com/NVIDIA/open-gpu-kernel-modules/archive/refs/tags/${pkgver}.tar.gz"
sha256="afdbd06c129d83834caee49d9764ac8fe0afb2dd07e6030db776ef18befaad58"

build() {
    local kbuild="$CRUOR_BUILD_DIR/kbuild-${CRUOR_LIBC}"
    if [ ! -f "$kbuild/Module.symvers" ]; then
        echo "ERROR: kbuild tree not found at $kbuild — build linux package first" >&2
        return 1
    fi
    local krel
    krel="$(make -s -C "$kbuild" kernelrelease)"
    env -u CFLAGS -u CXXFLAGS -u LDFLAGS make -j"$BUILD_JOBS" \
        SYSSRC="$kbuild" \
        SYSOUT="$kbuild" \
        KERNEL_UNAME="$krel" \
        ARCH=x86_64 \
        CC=gcc HOSTCC=gcc LD=ld \
        IGNORE_CC_MISMATCH=1 \
        modules
}

package() {
    local kbuild="$CRUOR_BUILD_DIR/kbuild-${CRUOR_LIBC}"
    local krel
    krel="$(make -s -C "$kbuild" kernelrelease)"
    env -u CFLAGS -u CXXFLAGS -u LDFLAGS make \
        SYSSRC="$kbuild" \
        SYSOUT="$kbuild" \
        KERNEL_UNAME="$krel" \
        ARCH=x86_64 \
        INSTALL_MOD_PATH="$PKGDIR/usr" \
        INSTALL_MOD_STRIP=1 \
        INSTALL_MOD_DIR="extramodules" \
        modules_install

    find "$PKGDIR/usr/lib/modules/$krel" -name '*.ko' -exec zstd -T0 -q --rm {} +
    rm -f "$PKGDIR/usr/lib/modules/$krel"/modules.*

    install -d "$PKGDIR/usr/lib/modprobe.d" "$PKGDIR/etc/modules-load.d"
    cat > "$PKGDIR/usr/lib/modprobe.d/nvidia.conf" <<'EOF'
options nvidia_drm modeset=1 fbdev=1
blacklist nouveau
EOF
    cat > "$PKGDIR/etc/modules-load.d/nvidia.conf" <<'EOF'
nvidia
nvidia_modeset
nvidia_drm
nvidia_uvm
EOF
}

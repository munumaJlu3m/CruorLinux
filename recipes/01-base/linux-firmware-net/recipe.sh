pkgname="linux-firmware-net"
pkgver="20261124"
pkgrel="1"
pkgdesc="Compressed Wi-Fi, Bluetooth, Ethernet, and laptop Audio DSP firmware"
pkgtype="repack"
arch="x86_64"
libc_support="glibc"
multilib="no"
depends="filesystem"

source="https://cdn.kernel.org/pub/linux/kernel/firmware/linux-firmware-${pkgver}.tar.xz"
sha256="2cabe10253005f55bf4bbc0ebb25c0964d66f7c4121ffa47853ff1e70ea1aa54"

prepare() {
    bash "$CRUOR_ROOT/scripts/pack-firmware.sh" prepare \
        "$CRUOR_SRC_DIR/linux-firmware-${pkgver}.tar.xz" "$pkgver" "$PWD" "$PKGDIR" "$pkgname" \
        "iwlwifi*" "intel/iwlwifi/*" "intel/ibt*" \
        "intel/avs/*" "intel/catpt/*" "intel/dsp_*" "intel/fw_sst_*" \
        "rtw88/*" "rtw89/*" "rtlwifi/*" "rtl_nic/*" "rtl_bt/*" \
        "ath10k/*" "ath11k/*" "ath12k/*" "brcm/*" \
        "mediatek/WIFI_*" "mediatek/BT_*" "mediatek/mt76*" "mediatek/mt792*"
}

package() {
    bash "$CRUOR_ROOT/scripts/pack-firmware.sh" package \
        "$CRUOR_SRC_DIR/linux-firmware-${pkgver}.tar.xz" "$pkgver" "$PWD" "$PKGDIR" "$pkgname"
}

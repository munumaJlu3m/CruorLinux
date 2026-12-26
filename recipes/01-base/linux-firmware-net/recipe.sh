pkgname="linux-firmware-net"
pkgver="20261124"
pkgrel="2"
pkgdesc="Compressed Wi-Fi, Bluetooth, Ethernet, and laptop Audio DSP firmware (meta)"
pkgtype="repack"
arch="x86_64"
libc_support="glibc"
multilib="no"
subpackages="fw-intel-wifi fw-realtek fw-qualcomm fw-mediatek fw-broadcom fw-intel-audio"
depends="filesystem fw-intel-wifi fw-realtek fw-qualcomm fw-mediatek fw-broadcom fw-intel-audio"

subpkg_fw_intel_wifi_desc="Compressed Intel Wi-Fi and Bluetooth firmware"
subpkg_fw_intel_wifi_depends="filesystem"
subpkg_fw_realtek_desc="Compressed Realtek Wi-Fi, Ethernet, and Bluetooth firmware"
subpkg_fw_realtek_depends="filesystem"
subpkg_fw_qualcomm_desc="Compressed Qualcomm Atheros Wi-Fi firmware (router SoCs pruned)"
subpkg_fw_qualcomm_depends="filesystem"
subpkg_fw_mediatek_desc="Compressed MediaTek Wi-Fi and Bluetooth firmware"
subpkg_fw_mediatek_depends="filesystem"
subpkg_fw_broadcom_desc="Compressed Broadcom Wi-Fi and Bluetooth firmware"
subpkg_fw_broadcom_depends="filesystem"
subpkg_fw_intel_audio_desc="Compressed Intel SST/AVS/CATPT audio DSP firmware"
subpkg_fw_intel_audio_depends="filesystem"

source="https://cdn.kernel.org/pub/linux/kernel/firmware/linux-firmware-${pkgver}.tar.xz"
sha256="2cabe10253005f55bf4bbc0ebb25c0964d66f7c4121ffa47853ff1e70ea1aa54"

prepare() {
    bash "$CRUOR_ROOT/scripts/pack-firmware.sh" prepare \
        "$CRUOR_SRC_DIR/linux-firmware-${pkgver}.tar.xz" "$pkgver" "$WORKDIR" "$PKGDIR" "$pkgname" \
        "iwlwifi*" "intel/iwlwifi/*" "intel/ibt*" \
        "intel/avs/*" "intel/catpt/*" "intel/dsp_*" "intel/fw_sst_*" \
        "rtw88/*" "rtw89/*" "rtlwifi/*" "rtl_nic/*" "rtl_bt/*" \
        "ath10k/*" "ath11k/*" "ath12k/*" "brcm/*" \
        "mediatek/WIFI_*" "mediatek/BT_*" "mediatek/mt76*" "mediatek/mt792*"
    rm -rf "$WORKDIR/fw/ath11k"/IPQ* "$WORKDIR/fw/ath12k"/IPQ*
}

_pack_subset() {
    local sub_lic="$1"
    shift
    local dst="$PKGDIR/usr/lib/firmware"
    install -d "$dst" "$PKGDIR/usr/share/licenses/${sub_lic}"
    cp -a "$WORKDIR/fw"/LICEN* "$WORKDIR/fw/WHENCE" "$PKGDIR/usr/share/licenses/${sub_lic}/" 2>/dev/null || true
    local pat copied=0
    shopt -s nullglob
    for pat in "$@"; do
        for m in "$WORKDIR/fw"/$pat; do
            [ -e "$m" ] || continue
            local rel="${m#$WORKDIR/fw/}"
            mkdir -p "$dst/$(dirname "$rel")"
            cp -a "$m" "$dst/$rel"
            copied=1
        done
    done
    shopt -u nullglob
    if [ "$copied" -ne 1 ]; then
        echo "ERROR: no firmware files matched for ${sub_lic}: $*" >&2
        return 1
    fi
    python3 - "$dst" <<'PY'
import os, subprocess, sys
from pathlib import Path
root = Path(sys.argv[1])
targets, symlinks = [], []
for p in sorted(root.rglob("*")):
    if p.is_symlink():
        symlinks.append(p)
    elif p.is_file() and not p.name.endswith(".zst"):
        targets.append(p)
for i in range(0, len(targets), 200):
    subprocess.run(["zstd", "-q", "-T0", "-19", "--rm", *[str(x) for x in targets[i:i+200]]], check=True)
for link in symlinks:
    if link.name.endswith(".zst"):
        continue
    orig = os.readlink(link)
    new_t = orig if orig.endswith(".zst") else orig + ".zst"
    new_l = Path(str(link) + ".zst")
    link.unlink()
    new_l.symlink_to(new_t)
PY
}

package() {
    install -d "$PKGDIR/usr/share/licenses/${pkgname}"
    cp -a "$WORKDIR/fw"/LICEN* "$WORKDIR/fw/WHENCE" "$PKGDIR/usr/share/licenses/${pkgname}/" 2>/dev/null || true
}

package_fw_intel_wifi() {
    _pack_subset fw-intel-wifi "iwlwifi*" "intel/iwlwifi" "intel/ibt*"
}

package_fw_realtek() {
    _pack_subset fw-realtek "rtw88" "rtw89" "rtlwifi" "rtl_nic" "rtl_bt"
}

package_fw_qualcomm() {
    _pack_subset fw-qualcomm "ath10k" "ath11k" "ath12k"
}

package_fw_mediatek() {
    _pack_subset fw-mediatek "mediatek"
}

package_fw_broadcom() {
    _pack_subset fw-broadcom "brcm"
}

package_fw_intel_audio() {
    _pack_subset fw-intel-audio "intel/avs" "intel/catpt" "intel/dsp_*" "intel/fw_sst_*"
}

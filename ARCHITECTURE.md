# CruorLinux Architecture

**CruorLinux** is a minimalist `x86_64` (+ 32-bit `i686` multilib) Linux distribution built from scratch using a cross-bootstrap toolchain, the custom `cruor-pkg` package manager, and a hybrid source/repack policy.

## 1. System Stack

### Base Layer (TTY)
- **Bootloader:** `Limine` (unified UEFI/BIOS bootloader with kernel microcode loading for `intel-ucode` and `amd-ucode`, plus automatic Windows dual-boot chainloading and `@snapshots/prev` rollback entries).
- **Kernel:** `Linux 6.18.70` (direct Btrfs root boot without an initramfs on installed systems; `zstd`-compressed kernel image and modules, `CONFIG_LRU_GEN`, `CONFIG_PSI`, `CONFIG_TCP_CONG_BBR`, `CONFIG_NF_TABLES`, `CONFIG_TUN`, `CONFIG_WIREGUARD`, `CONFIG_NTSYNC`, `CONFIG_UHID`).
- **Init:** `runit` (`runit-init` + `runsvdir`, services in `/etc/sv/` linked into `/var/service/`).
- **Core:** `glibc 2.44` (+ `i686` multilib under `/usr/lib32`), `eudev`, `opendoas`, `OpenSSL`, `btrfs-progs`, `dosfstools`, `e2fsprogs`, `exfatprogs`, `nftables` (boot-time stateless ruleset, 0 MB daemon RAM), `openntpd`, `wireguard-tools`, `libsodium`, `minisign`, `dhcpcd`, `iwd`, `zram` (`zstd`).
- **Filesystems & Mounts:** GPT + FAT32 ESP + Btrfs subvolumes (`@`, `@home`, `@games`, `@persist`, `@snapshots`) mounted with `noatime,compress=zstd:1,space_cache=v2`. General caches live on `tmpfs` (`/tmp`, `/var/tmp`, `/var/cache`, `XDG_CACHE_HOME`), while GPU shader caches (`MESA_SHADER_CACHE_DIR`, `__GL_SHADER_DISK_CACHE_PATH`, `DXVK_STATE_CACHE_PATH`, `VKD3D_SHADER_CACHE_DIR`) persist across reboots under `/games/.shader-cache/$USER` or `~/.local/share/cruor-shaders`.

### Desktop, Audio & Gaming Layer
- **Compositor:** `cruor-wm 0.4.0` (`cruorwm`, `cruorbar`, `cruorctl`, `cruor-theme`), plus optional `labwc`, `sway`, `dwl`, and `i3` from the repository.
- **Session & Auth:** `ly` display manager, `pam_rundir` (no `elogind` or `polkit`), `seatd`, `dbus`, `swaylock` (`ext-session-lock-v1`), `mako`, `grim`/`slurp`/`wl-clipboard`, `xdg-desktop-portal-wlr`.
- **Audio:** `PipeWire` (with `bluez5` + `sbc` and `flatpak` support) + `WirePlumber` + `pipewire-pulse`, started strictly inside the desktop session with RT limits in `/etc/security/limits.d/99-audio.conf`.
- **Graphics:** `Mesa 26.3.2` (`64+32-bit`, `gallium-va` VA-API via `libva`, split `llvm-libs 21.1.8`), optional `nvidia-open 620.85.02` + split `nvidia-utils` (`nvidia-cuda`, `nvidia-opencl`, `nvidia-optix`, `nvidia-dlss`) + `zstd`-compressed GSP firmware + RTD3 udev rules + on-demand boot blacklisting (`gpu-on` / `gpu-off` / `gpu-status`).
- **Firmware:** Split compressed firmware subpackages (`fw-intel-wifi`, `fw-realtek`, `fw-qualcomm` with router SoCs pruned, `fw-mediatek`, `fw-broadcom`, `fw-intel-audio`, `linux-firmware-amdgpu`, `linux-firmware-intel`, `linux-firmware-nvidia`) compressed with `zstd -19`.

## 2. Package Format & `cruor-pkg 0.3.0`

Binary packages use `.cruor.tar.zst` (`zstd -15`, global ELF stripping, `.la` removal):
- `.cruor/PKGINFO` — `name`, `version`, `release`, `arch`, `libc`, `pkgtype`, `depends`, `provides`, `conflicts`, `triggers`, `conffiles`, `size`, `build_date`.
- `.cruor/FILES` — tab-separated manifest (`ftype\tmode\tsha256\tsize\tlink_target\trelpath`).
- `.cruor/INSTALL` — optional hook script.

Key properties of `cruor-pkg 0.3.0`:
- `conffiles` preservation writing `.cruornew` files on conflict (reviewed via `cruor-etc`).
- Same-FS backup/rollback during extraction, deferred hardlink creation, directory mode updates, and usrmerge/file-vs-directory conflict detection.
- Mode (including SUID/SGID) and SHA-256 verification (`cruor-pkg verify [--strict]`).
- Incremental repository indexing (`.index-cache.json`), proper epoch/pre-release version sorting, optional `minisign` verification of `INDEX.json.minisig`, parallel HTTP downloads with `Range` resume, and non-`tmpfs` staging for large packages.
- Transaction log (`/var/db/cruor/history.log`), `search`, `info`, `owns`, `why`, `orphans`, `history`, `undo`, and `clean-cache`.

## 3. Operational Utilities

- `cruor-install` — interactive and unattended installer (dual-boot safe, Windows ESP detection, `--profile`, `--repair`, `--rollback`, strict validation).
- `cruor-ctl` — declarative `/etc/cruor.conf` exporter and applier.
- `cruor-snap` — max-2-state Btrfs snapshots, EFI+`/boot` `limine.conf` updates preserving kernel args, `diff`, and `rollback`.
- `cruor-update` — conditional snapshot rotation, package/upstream/Flatpak/AUR upgrades, boot-check marker, and `linux` <-> `nvidia-open` ABI check.
- `cruor-clean` — non-nesting `@persist` sync/restore, manifest autoremove, and cache pruning.
- `cruor-check` — hardware, GPU/hybrid, clock, `/boot`, Btrfs device stats, and `--report` / `--fix` / `--verify` diagnostics.
- `cruor-game`, `cruor-power`, `cruor-menu`, `cruor-proton`, `cruor-etc`, `gpu-on`, `gpu-off`, `gpu-status`.
- `cruor-aur` — optional `bubblewrap` Arch/AUR container exporting binaries from explicitly installed packages (`dev`, `gaming`, `audio` presets).

## 4. Repository Layout

```text
CruorLinux/
├── ARCHITECTURE.md
├── ROADMAP.md
├── README.md
├── cruor
├── pkg/                    # cruor-pkg 0.3.0 and unit tests
├── profiles/               # Build environment profiles
├── recipes/                # 01-base, 02-net, 03-desktop, 05-repack
├── kernel/                 # base.config, hardware.config, qemu.config
├── overlay/                # /etc/runit, /etc/sv, CLI utilities, rules
├── scripts/                # stage0..4, chroot, mkimage, mkiso, pack-firmware
├── build/                  # (gitignored) worktrees & rootfs staging
├── cache/                  # (gitignored) source tarballs
└── out/                    # (gitignored) binary repo & ISO
```

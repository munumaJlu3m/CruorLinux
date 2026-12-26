# CruorLinux Roadmap

## Completed

### Stage 0 — Skeleton & `cruor-pkg`
- Project layout, `profiles/common.env`, `profiles/glibc-x86_64.env`, CLI orchestrator (`./cruor`).
- `cruor-pkg 0.3.0`: `.cruor.tar.zst` packing/inspection/extraction, `conffiles`/`.cruornew`, atomic-style rollback staging, usrmerge & file/dir conflict detection, mode/SUID verification, incremental `INDEX.json` cache, epoch/pre-release version sorting, parallel Range downloads, `minisign` support, `search`/`info`/`owns`/`why`/`orphans`/`history`/`undo`/`clean-cache`.
- Unit test suite (`pkg/tests/test_cruor_pkg.py`).

### Stage 1 — Cross-Bootstrap & Clean Chroot
- `scripts/stage0-toolchain.sh` and rootless `unshare` chroot (`scripts/enter-chroot.sh`).
- Native rebuild of `glibc 2.44`, toolchain libs, `python 3.14` (stripped, static `.a` removed), `openssl`, `runit`, `eudev`, `btrfs-progs`, `cruor-pkg`, and networking/security utilities (`iwd`, `dhcpcd`, `openntpd`, `nftables`, `wireguard-tools`, `exfatprogs`, `libsodium`, `minisign`).

### Stage 2 — Kernel, Btrfs Image & Hybrid Live ISO
- `Linux 6.18.70` with direct Btrfs boot, `zstd` kernel/modules, `MGLRU`, `PSI`, `BBR`, `nf_tables`, `TUN`, `WireGuard`, `NTSYNC`, `UHID`, `exfat`, `ntfs3`, `fuse`.
- `intel-ucode` + `amd-ucode`, Btrfs subvolumes (`@`, `@home`, `@games`, `@persist`, `@snapshots`), `noatime`, `zram`.
- Hybrid UEFI/BIOS Live & Installer ISO with `mmcblk` support and `toram` boot option (`scripts/mkiso.sh`).

### Stage 3 — Maintenance & Declarative Tooling
- `cruor-install` (dual-boot safe, Windows ESP chainload, `--profile`, `--repair`, `--rollback`, strict validation, English-only TUI).
- `cruor-ctl` (`/etc/cruor.conf`), `cruor-etc` (`.cruornew`), `cruor-snap` (EFI+`/boot` Limine sync, `diff`, rollback), `cruor-update` (boot-check marker, kernel/NVIDIA ABI check), `cruor-clean` (non-nesting `@persist`), `cruor-check` (`--report`, `--fix`, `--verify`).

### Stage 4 — Wayland Desktop (`cruor-wm 0.4.0`)
- `cruorwm` (`wlroots 0.20`), `cruorbar` (double-buffered SHM, `timerfd`, OSD, modular status, active window underline, clean `APPS` button), `cruorctl`, `cruor-theme` (extended to `mako`, `swaylock`, `btop`, GTK3/GTK4, TTY palette).
- `ly`, `pam_rundir`, `seatd`, `dbus`, `PipeWire` (`bluez5` + `sbc` + `flatpak`), `WirePlumber`, `Mesa 26.3.2` (`gallium-va` VA-API via `libva`), `XWayland`, `foot`, `fuzzel`, `mako`, `swaylock`, `grim`, `slurp`, `wl-clipboard`, `xdg-desktop-portal-wlr`.
- Zero-daemon helpers: `cruor-menu`, `cruor-game`, `cruor-power`, `cruor-proton`.

### Stage 5 — Multilib, NVIDIA & Apps
- `64+32-bit` multilib (`glibc-32bit`, `mesa-32bit`, `pipewire-32bit`, `nvidia-utils-32bit`, X11/Vulkan stack).
- `nvidia-open 620.85.02` (`conffiles` for `nvidia.conf`) + split `nvidia-utils` (`nvidia-cuda`, `nvidia-opencl`, `nvidia-optix`, `nvidia-dlss`) + `zstd`-compressed GSP firmware + RTD3 udev rules + `gpu-on`/`gpu-off --kill`/`gpu-status`.
- Split compressed firmware packages with router SoCs pruned.
- `steam`, `firefox`, `ungoogled-chromium`, `flatpak`, and `cruor-aur` v2 (`bubblewrap` Arch/AUR container).

## Planned / Future Work
- Signed official `INDEX.json.minisig` key provisioning in release automation.
- Delta package updates (`zstd --patch-from`) for large repacks (`nvidia-utils`, browsers).
- Build-host acceleration (`ccache` + `lld`/`mold`) and optional `x86-64-v3` repository branch.
- Additional desktop apps packaged natively (`mpv`, `imv`, `cliphist`, `wlsunset`, `wlr-randr`, `kanshi`, `gamescope`, `mangohud`, `git`, `openssh`, `btop`, `neovim`, `ripgrep`, `fd`, `fzf`, `jq`, `tmux`).
- Optional `StatusNotifierItem` tray support in `cruorbar` and GitHub Actions CI for `pkg/tests` + index validation.

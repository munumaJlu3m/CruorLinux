# CruorLinux

Minimalist `x86_64` Linux distribution built from scratch for low idle RAM usage, clean tiling/floating Wayland workflows, and gaming.

![CruorLinux Desktop](docs/screens/desktop-crimson.png)

## Core Stack

- **Base:** `glibc 2.44` (`x86_64` + 32-bit multilib in `/usr/lib32`), `Linux 6.18.70` (MGLRU, PSI, BBR, ZSTD kernel compression, `nftables`, `WireGuard`, direct UEFI boot via `Limine 12.12.0`, no initramfs on installed systems), `intel-ucode` + `amd-ucode`, `runit`, `eudev`, `opendoas` (`doas`), `openntpd`, `nftables`, `exfatprogs`, `wireguard-tools`, `minisign`, `zram` (`zstd`).
- **Storage & State:** Btrfs subvolumes (`@`, `@home`, `@games`, `@persist`, `@snapshots` capped at 2 states via `cruor-snap` with `diff` and safe dual-config Limine updates), `noatime`, `tmpfs` for `/tmp`, `/var/tmp`, `/var/cache`, and `XDG_CACHE_HOME`, persistent GPU shader caches (`MESA_SHADER_CACHE_DIR`, `__GL_SHADER_DISK_CACHE_PATH`, `DXVK_STATE_CACHE_PATH`, `VKD3D_SHADER_CACHE_DIR`) under `/games/.shader-cache/$USER`, declarative `/etc/cruor-world` and `/etc/cruor.conf` (`cruor-ctl`).
- **Package Manager (`cruor-pkg 0.3.0`):** `conffiles`/`.cruornew` preservation (`cruor-etc`), atomic staging/rollback inside payload extraction, usrmerge and file/dir conflict detection, mode & SUID verification, optional `minisign` repository signatures, parallel HTTP downloads with `Range` resume, transaction history/undo, plus `search`, `info`, `owns`, `why`, `orphans`, and `clean-cache`.
- **Desktop:** [`cruor-wm v0.4.0`](https://github.com/munumaJlu3m/cruor-wm) (`cruorwm` + `cruorbar` + `cruorctl`, 5 dark themes, `ext-session-lock-v1`, `wlr-screencopy-v1`, `data-control`, `output-management`, `pointer-constraints`, `relative-pointer`, `idle-notifier`/`inhibit`, `gamma-control`, `linux-drm-syncobj`, `tearing-control`, `tile`/`monocle`/`grid`/`center` layouts, scratchpad, sticky windows, window rules, libinput/keyboard config), `ly` display manager, `PipeWire` (`bluez5` + `flatpak`) + `WirePlumber` (desktop session only), `seatd`, `bluez`, `iwd` + `dhcpcd`, `mako`, `swaylock`, `grim`/`slurp`/`wl-clipboard`/`brightnessctl`, `xdg-desktop-portal-wlr`, `XWayland`.
- **Graphics & Gaming:** `Mesa 26.3.2` (`64+32-bit`, `gallium-va` VA-API on 64-bit, Intel/AMD/Nouveau/Zink/VirtIO/LLVMpipe), optional split `nvidia-open 620.85.02` + `nvidia-utils` (`195 MiB` base + `nvidia-cuda`, `nvidia-opencl`, `nvidia-optix`, `nvidia-dlss`, `nvidia-utils-32bit`) + `linux-firmware-nvidia` with on-demand boot blacklist (`--nvidia-ondemand`, `gpu-on` / `gpu-off` / `gpu-status`), `cruor-game`, `cruor-power`, `cruor-proton`.
- **CLI Helpers:** `cruor-ctl`, `cruor-etc`, `cruor-game`, `cruor-power`, `cruor-menu`, `cruor-proton`, `gpu-status`, `cruor-check` (`--report` / `--fix` / `--verify`), `cruor-update`, `cruor-clean`, `cruor-snap`.
- **Repository & Third-Party Software:** Single `~466 MiB` hybrid UEFI/BIOS Live ISO (`out/cruor-x86_64.iso`, includes `Copy to RAM` / `toram` boot option, Repair/Chroot/Rollback menu, and Windows EFI dual-boot detection). Optional sessions, apps, split firmware (`fw-intel-wifi`, `fw-qualcomm`, `fw-mediatek`, `fw-realtek`, `fw-broadcom`, `fw-intel-audio`), and GPU stacks (`293` packages) live in [`repo-glibc-x86_64`](https://github.com/munumaJlu3m/CruorLinux/releases/tag/repo-glibc-x86_64). Flatpak (`flathub`) and experimental `cruor-aur` (`bubblewrap` Arch/AUR container) are included.

## Screenshots

| `cruorwm v0.4.0` (`midnight-slate` tiled) | Installer (`cruor-install`) | Login (`ly`) | Bare TTY (`47 MiB` RAM) |
|---|---|---|---|
| ![midnight-slate](docs/screens/desktop-midnight.png) | ![cruor-install](docs/screens/cruor-install-tui.png) | ![ly-login](docs/screens/ly-login.png) | ![tty-minimal](docs/screens/tty-minimal.png) |

Measured in UEFI QEMU (`1280x800`): `~88 MiB` RAM on Live ISO, `~101 MiB` idle at `ly` (9 runit services), `~187–195 MiB` inside `cruorwm 0.4.0` + `cruorbar` + `PipeWire` + `WirePlumber` + `mako` + `foot`, `~632 MiB` Btrfs root usage.

Full gallery: [screens.md](screens.md).

## Install

Download `cruor-x86_64.iso` from the [v0.2.0 release](https://github.com/munumaJlu3m/CruorLinux/releases/tag/v0.2.0), write it to a USB drive with `dd` or Rufus (DD mode), boot it, and run:

```sh
cruor-install
```

Unattended example (dual-boot safe on an existing partition):

```sh
cruor-install --part /dev/nvme0n1p3 --de both --gpu amd --theme crimson-noir --hostname cruor --user alice --yes
```

Profile-driven install or recovery:

```sh
cruor-install --profile my-cruor.conf --disk /dev/nvme0n1 --yes
cruor-install --repair /dev/nvme0n1p2
cruor-install --rollback /dev/nvme0n1p2
```

NVIDIA on-demand (blacklisted at boot, toggle with `gpu-on` / `gpu-off` / `gpu-status`):

```sh
cruor-install --disk /dev/nvme0n1 --de cruorwm --gpu nvidia --nvidia-ondemand
```

Note: `cruor-install` supports native repo sessions (`cruorwm`, `labwc`, `both`, `console`, `sway`, `dwl`, `i3`). Other WM/DE entries under `other` use `cruor-aur session-install` (experimental `bubblewrap` Arch container).

## Package Management & Maintenance

```sh
doas cruor-pkg install firefox steam
cruor-pkg search mesa
cruor-pkg owns /usr/bin/doas
cruor-pkg why glibc
doas cruor-pkg autoremove --dry-run
doas cruor-pkg verify
doas cruor-etc
doas cruor-update
doas cruor-clean
doas cruor-snap save-prev
doas cruor-snap diff prev
doas cruor-snap rollback prev
doas cruor-check --report
```

For 32-bit NVIDIA Vulkan/OpenGL with Steam:

```sh
doas cruor-pkg install steam nvidia-utils-32bit mesa-32bit
```

## Build & QEMU

```sh
./cruor doctor
./cruor mkiso
./cruor qemu --desktop
```

## Docs

- [screens.md](screens.md) — screenshot gallery
- [ARCHITECTURE.md](ARCHITECTURE.md) — architecture and recipe format
- [ROADMAP.md](ROADMAP.md) — development stages

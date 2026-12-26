# CruorLinux

Minimalist `x86_64` Linux distribution built from scratch for low idle RAM usage, clean tiling/floating Wayland workflows, and gaming.

![CruorLinux Desktop](docs/screens/desktop-crimson.png)

## Core Stack

- **Base:** `glibc 2.44` (`x86_64` + 32-bit multilib in `/usr/lib32`), `Linux 6.18.70` (direct UEFI boot via `Limine 12.12.0`, no initramfs on installed systems), `intel-ucode` + `amd-ucode`, `runit`, `eudev`, `opendoas` (`doas`), `zram` (`zstd`).
- **Storage & State:** Btrfs subvolumes (`@`, `@home`, `@games`, `@persist`, `@snapshots` capped at 2 states via `cruor-snap`), `tmpfs` for `/tmp`, `/var/tmp`, `/var/cache`, and `XDG_CACHE_HOME`, declarative `/etc/cruor-world` (`cruor-pkg autoremove` / `apply` / `world`), `cruor-clean`, `cruor-update`, `cruor-check`.
- **Desktop:** [`cruor-wm v0.3.1`](https://github.com/munumaJlu3m/cruor-wm) (`cruorwm` + `cruorbar`, 5 dark themes, configurable `~/.config/cruor-wm/cruorwm.conf`), `ly` display manager, `PipeWire` + `WirePlumber` (desktop session only, zero TTY overhead), `seatd`, `bluez`, `iwd` + `dhcpcd`, `mako`, `swaylock`, `grim`/`slurp`/`wl-clipboard`/`brightnessctl`, `xdg-desktop-portal-wlr`, `XWayland`.
- **Graphics & Gaming:** `Mesa 26.3.2` (`64+32-bit`, Intel Iris/Crocus/ANV/Hasvk, AMD RadeonSI/RADV, Nouveau, Zink, VirtIO, LLVMpipe via split `llvm-libs 21.1.8`), optional `nvidia-open 620.85.02` + `nvidia-utils` (`64+32-bit`) + `linux-firmware-nvidia` with on-demand boot blacklist (`--nvidia-ondemand`, `gpu-on` / `gpu-off`).
- **Repository & Third-Party Software:** Single ~535 MiB hybrid UEFI/BIOS Live ISO (`out/cruor-x86_64.iso`). Optional sessions and apps (`labwc`, `sway`, `dwl`, `i3`, `xorg-server`, `firefox`, `ungoogled-chromium`, `steam`, GPU drivers, firmware) live in [`repo-glibc-x86_64`](https://github.com/munumaJlu3m/CruorLinux/releases/tag/repo-glibc-x86_64). Flatpak (`flathub`) and experimental `cruor-aur` (`bubblewrap` Arch/AUR container) are included.

## Screenshots

| `cruorwm` (`midnight-slate` + `fuzzel`) | Installer (`cruor-install`) | Login (`ly`) | Bare TTY (`47 MiB` RAM) |
|---|---|---|---|
| ![midnight-slate](docs/screens/desktop-midnight.png) | ![cruor-install](docs/screens/cruor-install-tui.png) | ![ly-login](docs/screens/ly-login.png) | ![tty-minimal](docs/screens/tty-minimal.png) |

Full gallery: [screens.md](screens.md).

## Install

Download `cruor-x86_64.iso` from the [v0.1.0 release](https://github.com/munumaJlu3m/CruorLinux/releases/tag/v0.1.0), write it to a USB drive with `dd` or Rufus (DD mode), boot it, and run:

```sh
cruor-install
```

Unattended example (dual-boot safe on an existing partition):

```sh
cruor-install --part /dev/nvme0n1p3 --de both --gpu amd --theme crimson-noir --hostname cruor --user alice --yes
```

NVIDIA on-demand (blacklisted at boot, toggle with `gpu-on` / `gpu-off`):

```sh
cruor-install --disk /dev/nvme0n1 --de cruorwm --gpu nvidia --nvidia-ondemand
```

Note: `cruor-install` supports native repo sessions (`cruorwm`, `labwc`, `both`, `console`, `sway`, `dwl`, `i3`). Other WM/DE entries under `other` use `cruor-aur session-install` (experimental `bubblewrap` Arch container).

## Package Management & Maintenance

```sh
doas cruor-pkg install firefox steam
doas cruor-pkg autoremove --dry-run
doas cruor-update
doas cruor-clean
doas cruor-snap save-prev
doas cruor-snap rollback prev
doas cruor-check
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

# CruorLinux

[English](#english) · [Русский](#русский) · [Screenshots (`screens.md`)](screens.md)

---

<a id="english"></a>

## English

Minimalist x86_64 Linux distribution built from scratch for low idle RAM usage, clean desktop workflows, and gaming.

![CruorLinux Desktop](docs/screens/desktop-crimson.png)

### Core Stack

- **Base:** `glibc` (`x86_64` + 32-bit `i686` multilib in `/usr/lib32`), `Linux 6.18.70` (direct UEFI boot without `initramfs`), `Limine`, `runit`, `eudev`, `Btrfs` (`@`, `@home`, `@snapshots`), `zram` (`zstd`).
- **Desktop (`2-in-1`):** custom tiling Wayland compositor [`cruor-wm`](https://github.com/munumaJlu3m/cruor-wm) (with 5 dark themes + editable `~/.config/cruor-wm/cruorwm.conf`) and floating `labwc`, selectable in `ly`.
- **Audio & Graphics:** `PipeWire` + `WirePlumber` (started only inside desktop sessions, zero RAM overhead in TTY), `seatd`, `XWayland`, `NVIDIA Open 620.85.02` + `nvidia-utils` (`64+32-bit`).
- **Apps & Updates:** [`repo-glibc-x86_64`](https://github.com/munumaJlu3m/CruorLinux/releases/tag/repo-glibc-x86_64) hosts binary `.cruor.tar.zst` packages on GitHub Releases (`ungoogled-chromium`, `steam`, `nvidia-open`, `nvidia-utils`, `flatpak`).

### Previews

| `cruorwm` (`forest-abyss`) | Launcher (`midnight-slate` + `fuzzel`) | Bare TTY (`256M` VM, `47 MiB` used) |
|---|---|---|
| ![forest-abyss](docs/screens/desktop-forest.png) | ![midnight-slate](docs/screens/desktop-midnight.png) | ![tty-minimal](docs/screens/tty-minimal.png) |

More themes (`amber-ember`, `plum-obsidian`), `labwc`, and `ly` screenshots: [screens.md](screens.md).

### Quick Start

Boot in QEMU:
```sh
./cruor qemu            # minimal console image
./cruor qemu --desktop  # desktop image (cruorwm + labwc)
```

Install onto a real PC drive (partitions GPT: `256M FAT32 EFI` + `Btrfs` filling 100% of the disk):
```sh
cruor-install --disk /dev/nvme0n1
```

Install / update packages inside CruorLinux:
```sh
cruor-pkg install ungoogled-chromium steam
cruor-pkg upgrade              # update system packages from GitHub Releases
cruor-pkg sync-upstream        # repack latest ungoogled-chromium / steam locally
flatpak install flathub <app>  # third-party desktop software
```

Default logins: `cruor` / `cruor` (desktop user), `root` with empty password (change via `passwd` on real hardware).

### Docs

- [screens.md](screens.md) — full screenshot gallery
- [ARCHITECTURE.md](ARCHITECTURE.md) — technical architecture & recipe format
- [ROADMAP.md](ROADMAP.md) — development stages

---

<a id="русский"></a>

## Русский

Минималистичный дистрибутив Linux (x86_64), собранный с нуля. Главная идея — минимум фоновых процессов и низкий расход памяти в консоли и на рабочем столе, но без потери поддержки игр, 32-битного софта и видеокарт NVIDIA.

![Рабочий стол CruorLinux](docs/screens/desktop-crimson.png)

### Из чего состоит система

- **Основа:** `glibc` + 32-битный `multilib` (`/usr/lib32`), ядро `Linux 6.18.70` (загрузка сразу в Btrfs без `initramfs`), загрузчик `Limine`, инициализация `runit` (без `systemd`), `eudev`, `zram` на `zstd`.
- **Графика (сразу два окружения на выбор в `ly`):**
  - [`cruor-wm`](https://github.com/munumaJlu3m/cruor-wm) — свой лёгкий тайловый WM на Wayland с нижней панелью, `fastfetch`, 5 тёмными темами и настраиваемыми клавишами в `~/.config/cruor-wm/cruorwm.conf`.
  - `labwc` — классический WM с плавающими окнами и заголовками.
- **Звук и игры:** `PipeWire` + `WirePlumber` (запускаются только в графике, в голой консоли не висят), `seatd`, `XWayland`, открытые модули ядра `NVIDIA Open 620.85.02` + `nvidia-utils` (`64+32-bit`), `Steam`, `ungoogled-chromium` и `Flatpak`.

### Скриншоты

| Тема `forest-abyss` | Поиск `fuzzel` (`midnight-slate`) | Голая консоль (`47 МБ` ОЗУ) |
|---|---|---|
| ![forest-abyss](docs/screens/desktop-forest.png) | ![midnight-slate](docs/screens/desktop-midnight.png) | ![tty-minimal](docs/screens/tty-minimal.png) |

Остальные темы, `labwc` и экран входа `ly` — в [screens.md](screens.md).

### Установка и использование

Запуск в QEMU для проверки:
```sh
./cruor qemu            # минимальная консоль
./cruor qemu --desktop  # рабочий стол
```

Установка на реальный SSD/NVMe диск (скрипт сам размечает GPT: `256 МБ EFI` + `Btrfs` на весь диск и ставит `Limine`):
```sh
cruor-install --disk /dev/nvme0n1
```
*(Если просто записал `.img` напрямую на диск, расширить раздел на весь объём можно командой `cruor-install --expand-current`.)*

Пакеты и обновления:
- Пакеты качаются напрямую из [GitHub Releases (`repo-glibc-x86_64`)](https://github.com/munumaJlu3m/CruorLinux/releases/tag/repo-glibc-x86_64):
  ```sh
  cruor-pkg install ungoogled-chromium steam
  cruor-pkg upgrade
  ```
- Браузер и `steam` можно обновлять напрямую с серверов разработчиков прямо на своём ПК без ожидания заливки на GitHub:
  ```sh
  cruor-pkg sync-upstream
  ```
- Любые обычные программы — через `flatpak install flathub <пакет>`.

Логины по умолчанию: пользователь `cruor` (пароль `cruor`), `root` (без пароля — на реальном ПК сразу поставь через `passwd`).

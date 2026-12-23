# Архитектура CruorLinux

**CruorLinux** — минималистичный дистрибутив Linux (`x86_64` + 32-bit `i686` multilib), собираемый с нуля по кросс-бутстрап модели с собственным пакетным менеджером `cruor-pkg` и гибридной политикой пакетов.

---

## 1. Целевое железо и сборочная среда

| Параметр | Целевая система | Фактическая сборочная среда (хост) |
|---|---|---|
| **CPU** | Intel Core `i5-14400F` (Raptor Lake, без iGPU) | 6 vCPU (`/dev/kvm` доступен, `crw-rw-rw-`) |
| **Базовый ABI** | `x86_64-v2` (SSE4.2/POPCNT) + `i686` (`-msse2`) | `x86_64`, `GCC 16.2.1`, `Python 3.14.10` |
| **ОЗУ** | 16 ГБ (но базу тестируем в QEMU при 256–512 МБ) | 11 GiB RAM, `Swap: 0B` (жёсткий лимит на линковку!) |
| **GPU** | `NVIDIA RTX 3050` (Ampere, GA106/GA107) | QEMU: `virtio-gpu` / VGA; Железо: RTX 3050 |
| **Диск и ФС** | GPT + EFI (FAT32) + **Btrfs** (`@`, `@home`, `@snapshots`) | `/` 38 ГБ свободно, `/tmp` — `tmpfs` (5.9 ГБ, не для сборок!) |
| **Шифрование / `initramfs`** | Без LUKS/LVM/RAID; загрузка напрямую без `initramfs` | Сборка образов без root через `mkfs.btrfs --rootdir --subvol` |

### Ограничения и защитные правила сборки
1. **Нулевой swap на текущем сборочном хосте (11 GiB RAM):** при сборке `GCC`, `Binutils`, `Mesa` и `LLVM` используем `BUILD_JOBS=4` и жёсткий лимит потоков линковки (`LINK_JOBS=1` или `-Wl,--no-keep-memory` / запрет массового LTO в Stage 0–1), чтобы исключить OOM.
2. **Запрет сборок в `/tmp`:** `/tmp` смонтирован в `tmpfs` (5.9 ГБ). Все исходники, временные деревья, пакеты и образы дисков живут строго внутри `build/`, `cache/`, `out/`.
3. **Изолированный `chroot` без `sudo`:** хост поддерживает пользовательские пространства имён (`unshare -Ur`), поэтому сборка в чистом `chroot` и упаковка rootfs/образов Btrfs работают от обычного пользователя без загрязнения хостовой ОС.

---

## 2. Полный системный стек

### Базовый слой (TTY)
- **Загрузчик:** `Limine` (единый конфиг для UEFI/BIOS в QEMU и на ПК, быстрое меню выбора ядра и Btrfs-снапшотов).
- **Ядро Linux:** свежее стабильное или актуальное LTS-ядро (выбирается ветка с подтверждённой поддержкой `nvidia-open` и `NVK`):
  - **Вшито в ядро (`=y`) для старта без `initramfs`:** `btrfs`, `crc32c`, `xxhash`, `zstd`, `nvme`, `ahci`, `virtio_blk`, `virtio_pci`, `virtio_net`, `efivarfs`, `zram`, `tmpfs`, `devtmpfs`.
  - **Модулями (`=m`):** `nvidia-open` (на этапе железа), `virtio_gpu`, звук (`snd_hda_intel` / USB audio), Wi-Fi, периферия USB/HID/геймпады.
  - Параметры загрузки ядра по умолчанию: `root=PARTUUID=<UUID> rootfstype=btrfs rootflags=subvol=@,compress=zstd:1,noatime quiet`.
- **Система инициализации (`init`):** `runit` (`runit-init` + `runsvdir` + сервисы в `/etc/sv/` и `/var/service/`).
- **Базовые утилиты и шелл:** `GNU coreutils`, `util-linux`, `findutils`, `diffutils`, `grep`, `sed`, `gawk`, `tar`, `gzip`, `xz`, `zstd`, `bash` (максимальная совместимость со скриптами сборки и Steam; утилиты не висят в памяти в простое).
- **Менеджер устройств:** `eudev` (нативная совместимость с Wayland, `libinput`, `PipeWire`, горячим подключением мониторов NVIDIA и udev-правилами геймпадов Steam).
- **Сеть:** `dhcpcd` (Ethernet) + `iwd` (лёгкий Wi-Fi-демон без `NetworkManager`).
- **SSL/TLS:** `OpenSSL`.
- **Управление памятью:** `zram` на `zstd` (без дискового файла подкачки) + профиль `sysctl` (`vm.swappiness=100` для `zram`, `vm.vfs_cache_pressure=50`, `vm.page-cluster=0`).

### Графический, звуковой и игровой слой
- **Графика:** `Wayland` + собственный тайловый композитор **`cruorwm`** и классический **`labwc`** (`wlroots`), свежий **`xorg-xwayland`** (для Steam/Proton).
- **Вход в систему и права без `elogind`:** лёгкий экран входа (`greetd` или `ly`) + `pam_rundir` (создаёт `XDG_RUNTIME_DIR` без `elogind`), доступ к DRM и устройствам ввода через **`seatd`**, шина сообщений — **`dbus`** (без `elogind` и `polkit`).
- **Звук:** `PipeWire` + `WirePlumber` + `pipewire-pulse` запускаются **строго в пользовательской сессии** при старте `labwc`. В голой консоли звуковые демоны не работают.
- **Видеодрайвер на RTX 3050:** открытые модули ядра **`nvidia-open`** (собираем под наше ядро) + перепакованный проприетарный userspace NVIDIA (64-bit в `/usr/lib` + 32-bit в `/usr/lib32`, GL/Vulkan ICD, EGL-Wayland).
- **32-bit `multilib`:** системный разделитель `/usr/lib` (64-bit) и `/usr/lib32` (32-bit), настроенный `/etc/ld.so.conf` и отдельные `-32bit` пакеты (`glibc-32bit`, `gcc-libs-32bit`, `mesa-32bit` / `nvidia-utils-32bit`).

---

## 3. Ориентир по расходу ОЗУ на каждом слое

> Значения ниже — **инженерные целевые бюджеты** (RSS/used без дисковых кэшей). Фактические цифры будут сняты и зафиксированы на этапах 2 и 4 в QEMU и на железе.

| Слой системы | Что запущено в памяти | Целевой бюджет ОЗУ |
|---|---|---|
| **1. Голая консоль (TTY, только Ethernet)** | Ядро, `runit`, `eudev`, `agetty`, `dhcpcd`, `zram` | **20 – 40 МБ** |
| **2. База с Wi-Fi и входом в сессию** | + `iwd`, `seatd`, `dbus` (system), `greetd`/`ly` | **35 – 60 МБ** |
| **3. Графическая сессия (`labwc`)** | + `labwc` (`wlroots`), `dbus` (session), `PipeWire` + `WirePlumber`, лёгкая панель/терминал | **90 – 160 МБ** |
| **4. Графика + XWayland (под Steam/игры)** | + поднятый по требованию `Xwayland` + драйвер NVIDIA | **+ 35 – 80 МБ поверх слоя 3** |

Принцип нулевого фонового балласта: ни `PipeWire`, ни `XWayland`, ни `iwd` (если используется только кабель), ни 32-битные библиотеки не занимают ОЗУ, пока не запущены соответствующие сервисы/приложения.

---

## 4. Матрица пакетов: «Исходники vs Кэш vs Репак бинарников vs Опционально»

| Категория | Политика | Пакеты / компоненты | Инженерное обоснование |
|---|---|---|---|
| **База и ядро (Source)** | Собираем из исходников всегда при обновлении | `linux` (ядро), `nvidia-open` (kmods), `glibc` (+ `i686`), `runit`, `eudev`, `OpenSSL`, `zlib-ng`/`zstd`, GNU-утилиты, `bash`, `dhcpcd`, `iwd`, `cruor-pkg` | Полный контроль над конфигами ядра, патчами и зависимостями |
| **Графика и звук (Source)** | Собираем из исходников в чистом chroot | `seatd`, `dbus`, `pam_rundir`, `libdrm`, `wayland`, `wlroots`, `cruor-wm`, `labwc`, `xorg-xwayland`, `Mesa`, `PipeWire`, `WirePlumber` | Точная версия `wlroots`/`xwayland` и отказ от лишних зависимостей (`elogind`, `pulseaudio`, `systemd`) |
| **Тяжёлые build-зависимости (Cached Source)** | Собираем редко, храним в локальном кэше бинарных пакетов | `gcc` (native + multilib), `binutils` | На `16 ГБ` ОЗУ пересобирать каждый раз нет смысла; собираются один раз на релиз профиля |
| **Закрытые и тяжёлые без прироста (Binary Repack)** | Перепаковка официальных бинарников в `.cruor.tar.zst` | `nvidia-utils` + `nvidia-utils-32bit`, `steam`, `ungoogled-chromium` | Перекомпиляция браузера не даёт выигрыша при огромных затратах времени/ОЗУ; закрытый софт доступен только бинарно |
| **Опционально (Modular / Profile)** | Ставятся только при необходимости в конкретной сборке | `iwd` (не нужен при Ethernet-only), `mesa-32bit` / `lib32-*`, `flatpak` | Позволяет собирать тонкий TTY-образ без графических и 32-bit зависимостей |

---

## 5. Структура репозитория проекта и целевой системы

### Каталоги репозитория (`/home/johndoe/Documents/CruorLinux`)
```text
CruorLinux/
├── ARCHITECTURE.md         # Спецификация архитектуры (этот документ)
├── ROADMAP.md              # Пошаговый план разработки
├── cruor                   # Главный CLI-оркестратор проекта (Python 3 / wrapper)
├── pkg/                    # Код пакетного менеджера cruor-pkg и сборочного раннера
│   ├── cruor_pkg/          # Установка, удаление, граф зависимостей, индекс, триггеры, авто-репак
│   └── tests/              # Автотесты пакетника и проверки манифестов
├── profiles/               # Профили сборки и лимиты
│   ├── common.env          # Общие флаги, лимиты памяти/линковки (-j)
│   └── glibc-x86_64.env    # Основной профиль: x86_64-v2 + i686 multilib
├── recipes/                # Декларативные рецепты пакетов по слоям
│   ├── 00-bootstrap/       # Кросс-тулчейн и временный Stage 1
│   ├── 01-base/            # Ядро, glibc, runit, eudev, OpenSSL, утилиты, dosfstools
│   ├── 02-net/             # dhcpcd, iwd, ca-certificates
│   ├── 03-desktop/         # seatd, dbus, wayland, wlroots, cruor-wm, labwc, pipewire
│   └── 05-repack/          # Рецепты перепаковки (nvidia-utils, steam, ungoogled-chromium)
├── kernel/                 # Конфиги ядра (.config фрагменты: base, btrfs, qemu, nvidia)
├── overlay/                # Базовые файлы конфигурации целевой ОС (/etc/runit, fstab, sysctl, zram)
├── scripts/                # Скрипты Stage 0 бутстрапа, chroot-изоляции, mkimage (Btrfs), run-qemu
├── build/                  # (в .gitignore) Временные каталоги компиляции и staging rootfs
├── cache/                  # (в .gitignore) Скачанные тарболы исходников и редкие build-кэши
└── out/                    # (в .gitignore) Локальный репозиторий .cruor.tar.zst и образы QEMU (.img)
```

### Разметка целевой ОС
- `/usr/bin`, `/usr/lib` — основные 64-bit бинарники и библиотеки (с симлинками `/bin -> usr/bin`, `/sbin -> usr/bin`, `/lib -> usr/lib` для чистоты и исключения конфликтов).
- `/usr/lib32` (и симлинк `/lib32 -> usr/lib32`) — для 32-bit `multilib`.
- `/etc/sv/` и `/var/service/` — сервисы `runit`.
- `/var/db/cruor/` — база установленных пакетов и локальный кэш индекса репозитория.

---

## 6. Формат пакета и шаблон рецепта

### Формат бинарного пакета (`.cruor.tar.zst`)
Пакет представляет собой стандартный сжатый `zstd` tar-архив (просматриваемый любыми обычными утилитами), внутри которого:
- Обычное дерево устанавливаемых файлов (`usr/...`, `etc/...`).
- Служебный каталог `.cruor/` (не попадает в корень ФС при распаковке, а сохраняется в `/var/db/cruor/installed/<name>/`):
  - `.cruor/PKGINFO` — метаданные (`name`, `version`, `release`, `arch`, `libc`, `type`=`source|repack`, `depends`, `provides`, `conflicts`, `size`, `build_date`, `triggers`).
  - `.cruor/FILES` — список всех файлов/симлинков с SHA-256 и правами для безопасного удаления и детектора конфликтов файлов между пакетами.
  - `.cruor/INSTALL` (опционально) — post-install/pre-remove хуки (приоритет у декларативных триггеров: `ldconfig`, `depmod`, `glib-schemas`, `fontcache`).

### Шаблон рецепта (`recipes/<layer>/<name>/recipe.sh`)
Один файл рецепта работает для 64-bit сборки и опционального 32-битного пакета (`-32bit`):

```sh
# Метаданные
pkgname="zlib-ng"
pkgver="2.3.3"
pkgrel="1"
pkgdesc="Оптимизированная реализация zlib"
pkgtype="source"                  # source | repack | meta
arch="x86_64"
multilib="yes"                    # yes | no — автогенерация <pkgname>-32bit

depends="glibc"
makedepends="cmake ninja"
triggers="ldconfig"

source="https://github.com/zlib-ng/zlib-ng/archive/refs/tags/${pkgver}.tar.gz"
sha256="..."

build() {
    cmake -B build-64 -G Ninja \
        -DCMAKE_INSTALL_PREFIX=/usr \
        -DCMAKE_INSTALL_LIBDIR=lib \
        -DZLIB_COMPAT=ON
    cmake --build build-64 -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" cmake --install build-64
}

# Вызывается если multilib="yes"
build_32() {
    CFLAGS="$CFLAGS_32" CXXFLAGS="$CXXFLAGS_32" LDFLAGS="$LDFLAGS_32" \
    cmake -B build-32 -G Ninja \
        -DCMAKE_INSTALL_PREFIX=/usr \
        -DCMAKE_INSTALL_LIBDIR=lib32 \
        -DZLIB_COMPAT=ON
    cmake --build build-32 -j"$BUILD_JOBS"
}

package_32() {
    DESTDIR="$PKGDIR" cmake --install build-32
    rm -rf "$PKGDIR/usr/include" "$PKGDIR/usr/share"
}
```

Для пакетов с `pkgtype="repack"` вместо `build()` используется `package()`, где официальный `.tar.xz`/`.deb`/`.run` аккуратно распаковывается в `$PKGDIR`.

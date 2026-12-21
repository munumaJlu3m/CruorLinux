# План разработки (Roadmap) CruorLinux до MVP и `musl`-порта

Каждый этап считается завершённым только после прохождения всех **критериев проверки**.

---

## Этап 0. Каркас проекта, CLI-оркестратор и свой пакетный менеджер (`cruor-pkg`)
**Цель:** создать воспроизводимую структуру репозитория, профили `LIBC`, собственный пакетный менеджер и автотесты до начала компиляции тяжёлого софта.

### Задачи
1. Организовать дерево каталогов (`cruor`, `pkg/`, `profiles/`, `recipes/`, `kernel/`, `overlay/`, `scripts/`) и `.gitignore` (исключить `build/`, `cache/`, `out/`).
2. Реализовать профили `profiles/common.env`, `profiles/glibc-x86_64.env` (`x86_64-v2` + `i686`, лимиты `BUILD_JOBS=4` / `LINK_JOBS=1` под хост без swap), заготовку `profiles/musl-x86_64.env`.
3. Написать минимальный пакетный менеджер `cruor-pkg` (Python 3):
   - упаковка каталога staging в `.cruor.tar.zst` с генерацией `.cruor/PKGINFO` и `.cruor/FILES` (SHA-256);
   - установка и удаление пакетов в `--root` (для Stage 1/образов и живой системы);
   - проверка конфликтов файлов и циклических/недостающих зависимостей;
   - генерация локального индекса репозитория (`INDEX.json` / `REPO.idx`) и триггеры (`ldconfig`, `depmod`);
   - раннер сборки рецептов (`recipe.sh`) в режиме `source` и `repack`.
4. Написать unit/integration-тесты для `cruor-pkg` (упаковка, установка, апгрейд с заменой файлов, проверка конфликта, удаление без мусора).

### Критерии проверки
- `pytest` / `unittest` пакетного менеджера проходят на 100% без ошибок.
- `./cruor pkg build` собирает тестовый рецепт в `.cruor.tar.zst`, ставит его в тестовый `--root`, проверяет `FILES`/хеши и корректно удаляет.

---

## Этап 1. Кросс-бутстрап (Stage 0 → Stage 1) и чистый `chroot`
**Цель:** собрать собственный кросс-тулчейн с хоста и получить изолированный чистый `chroot` с базовыми инструментами CruorLinux, собранными уже в виде собственных пакетов.

### Задачи
1. Написать `scripts/stage0-toolchain.sh` (по модели LFS): `binutils` (pass 1), `gcc` (pass 1), `linux-headers`, `glibc` (64-bit; при подготовке multilib — и 32-bit sysroot), `libstdc++`.
2. Собрать временный Stage 1 (`m4`, `ncurses`, `bash`, `coreutils`, `diffutils`, `file`, `findutils`, `gawk`, `grep`, `gzip`, `make`, `patch`, `sed`, `tar`, `xz`, `zstd`, `binutils` pass 2, `gcc` pass 2) в изолированную папку `build/stage1`.
3. Реализовать rootless-вход в чистый `chroot` (`unshare -Ur -m -p -f`) с монтированием `/proc`, `/sys`, `/dev`, `/dev/pts` без влияния библиотек хоста.
4. Пересобрать базовый набор (`glibc`, `zlib-ng`/`zlib`, `zstd`, `OpenSSL`, `bash`, `coreutils`, `util-linux`, `eudev`, `runit`, `dhcpcd`, `python3` или standalone `cruor-pkg`) уже внутри чистого `chroot` в пакеты `.cruor.tar.zst`.

### Критерии проверки
- Внутри `chroot` команда `ldd /usr/bin/bash` и `readelf -l /usr/bin/bash` указывают строго на `/lib64/ld-linux-x86-64.so.2` (или `/usr/lib/...`) внутри rootfs, без ссылок на хост.
- Набор базовых `.cruor.tar.zst` пакетов полностью собирается в чистом `chroot` без ошибок и OOM.

---

## Этап 2. Ядро Linux, Btrfs-образ и первый старт в QEMU/KVM
**Цель:** загрузить собственную минимальную ОС в QEMU/KVM без `initramfs` прямо на корень Btrfs и зафиксировать базовый расход ОЗУ в голой TTY.

*(Предварительное требование на хосте перед запуском шага образа и QEMU: установить `qemu-base`, `edk2-ovmf`, `limine`, `bc`, `mtools`.)*

### Задачи
1. Сформировать конфиг ядра (`kernel/base.config` + `kernel/qemu.config`):
   - вшить `=y`: `BTRFS_FS`, `ZSTD`, `CRC32C`, `BLK_DEV_NVME`, `SATA_AHCI`, `VIRTIO_BLK`, `VIRTIO_PCI`, `VIRTIO_NET`, `ZRAM`, `TMPFS`, `DEVTMPFS`;
   - оставить модулями `=m`: `VIRTIO_GPU`, звук, USB/HID, сетевые карты, `nouveau` (резерв).
2. Написать базовые скрипты инициализации `runit` (`overlay/etc/runit/1`, `2`, `3`, `agetty-tty1..4`, `eudev`, `dhcpcd`), `/etc/fstab` с подтомами Btrfs (`@`, `@home`), конфигурацию `Limine`.
3. Реализовать `./cruor mkimage`: создание GPT-образа (FAT32 ESP через `mkfs.fat` + `mcopy` и `Limine` + Btrfs-раздел с subvolumes `@`, `@home`, `@snapshots` через `mkfs.btrfs --rootdir --subvol`) и установка базовых пакетов через `cruor-pkg --root`.
4. Реализовать `./cruor qemu` (запуск с KVM `-cpu host`, OVMF UEFI, `-m 512M` и тест-режим `-m 256M`, замер `free -m` и `ps` сразу после логина).

### Критерии проверки
- Система грузится в QEMU/KVM без `initramfs` в Btrfs subvolume `@` до приглашения входа `agetty` (`tty1`).
- Подключён Интернет в QEMU (`dhcpcd` получает IP, `curl`/`openssl` проходят проверку HTTPS).
- Снят реальный расход ОЗУ в голой консоли (цель: 20–40 МБ при тесте в 256–512 МБ VM).

---

## Этап 3. Полноценный локальный репозиторий, `iwd` (Wi-Fi) и тюнинг памяти (`zram`)
**Цель:** превратить загруженную систему в самодостаточную ОС с живым пакетным менеджером, Wi-Fi и оптимизацией памяти.

### Задачи
1. Настроить локальный репозиторий пакетов (HTTP/локальный диск в QEMU и внутри ОС) + команды `cruor-pkg update / install / remove / upgrade / check`.
2. Добавить рецепты и сервисы `runit` для `iwd` (Wi-Fi) и `ca-certificates`.
3. Внедрить сервис ранней инициализации `zram` (`zstd`, 25–50% от ОЗУ) и `/etc/sysctl.d/10-cruor-memory.conf`.
4. Добавить утилиты работы с Btrfs (`btrfs-progs`) и удобный ручной скрипт снятия снапшотов перед обновлениями (`cruor-snap`).

### Критерии проверки
- Внутри работающей QEMU-системы `cruor-pkg install <pkg>` и `cruor-pkg remove <pkg>` корректно ставят/удаляют пакет и обновляют БД.
- `zramctl` и `cat /proc/swaps` подтверждают активный сжатый `zram0` на `zstd`.
- Снятие и восстановление тестового Btrfs-снапшота `@snapshots` загружается через меню `Limine`.

---

## Этап 4. Графический слой (`Wayland` + `labwc` + звук + экран входа)
**Цель:** поднять лёгкую графическую сессию без `elogind` и `polkit`, сохранив нулевой оверхед в голой TTY.

### Задачи
1. Собрать и упаковать: `seatd` (+ `runit`-сервис), `dbus` (+ `runit`-сервис), `pam_rundir` (для `XDG_RUNTIME_DIR`), экран входа (`ly` или `greetd`).
2. Собрать графический стек: `wayland`, `wayland-protocols`, `libdrm`, `libinput`, `xkbcommon`, `pixman`, `cairo`/`pango`, `Mesa` (с драйвером `virtio-gpu` + `llvmpipe`/`NVK`), `wlroots` (с explicit sync), **`labwc`**, `xorg-xwayland`.
3. Собрать и настроить звук: `PipeWire`, `WirePlumber`, `pipewire-pulse`, `alsa-lib` — запуск **исключительно** из `~/.config/labwc/autostart` (или user-обёртки сессии).
4. Собрать базовый минимум утилит графики: лёгкий Wayland-терминал (например, `foot`), панель/лаунчер (например, `sfwbar`/`waybar`/`fuzzel`).

### Критерии проверки
- В голой TTY-консоли до входа в DM не запущены ни `labwc`, ни `PipeWire`, ни `Xwayland`.
- Экран входа запускает `labwc` на `seatd` от обычного пользователя без прав root.
- Внутри `labwc` работают мышь/клавиатура, звук через `PipeWire` и тестовое X11-окно через `XWayland`.
- Сняты замеры ОЗУ на уровне DM и внутри чистой сессии `labwc`.

---

## Этап 5. Поддержка `multilib` (`i686`), драйвер `NVIDIA RTX 3050`, `Chromium` и `Steam`
**Цель:** сделать основную `glibc`-редакцию пригодной для ежедневной работы и игр на реальном ПК (`i5-14400F` + `RTX 3050`).

### Задачи
1. Включить 32-bit `multilib` в тулчейне и собрать базовые `-32bit` пакеты в `/usr/lib32` (`glibc-32bit`, `gcc-libs-32bit`, `zlib-ng-32bit`, `openssl-32bit`, `libdrm-32bit`, `mesa-32bit`, `pipewire-32bit`, `alsa-lib-32bit`, X11-библиотеки для Steam).
2. Настроить сборку открытых модулей ядра **`nvidia-open`** под ядро CruorLinux + рецепт перепаковки **`nvidia-utils`** и **`nvidia-utils-32bit`** (EGL-Wayland, Vulkan ICD, X11/GLX).
3. Создать рецепты перепаковки (`pkgtype="repack"`) для **`chromium`** и **`steam`** (с проверкой всех runtime-зависимостей).
4. Добавить в ядро полный набор драйверов для реального железа (`i5-14400F`, NVMe, Ethernet/Wi-Fi материнской платы, USB/геймпады) и развернуть систему на реальный Btrfs-раздел ПК.

### Критерии проверки
- Система грузится на реальном железе (`i5-14400F` + `RTX 3050`) через `Limine` без `initramfs` в `labwc` с активным драйвером NVIDIA.
- Работают 64-bit и 32-bit Vulkan/OpenGL (`vulkaninfo`, `glxinfo` для 64 и 32 бит).
- `Chromium` воспроизводит видео с аппаратным ускорением и звуком через `PipeWire`.
- `Steam` запускается, логинится, запускает игру через `Proton` на RTX 3050 (без тиринга/мерцания в `XWayland`).

---

## Этап 6. Вторая редакция на `musl` (порт и контейнер совместимости)
**Цель:** собрать альтернативную сверхлёгкую редакцию на `musl` из той же кодовой базы рецептов.

### Задачи
1. Заполнить и активировать `profiles/musl-x86_64.env` (`TARGET_TRIPLET=x86_64-cruor-linux-musl`, `multilib=no`).
2. Провести кросс-бутстрап `musl` Stage 0/1 и пересобрать базовую систему (`runit`, `eudev`, `OpenSSL`, `bash`, `coreutils`, `dhcpcd`, `iwd`) с добавлением локальных патчей `patches/musl/` в рецепты.
3. Пересобрать графический стек (`seatd`, `dbus`, `Mesa` с **`NVK`/`nouveau`** + `virtio-gpu`, `wlroots`, `labwc`, `PipeWire`).
4. Реализовать рецепт и обёртку лёгкого изолированного **`glibc`-контейнера (`bubblewrap`)** с пробросом `/dev/dri`, Wayland-сокета и `PipeWire`-сокета для запуска `glibc`-программ и Steam.

### Критерии проверки
- `musl`-редакция грузится в QEMU/KVM и на железе (на `nouveau` + `NVK`), все бинарники базы слинкованы с `/lib/ld-musl-x86_64.so.1`.
- Внутри `labwc` на `musl` работает запуск тестового `glibc`-приложения (и Steam/игры на открытом стеке) через `bubblewrap`-контейнер.

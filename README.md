# CruorLinux

Минималистичный дистрибутив Linux, собираемый с нуля по кросс-бутстрап модели, с собственным пакетным менеджером `cruor-pkg`, кастомным тайловым окружением **`cruor-wm`** (Wayland / `wlroots 0.20`), **`labwc`** и гибридной политикой пакетов (своя компиляция основы + перепаковка тяжёлых и закрытых бинарников).

- **Основная редакция (`glibc-x86_64`):** `x86_64` + 32-bit `i686` multilib (`/usr/lib32`), ядро `Linux 6.18.70` (без `initramfs`, Btrfs + `zram` на `zstd`), `runit`, `eudev`, `iwd`, `cruor-wm` (`cruorwm` + `cruorbar` + 5 тёмных палитр `cruor-theme` + `fastfetch`), `labwc`, `PipeWire`, `Flatpak`, `NVIDIA Open 620.85.02` (`RTX 3050`), `Chromium` и `Steam`.
- **Удалённый репозиторий пакетов:** хостинг бинарных `.cruor.tar.zst` пакетов и `INDEX.json` через [GitHub Releases (`repo-glibc-x86_64`)](https://github.com/munumaJlu3m/CruorLinux/releases/tag/repo-glibc-x86_64) + поддержка `flatpak install flathub ...`.
- **Собственное окружение (`cruor-wm`):** отдельный репозиторий [`munumaJlu3m/cruor-wm`](https://github.com/munumaJlu3m/cruor-wm) (`cruorwm`, `cruorbar`, `cruor-theme`).
- **Будущая редакция (`musl-x86_64`):** профили и задел рецептов подготовлены в `profiles/musl-x86_64.env` для последующего порта с `bubblewrap`-контейнером (`cruor-compat`).

Документация:
- [ARCHITECTURE.md](ARCHITECTURE.md) — полная спецификация стека, расчёт ОЗУ, формат пакетов и шаблон рецепта.
- [ROADMAP.md](ROADMAP.md) — пошаговый план разработки.

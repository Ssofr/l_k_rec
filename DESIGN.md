# X96 Mini (S905W, gxl_p281_2g) — целевая система и план работ

Черновик для мозгового штурма. Статус: v0.2 (16.12.2026).

## 0. Принципы

- Ключевые решения принимает пользователь. Агент предлагает варианты с ценой каждого (что теряем / что получаем) — и не выбирает за пользователя.
- Оптимизация никогда не делается в ущерб функциональности. Режем только то, что явно не нужно и не может понадобиться.
- Каждый вырез из ядра/пакетов — отдельный пункт списка решений: что выключаем, что перестанет работать, сколько это даст (место/память/время).
- Сначала измеряем «до», потом меняем — и сравниваем цифры.
- Никаких личных данных в репозитории: ни паролей Wi-Fi, ни токенов, ни локальных путей.

## 1. База

| Что | Значение |
|---|---|
| SoC | Amlogic S905W, 4×Cortex-A53 (ARMv8-A, 64-бит в режиме AArch64), Mali-450 |
| RAM / eMMC | 2 ГБ / 16 ГБ (Android — НЕ трогаем, всегда можно вернуться) |
| Носитель системы | SD-карта 8 ГБ, serial `20240418000000`, 8165261312 байт |
| Wi-Fi | SSV6051P, SDIO, 2.4 ГГц (внешний DKMS-драйвер, вне mainline) |
| Прочее | HDMI, 2×USB, Ethernet 100M, IR-пульт |
| Загрузка | вендорный 32-бит u-boot в eMMC → `/boot/u-boot.ext` (u-boot-s905) → extlinux → ядро 6.18.x arm64 + `meson-gxl-s905w-p281.dtb` |
| Сборка | GitHub Actions, репо `Ssofr/otr` (public), `armbian/build@main`, `aml-s9xx-box` / `current` / `trixie` / minimal |
| Образ | Release asset `.img.xz` + `.sha` |

Текущее состояние: перезапуск сборки (run `49651875374`, job `152926611277`) в работе после
исправления провала apt с `linux-headers-current-meson64` (`INSTALL_HEADERS=yes`).
Главный непроверенный риск — соберётся ли DKMS-драйвер `ssv6051` под ядро 6.18.

Локальная сборка невозможна (на диске C: ~16 ГБ, нет Docker/WSL); весь конвейер — в GitHub Actions
(публичный репо = бесплатные раннеры, лимит 6 ч на job, полная сборка ~1.5–2 ч).

## 2. Цель (измеримая)

Мини-ПК на 2 ГБ ОЗУ с лёгким DE, Wi-Fi, аппаратным декодом видео, облачным диском через rclone.

| Метрика | Цель |
|---|---|
| ОЗУ в простое (IceWM + pcmanfm + сеть) | ≤ 350 МБ |
| Подкачка | только zram ≥ 1 ГБ (50 % ОЗУ, lz4/zstd), swap на SD запрещён |
| `/lib/modules` на карте | базовая линия → минус ≥ 60 % (цель < 100 МБ) |
| Строк в конфиге ядра | 4069 → ≤ 1800 |
| Запись на SD в простое | journald volatile, /tmp tmpfs, noatime, без swap |
| Wi-Fi | поднимается автоматически после настройки, `iw dev wlan0 scan` ок |
| Видео | H.264/H.265 1080p через V4L2 mem2mem (vdec) + lima; sw-декод как fallback |
| Воспроизводимость | пин `armbian/build` на коммит, sha256, в Release notes — версия ядра и коммит |
| QA | `qa.sh` собирает отчёт с железа: uname, lsmod, dmesg, free, iw, v4l2-ctl, thermals |

## 3. Фронт работ

### A. Ядро — «lean meson64»

Механизм (проверено по исходникам `armbian/build`):
- `userpatches/linux-meson64-current.config` — фреймворк берёт его вместо стокового
  (`lib/functions/compilation/kernel-config.sh`, `prepare_kernel_config_core_or_userpatches`).
- Либо extension `userpatches/extensions/*.sh` + хук `custom_kernel_config`
  (`kernel_config_set_n/m/y`), если нужны правила вместо файла.

Политика: `# CONFIG_X is not set` всему, что не нужно борту p281; `=y` — только то, что нужно
до rootfs (MMC/SDIO, ext4, pinctrl, clk, reset, regulator, watchdog, простые консоли);
остальное — `=m`, если вообще нужно.

Что предлагаю вырезать (в стоковом конфиге `linux-meson64-current.config` 4069 строк: 741 `=y`, 3287 `=m`).
Каждая строка — отдельное решение; «цена» = что перестанет работать, если понадобится:

| Что вырезаем | Цена (что перестанет работать) | Выигрыш |
|---|---|---|
| PCIe-хосты: THUNDER_PEM/ECAM, XGENE, HISI, KIRIN, PCI_ENDPOINT_TEST, PCI_MESON | PCIe-устройства на этой плате (их нет физически) | ~КБ ядра, чистота |
| SATA/AHCI, SCSI/SAS (HISI_SAS, LIBATA), FibreChannel, RAID | SATA-диски/RAID (разъёмов SATA нет) | десятки модулей |
| Серверные NIC (Mellanox, Intel, Emulex, ...) | ничего на этой плате | десятки модулей |
| USB-сетевые (CATC, PEGASUS, RTL815x, ...) | USB-Ethernet адаптеры, USB-tethering с телефона | ~30 модулей |
| DVB-тюнеры (сотни опций), видео-захват (GO7007 и пр.) | USB ТВ-тюнеры, карты захвата | сотни модулей |
| SoC-звук/машины чужих плат (rk, sunxi, tegra, qcom...) | ничего на этой плате | десятки модулей |
| Wi-Fi/BT драйверы всех вендоров (кроме cfg80211/mac80211) | USB/PCI Wi-Fi адаптеры других производителей | сотни модулей |
| GPU-драйверы чужих SoC (etnaviv, msm, panfrost, ...) | ничего на этой плате (нами нужен lima + drm-meson) | десятки модулей |
| Лишние ФС (btrfs, xfs, ocfs2, gfs2, ...; cifs/nfs — отдельно) | монтирование таких ФС (сетевые шары — отдельный вопрос) | десятки модулей |
| Лишние крипто-алгоритмы | экзотические шифры (AES/SHA256 остаются) | КБ |
| USB-гаджеты (multigadget, mass storage, ...) | USB-tethering «приставка как устройство» | ~15 модулей |

Что точно остаётся (проверено по dts и железу):
`PINCTRL_MESON*`, `COMMON_CLK_MESON*`, `MESON_GX_MMC`/`DW_MMC`, `DWMAC_MESON`+`STMMAC_ETH`,
`USB_DWC2`, `USB_DWC3`+`PHY_MESON_GXL`, `IR_MESON`+`RC_CORE`, `MESON_THERMAL`, `CPU_FREQ_DT`,
`DRM_MESON`, `DRM_LIMA`, `DRM_FBDEV_EMULATION`, `SND_SOC_MESON_GX`/HDMI-кодек,
`VIDEO_MESON_VDEC` (+`V4L2_MEM2MEM_DEV`), `CFG80211`+`MAC80211`, `ZRAM`+`ZSMALLOC`+`CRYPTO_LZ4/ZSTD`,
`NF_TABLES`, `EXT4_FS`+`VFAT_FS`+`EXFAT_FS`+`FUSE_FS`, `USB_HID`, `INPUT_EVDEV`, `WATCHDOG`.

Приёмка: `olddefconfig` без предупреждений; образ грузится; `dmesg | grep -iE 'error|fail'` чист;
все устройства (SD, Wi-Fi, USB, HDMI, звук, Ethernet) на месте; размер `/lib/modules` и число опций — в отчёт.

**Честно про ОЗУ:** вырезание даст место на SD и время сборки/обновлений. Встроенные (`=y`)
PCI/SCSI-хосты — это единицы–сотни КБ, не мегабайты. Реальная экономия ОЗУ — в пункте B.
Кроме того: x86-драйверов в arm64-ядре нет вообще — их просто не существует.

### B. ОЗУ и ресурс SD (главный выигрыш)

- zram-tools: 50 % RAM, lz4 (или zstd), `vm.swappiness=150`, swap на SD убрать;
- systemd: выключить лишние юниты, `systemd-analyze blame` — отчёт «до/после»;
- journald volatile (уже), `/tmp` tmpfs (уже), noatime;
- rclone: VFS-кэш на tmpfs с лимитом или на второй USB-носитель;
- earlyoom / systemd-oomd — чтобы не вешать систему при OOM;
- решение по сети: оставить NetworkManager (проще с nmtui/armbian-config) или systemd-networkd+iwd (легче).

### C. Wi-Fi SSV6051P

- Риск №1: компиляция DKMS-драйвера под 6.18. Если сыпется — портировать (API 5.x→6.x), фиксить в репо;
- Проверки: модуль грузится, прошивка на месте, cfg (HT/AMPDU off, slow clock), `iw dev wlan0 scan`,
  подключение, скорость;
- Пароль Wi-Fi в репозиторий не кладём — настраивается на устройстве (`nmtui`/`armbian-config`);
- План Б: USB Wi-Fi донгл.

### D. Видео и GPU

- Ядро: `drm-meson` (HDMI), `lima` (Mali-450), `meson-vdec`; прошивки декодера из `armbian-firmware`;
- Userspace: mesa (lima), mpv, ffmpeg; тест H.264/H.265 1080p, замер CPU % — цель `v4l2request`,
  fallback — программный декод (A53×4 H.264 тянет);
- IceWM — X11 поверх modesetting/lima.

### E. Пользовательский слой

- Уже собирается: minimal + `icewm pcmanfm rclone iw`;
- Добавить: `xorg`+`xinit` (сейчас X-сервера для IceWM нет), шрифты, терминал, `mpv ffmpeg`,
  `udisks2` (опц.), `curl jq htop lm-sensors` (опц.);
- rclone: systemd unit для mount (`--vfs-cache-mode writes`, кэш на tmpfs), настраивается пользователем;
- Первый логин: armbian-firstlogin (root / 1234, затем свой пароль и пользователь).

### F. Конвейер сборки

- Пин `armbian/build` на тег/коммит вместо `@main`;
- Именование релиза: `x96mini-ssv6051p` + дата + короткий SHA; sha256; Release notes с версией ядра и списком изменений;
- Ускорение: полная сборка ~2 ч; при необходимости — кэш ccache/артефактов через Actions cache;
- В CI после сборки: проверки образа в loop-mount (наличие файлов, `dpkg-query`, `bash -n`, конфиг ядра);
- Ветка ядра: `current` (6.18.x).

### G. QA на железе (на пользователе)

- `qa.sh` → отчёт (uname, lsmod, dmesg, free, df, iw, v4l2-ctl, systemd-analyze, thermals);
- чек-лист: boot → логин → Wi-Fi → звук → HDMI → USB → Ethernet → декод → rclone;
- suspend на боксах часто не работает — исключаем.

## 4. Порядок работ

1. Дождаться текущей сборки → по команде прошить → проверить базу (Wi-Fi, DE, звук).
2. Снять метрики «до»: RAM, `/lib/modules`, `dmesg`, `systemd-analyze`.
3. Lean-ядро: v1 (безопасные вырезы) → сборка → QA → v2 (агрессивнее) → …
4. ОЗУ-тюнинг, zram, rclone unit.
5. Видеодекод.
6. Полировка: пины, релизы, документация.

## 5. Развилки (решить)

1. **Браузер**: нужен? Если да — какой (тяжёлые на 2 ГБ; кандидаты — Falkon/BadWolf/NetSurf)?
2. **Облако**: какой провайдер для rclone и как монтируем (systemd-сервис, точка `/mnt/cloud`)?
3. **Агрессивность lean-ядра**: safe-first (2–3 итерации) или сразу максимальный вырез?
4. **Ethernet**: есть ли провод для первичной настройки (до Wi-Fi) — или только Wi-Fi?
5. **Пульт IR / USB-tethering / аналоговое звуко 3.5 мм**: нужны? По умолчанию вырезаю, если нет.

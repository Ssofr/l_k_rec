# X96 Mini (S905W, gxl_p281_2g) — целевая система и план работ

Черновик для мозгового штурма. Статус: v0.2 (16.12.2026).

## 0. Принципы

- Ключевые решения принимает пользователь. Агент предлагает варианты с ценой каждого (что теряем / что получаем) — и не выбирает за пользователя.
- Оптимизация никогда не делается в ущерб функциональности. Режем только то, что явно не нужно и не может понадобиться.
- Каждый вырез из ядра/пакетов — отдельный пункт списка решений: что выключаем, что перестанет работать, сколько это даст (место/память/время).
- Сначала измеряем «до», потом меняем — и сравниваем цифры.
- Никаких личных данных в репозитории: ни паролей Wi-Fi, ни токенов, ни локальных путей.

## 0a. Решения пользователя (16.12.2026)

- **Совместимость важнее экономии**: сохраняем поддержку USB-устройств (включая подключаемые через
  переходники/адаптеры), ИК-пульта, медиа-кодеков, графики, SD-карт — всё, что потенциально может
  понадобиться даже в крайних случаях.
- **Браузер**: Falkon.
- **Облако**: rclone-монтирование в `/mnt/cloud`; опции добавим позже, провайдер настраивается на устройстве.
- **Темп**: сразу максимальный вырез, но каждое спорное решение принимает пользователь (опросники).
- **Первый запуск**: настройка Wi-Fi при первом запуске → драйвер SSV6051P обязан работать.
- **Звук**: HDMI обязателен + поддержка аналогового выхода через переходники (оставляем).
- **Ядро, блок 1** ✅ вырезать PCI/PCIe (11), SATA/AHCI (4), SCSI/SAS/UFS/RAID (9).
- **Ядро, блок 2** ✅ вырезать серверные PCI-NIC, чужие GPU, 60 DSI-панелей/мостов, 170+ SND_SOC чужих SoC.
- **Ядро, блок 3** ✅ оставить всю USB-периферию: USB-Net (29), чужие Wi-Fi/BT (91+35), DVB (57), USB-гаджеты (40).
- **Ядро, блок 4** ✅ оставить популярные ФС (btrfs/xfs/f2fs/ntfs3/iso9660/udf) + cifs/nfs.
- **Прошивки** ✅ РЕШЕНО: оставить все Wi-Fi/BT-прошивки (157 МБ из 524), вырезать Qualcomm/Snapdragon `qcom/`, чужие GPU/DSP/медиа (`adsp.*`, nvidia, arm/mali, powervr, vpu, video, novatek, cnm, imx, rockchip, s5p-mfc), мелочь (cirrus, awinic, edid, rtl_nic) — 367 МБ. Причина: любые USB-донглы, хабы, BT-мыши/клавиатуры должны работать. См. §5 п.1.
- **Сетевой стек** ✅ NetworkManager (nmtui/armbian-config).
- **zram** ✅ 50 % RAM (1 ГБ), lz4.
- **Автообновления** ✅ выключены, обновлять вручную.
- **Ветка ядра** ✅ current 6.18.x.
- **Первый вход** ✅ стандартный armbian-firstlogin.
- **Хранение и диски** ✅ поддержка SD-карт (MMC/SDIO + exfat/vfat) и CD/DVD (USB-приводы: SCSI core =y, `BLK_DEV_SR`, iso9660, udf) сохраняется. В блоке 1 режем только SCSI-контроллеры (SAS/UFS/RAID/FC), сам `CONFIG_SCSI` и `usb-storage`/`UAS` остаются.
- **ПО (ТЗ пользователя)** ✅ Falkon; Thunar (лёгкий файловый менеджер); клиент поверх APT (предложены synaptic + gdebi); лёгкие функциональные редакторы текста; полная поддержка русского языка; штатные инструменты Armbian (armbian-config, zram, tmpfs /tmp, APT); htop; утилиты «как из коробки», без тяжёлого софта.
- **ПО (предложение агента, на утверждение)**: см. §5 п.2.

## 1. База

| Что | Значение |
|---|---|
| SoC | Amlogic S905W, 4×Cortex-A53 (ARMv8-A, 64-бит в режиме AArch64), Mali-450 |
| RAM / eMMC | 2 ГБ / 16 ГБ (Android — НЕ трогаем, всегда можно вернуться) |
| Носитель системы | SD-карта 8 ГБ, serial `20240418000000`, 8165261312 байт |
| Wi-Fi | SSV6051P, SDIO, 2.4 ГГц (внешний DKMS-драйвер, вне mainline) |
| Прочее | HDMI, 2×USB, Ethernet 100M, IR-пульт |
| Загрузка | вендорный 32-бит u-boot в eMMC → `/boot/u-boot.ext` (u-boot-s905) → extlinux → ядро 6.18.x arm64 + `meson-gxl-s905w-p281.dtb` |
| Сборка | GitHub Actions, репо `Ssofr/l_k_rec` (public; рабочее, `Ssofr/otr` — старая площадка), `armbian/build@main`, `aml-s9xx-box` / `current` / `trixie` / minimal |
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
  `falkon` (браузер, по решению пользователя), `udisks2` (опц.), `curl jq htop lm-sensors` (опц.);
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

## 5. Прошивки — итог (решено 16.12)

Исходный пакет `armbian-firmware` 26.11.6: 524 МБ, 1125 файлов. Решение: **оставить все Wi-Fi/BT-прошивки** (157 МБ, 636 файлов), **вырезать 367 МБ** (489 файлов):
- `qcom/` — 324.6 МБ (Snapdragon SoC: adsp, gpu, venus);
- чужие GPU/DSP/медиа — 42.4 МБ: `adsp.*`, `nvidia/`, `arm/`, `powervr/`, `vpu/`, `video/`, `novatek/`, `cnm/`, `imx/`, `rockchip/`, `s5p-mfc`;
- мелочь: `cirrus/`, `awinic/`, `edid/`, `rtl_nic/`.

Остаётся (157 МБ): iwlwifi + intel 19.7, ath10k/11k/12k 50.3, rkwifi 18.5, brcm 13.7, mediatek 15.4,
rtw89 7.3, aic8800 6.3, updates 6.1 (regulatory + ath11k), uwe562x/ap62xx/seekwave/qca/ti/cypress/xr819/airoha ~12,
rtw88/rtlwifi/rtl_bt/rtlbt/RTL8192SU ~3.3, `meson/` 0.55, `ssv*` 0.12, корневые fw_bcm*/hcd/iwlwifi 20.7, LICENSES.
Причина консервативного выбора: любые USB-донглы, хабы, BT-мыши/клавиатуры должны работать.

## 6. Список ПО на утверждение
   (сверх уже согласованного: icewm+pcmanfm, Xorg/xinit, falkon, mpv/ffmpeg, rclone, iw, NM, armbian-config)
   - файловый менеджер: `thunar` + `gvfs`/`gvfs-backends` + `udisks2` (+`tumbler` превью);
   - APT-GUI: `synaptic` + `gdebi` (установка .deb);
   - редакторы: `mousepad` (простой) + `geany` (функциональный) + консольные `nano`, `vim-tiny`, `mc`;
   - терминал: `lxterminal`;
   - просмотр: `gpicview` (изображения), `qpdfview` (PDF, опц.);
   - архивы: `xarchiver` + `unzip` + `p7zip-full` + `unrar-free`;
   - утилиты: `htop` ✅, `mc`, `ncdu`, `usbutils`, `pciutils`, `lm-sensors`, `rsync`, `curl`, `wget`, `jq`, `scrot`, `arandr` (экраны), `alsa-utils`;
   - русский: `locales` + генерация `ru_RU.UTF-8`, `console-setup` (кириллица в консоли), `xkb-data` (раскладка ru), шрифты `fonts-dejavu-core` + `fonts-liberation2`;
   - `xdg-user-dirs` (папки пользователя).
   Не ставим: LibreOffice, GIMP, Thunderbird и прочее тяжёлое.

## 7. Репозиторий

Решено: весь проект перенесён в **`Ssofr/l_k_rec`** (токен с RW выдан на него). `Ssofr/otr` — старая площадка, не используется.

## 8. Сборка v1 (16.12.2026) — результат

- run `49676251962` (l_k_rec, commit `66de325`): success за 1 ч 01 мин (23:41 → 00:42Z).
- Артефакт: `Armbian-unofficial_26.11.10_Aml-s9xx-box_trixie_current_6.18.68_minimal.img.xz` — 653.69 MiB (685 434 672 B),
  sha256 `50863874dc07f403f0e8b02cf340aade40697a0bc3a8202baa06fb385c7ec269`;
  образ 3996 MiB (rootfs 2555 MiB + boot 512 MiB), `.img` = 4 190 109 696 B.
- Лог подтверждает: «Using kernel config provided by user [userpatches/linux-meson64-current.config]»;
  DKMS ssv6051 собран и установлен (`/lib/modules/6.18.68-current-meson64/updates/dkms/ssv6051.ko`);
  `customize-image.sh finished`. Встроенный config: 2106 `=y` / 1748 `=m` (сток 741 / 3287),
  CONFIG_PCI/SATA/XEN/IIO/MFD — отсутствуют.
- Залито на SD (serial `20240418000000`, 8 166 309 888 B): 4 190 109 696 B за 893 с (~4.7 МБ/с, картридер USB2),
  sha256 первых и последних 32 MiB совпали; лог `output/flash.log`.
- Исправлено на карте вручную: стоковый extlinux.conf содержит строку `  fdt ...p212.dtb` (нижний регистр),
  старый sed дописал вторую строку `FDT ...p281.dtb`. Оставлена одна строка `  fdt ...p281.dtb`;
  в `customize-image.sh` sed/проверка теперь регистронезависимые (применить со следующей сборки).
- Замечания на следующий билд: (1) добавлен `apt-get clean` (в образе оставался кэш /var/cache/apt/archives);
  (2) генератор конфига трогал int-опцию `SATA_MOBILE_LPM_POLICY=0` → безвредный warning olddefconfig (поправить:
  заменять только `=y`/`=m`); (3) rootfs 2555 MiB > оценки tmpfs 2300 (норма).

## 9. Чёрный экран при первом запуске (16.12.2026) — разбор и план

**Главная причина (найдена):** `u-boot.ext` в образе был скопирован из `u-boot-s905` (это GXBB / S905-non-X),
а у нас S905W = GXL: по инструкции Armbian для s905w нужен `u-boot-s905x-s912`. С чужим chainloader
плата виснет до ядра — на HDMI чёрный экран. Исправлено: в `customize-image.sh` теперь `u-boot-s905x-s912`;
на карте достаточно заменить `/boot/u-boot.ext` (пересборка не нужна).

**Вторая вероятная причина (процедура):** для aml-s9xx-box первый запуск с «чистого» Android делается
методом toothpick — зажать кнопку Reset (в AV-разъёме) и подать питание; вендорный u-boot выполнит
`aml_autoscript` с SD (ставит переменные окружения в eMMC и перезагружается), затем `s905_autoscript`
загрузит `u-boot.ext` и `extlinux.conf`. Без этого бокс остаётся на eMMC/Android.

**План:**
1. Без пересборки: заменить `u-boot.ext` на карте на `u-boot-s905x-s912` (сверить sha256), убедиться, что в
   `extlinux.conf` одна строка `fdt …meson-gxl-s905w-p281.dtb`, перезапустить с toothpick.
2. Если по-прежнему чёрный: диагностика без экрана — (а) Ethernet в роутер + искать IP (DHCP), ssh 22;
   (б) USB-клавиатура: CapsLock LED (живёт ли ядро); (в) USB-UART 3.3V на UART-пады (лог с 0-й секунды).
3. Откат, если загрузилось, но что-то не так / нужен чистый baseline: сборка **без lean-конфига** —
   удалить `userpatches/linux-meson64-current.config` (ядро станет стоковым 6.18), остальное (софт, прошивки, DKMS)
   оставить как есть. Загрузится → виноват вырез конфига → вернуть конфиг и вернуть блоками (A: media/snd/drm/touch,
   B: iio/hwmon/mfd/rtc/regulator/gpio/battery, C: fs, D: netproto, E: soc/clk/spi/i2c/serial/phy, F: прочее)
   до восстановления загрузки; зафиксировать минимально необходимый набор вырезов.
4. После любого изменения — фиксировать результат в этом разделе.

## 10. Причина чёрного экрана найдена (17.12.2026): потерянные PINCTRL/REGULATOR/CMA

Проба (`Actions → Kernel config probe`, run 49887150276): defconfig-файл Armbian
(`config/kernel/linux-meson64-current.config`, 4069 строк) — это **savedefconfig**, т.е. он
полагается на Kconfig-defaults. Полный стоковый `.config` (olddefconfig от defconfig) содержит
PINCTRL=y, REGULATOR=y, CMA=y, REALTEK_PHY=m и др. **Наш lean v1 был получен правкой defconfig-файла**:
после вырезания 1891 опции olddefconfig «посыпал» зависимые группы — и вместе с мусором выпали
`CONFIG_PINCTRL` (и `PINCTRL_MESON_GXL`), `CONFIG_REGULATOR` (+FIXED_VOLTAGE/GPIO/PWM),
`CONFIG_CMA`/`DMA_CMA`, `REALTEK_PHY` и др. Без pinctrl/регуляторов/CMA ядро не поднимает
дисплей/периферию → чёрный экран (в логе сборки v1 это видно: `# CONFIG_PINCTRL is not set`).

**Исправление (v2):** новый `userpatches/linux-meson64-current.config` (коммит 7df99fa) построен
от **полного стокового .config** (11581 строка из olddefconfig пробы): в нём явно прописаны все
значения, а вырезаны ровно 1891 символ из нашего cut-листа (children отваливаются сами).
Проба v2 (run 49887745354) подтвердила: PINCTRL=y, PINCTRL_MESON_GXL=y, REGULATOR=y,
REGULATOR_FIXED_VOLTAGE=y, CMA=y, DMA_CMA=y, REALTEK_PHY=m, MMC_MESON_GX=y, DRM_MESON=y,
SERIAL_MESON=y, GPIO_SYSFS=y, ZRAM=m, THERMAL=y; enabled 3996 из 6873 (сток).

Заодно: в `customize-image.sh` ранее уже поправлен u-boot.ext на u-boot-s905x-s912 (см. §9),
fdt-строка и `apt-get clean`; правка конфига `SATA_MOBILE_LPM_POLICY` больше не нужна —
в full-конфиге int-опции не трогаются (правило применяется только к =y/=m).

Дальше: пересборка образа (run после коммита 7df99fa) → заливка → toothpick.

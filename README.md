# X96 Mini (S905W, gxl_p281_2g) — lean Armbian Trixie

Кастомный образ Armbian для X96 Mini (S905W, 2 ГБ RAM, eMMC-Android не трогаем, грузимся с SD).
Собирается в GitHub Actions (`armbian/build@v26.11.0-trunk.166`), репозиторий `Ssofr/l_k_rec`.

## Что внутри

- `aml-s9xx-box`, Debian Trixie, minimal; ядро `current` 6.18.x (arm64), **lean-конфиг**:
  `userpatches/linux-meson64-current.config` — вырезано ~1900 опций (PCI/PCIe, SATA/AHCI,
  SCSI-контроллеры, серверные NIC, чужие GPU/панели/SND_SOC, чужие SoC, XEN/VIRTIO, тесты ядра и пр.);
  оставлены все USB-драйверы (сеть, Wi-Fi/BT, DVB, звук, последовательные, гаджеты), все Wi-Fi/BT-драйверы,
  популярные ФС (ext4/vfat/exfat/ntfs3/btrfs/xfs/f2fs/iso9660/udf/nfs/cifs/squashfs/fuse/overlay/autofs).
  Подробности решений — `DESIGN.md`.
- Прошивки: `armbian-firmware` почищен от чужих SoC (Qualcomm, GPU/DSP/медиа, мелочь) — оставлены все Wi-Fi/BT.
- SSV6051P Wi-Fi: DKMS-драйвер (собирается в образ под ядро образа), прошивка и cfg на месте,
  модуль грузится в boot (`/etc/modules-load.d/ssv6051.conf`).
- FDT `meson-gxl-s905w-p281.dtb`, `u-boot.ext` из `u-boot-s905x-s912` (GXL chainload вендорного u-boot; для S905W именно s905x-s912, не s905). Первый запуск на «чистом» Android — методом toothpick (кнопка Reset в AV-разъёме при подаче питания).
- Софт: IceWM + pcmanfm, Xorg; Falkon; Thunar + gvfs + udisks2; synaptic + gdebi;
  mousepad, geany, mc, nano, vim; lxterminal; gpicview, qpdfview; xarchiver; htop, ncdu,
  usbutils, pciutils, lm-sensors, rsync, curl, wget, jq, scrot, arandr, alsa-utils; mpv + ffmpeg;
  v4l-utils, mesa-utils; rclone; iw; NetworkManager; armbian-config.
- Русский: сгенерирован `ru_RU.UTF-8`, консоль/иксы: раскладка `us,ru`, переключатель `Alt+Shift`,
  шрифты DejaVu/Liberation.
- SD-долговечность: journald volatile, `/tmp` tmpfs (512M), zram swap 50 % RAM lz4
  (`armbian-zram-config`), `vm.swappiness=100`, без swap на SD.
- Автообновления выключены (ручное обновление).
- rclone: шаблон юнита `/etc/systemd/system/rclone-cloud.service` (выключен; вписать `REMOTE_NAME:`
  и `rclone config` для root, затем `systemctl enable --now rclone-cloud`), точка `/mnt/cloud`.
- При входе в tty1 запускается X (IceWM); для root/нового пользователя `/etc/skel/.xinitrc`.
- `/usr/local/sbin/qa.sh` — быстрый отчёт о железе в `/root/qa-report.txt`.

## Первый запуск

1. Прошить `.img.xz` (`flash-card.ps1` — только для карты с serial 20240418000000, 8 ГБ).
2. Вставить SD в приставку; первый вход: root / 1234 (armbian-firstlogin) — сменить пароль,
   создать пользователя, выбрать локаль/таймзону; Wi-Fi настроить в мастере или `nmtui` (NetworkManager).
3. После входа: `sudo bash /usr/local/sbin/qa.sh` и прислать `/root/qa-report.txt`.

## Сборка

Actions → `Build X96 Mini Armbian` → Run workflow (workflow_dispatch). Артефакт — Release
`.img.xz` + `.sha`. Полная сборка ~1.5–2 ч.

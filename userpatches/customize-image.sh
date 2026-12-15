#!/bin/bash
# Runs inside the target rootfs at image build time.
set -e
export DEBIAN_FRONTEND=noninteractive

# Headers are baked into the image by INSTALL_HEADERS=yes in config-p281mini.conf,
# so DKMS builds against the exact kernel this image ships (not the apt-repo one).
apt-get update
apt-get install -y --no-install-recommends \
  build-essential dkms \
  armbian-firmware \
  icewm pcmanfm rclone iw
rm -rf /var/lib/apt/lists/*

# SSV6051P driver (DKMS, with -DSDIO_USE_SLOW_CLOCK and HT/AMPDU disabled).
mkdir -p /usr/src/ssv6051-1.0
cp -a /tmp/overlay/ssv6051-1.0/. /usr/src/ssv6051-1.0/
dkms add -m ssv6051 -v 1.0
dkms build -m ssv6051 -v 1.0
dkms install -m ssv6051 -v 1.0

install -m 644 /tmp/overlay/firmware/ssv6051-sw.bin /lib/firmware/ssv6051-sw.bin
install -m 644 /tmp/overlay/firmware/ssv6051-wifi.cfg /lib/firmware/ssv6051-wifi.cfg
printf 'ssv6051\n' > /etc/modules-load.d/ssv6051.conf

# Our board is gxl_p281_2g, not the board file's default p212.
EXTLINUX=/boot/extlinux/extlinux.conf
if [ -f "$EXTLINUX" ]; then
  sed -i -E 's|^FDT[ =].*|FDT /dtb/amlogic/meson-gxl-s905w-p281.dtb|' "$EXTLINUX"
  grep -q '^FDT ' "$EXTLINUX" || echo 'FDT /dtb/amlogic/meson-gxl-s905w-p281.dtb' >> "$EXTLINUX"
else
  echo "WARNING: $EXTLINUX missing" >&2
fi

# aml-s9xx-box chainloads the vendor u-boot in eMMC.
if [ -f /boot/u-boot-s905 ] && [ ! -e /boot/u-boot.ext ]; then
  cp /boot/u-boot-s905 /boot/u-boot.ext
fi

# Reduce writes to the boot SD card.
mkdir -p /etc/systemd/journald.conf.d
printf '[Journal]\nStorage=volatile\n' > /etc/systemd/journald.conf.d/volatile.conf
grep -q '^tmpfs /tmp ' /etc/fstab || \
  printf 'tmpfs /tmp tmpfs defaults,noatime,mode=1777 0 0\n' >> /etc/fstab

echo "x96mini customize-image.sh finished"

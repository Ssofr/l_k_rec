#!/bin/bash
# Runs inside the target rootfs at image build time.
set -e
export DEBIAN_FRONTEND=noninteractive

# The published image ships 6.18.64; the apt repo serves 6.18.67 with matching
# headers. Install both so DKMS builds against the kernel that will actually boot.
apt-get update
apt-get install -y --no-install-recommends \
  build-essential dkms \
  linux-headers-current-meson64 \
  linux-image-current-meson64 \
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

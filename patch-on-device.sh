#!/bin/bash
# Fallback: run on a booted Armbian aml-s9xx-box image (trixie minimal).
# Usage: sudo bash patch-on-device.sh
set -e
export DEBIAN_FRONTEND=noninteractive

echo "== current kernel: $(uname -r)"
apt-get update
apt-get install -y --no-install-recommends \
  build-essential dkms linux-headers-current-meson64 \
  linux-image-current-meson64 armbian-firmware iw

SRC=/opt/ssv6051-source
mkdir -p "$SRC" /lib/firmware
cp -a /tmp/ssv6051-1.0/. "$SRC/" 2>/dev/null || true
# If files were copied to /root/ssv6051-1.0 instead:
[ -f "$SRC/Makefile" ] || { mkdir -p "$SRC"; cp -a /root/ssv6051-1.0/. "$SRC/"; }
cp "$SRC/firmware/ssv6051-wifi.cfg" /lib/firmware/ssv6051-wifi.cfg
cp "$(dirname "$0")/firmware/ssv6051-sw.bin" /lib/firmware/ssv6051-sw.bin

sed -i 's|^firmware_path = .*|firmware_path = /lib/firmware/|' /lib/firmware/ssv6051-wifi.cfg
sed -i 's|^hw_cap_ht = .*|hw_cap_ht = off|; s|^hw_cap_ampdu_rx = .*|hw_cap_ampdu_rx = off|; s|^hw_cap_ampdu_tx = .*|hw_cap_ampdu_tx = off|' /lib/firmware/ssv6051-wifi.cfg

mkdir -p /usr/src/ssv6051-1.0
cp -a "$SRC/." /usr/src/ssv6051-1.0/
dkms add -m ssv6051 -v 1.0
dkms build -m ssv6051 -v 1.0
dkms install -m ssv6051 -v 1.0
printf 'ssv6051\n' > /etc/modules-load.d/ssv6051.conf

echo "== reboot needed, then check: lsmod | grep ssv6051; iw dev wlan0 scan"

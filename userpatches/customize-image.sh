#!/bin/bash
# Runs inside the target rootfs at image build time (chroot).
# X96 Mini (S905W, gxl_p281_2g) - lean Armbian Trixie image.
set -e
export DEBIAN_FRONTEND=noninteractive

echo "== [x96mini] apt install userland"
apt-get update
apt-get install -y --no-install-recommends \
  build-essential dkms \
  xserver-xorg xinit x11-xserver-utils x11-xkb-utils xkb-data \
  icewm pcmanfm \
  falkon \
  thunar gvfs gvfs-backends udisks2 tumbler \
  synaptic gdebi \
  mousepad geany mc vim-tiny nano \
  lxterminal \
  gpicview qpdfview \
  xarchiver unzip p7zip-full unrar-free \
  htop ncdu usbutils pciutils lm-sensors rsync curl wget jq scrot arandr alsa-utils \
  mpv ffmpeg v4l-utils mesa-utils \
  rclone iw \
  locales console-setup fonts-dejavu-core fonts-liberation2 \
  xdg-user-dirs \
  armbian-config armbian-firmware
rm -rf /var/lib/apt/lists/*
apt-get clean

echo "== [x96mini] unattended upgrades off (manual updates only)"
apt-get purge -y unattended-upgrades >/dev/null 2>&1 || true
systemctl mask --force apt-daily.timer apt-daily.service apt-daily-upgrade.timer \
  apt-daily-upgrade.service unattended-upgrades.service >/dev/null 2>&1 || true

echo "== [x96mini] firmware trim: keep all Wi-Fi/BT firmware, drop alien SoC blobs"
if [ -d /lib/firmware ]; then
  (
    cd /lib/firmware
    rm -rf qcom nvidia arm powervr vpu video novatek cnm imx rockchip cirrus awinic edid rtl_nic
    rm -f adsp.* adsp_dtb.* s5p-mfc-*.fw eagle_fw_*.bin v4l-coda*.bin
  )
fi

echo "== [x96mini] zram swap 50% RAM, lz4 (armbian-zram-config) + no disk swap"
cat > /etc/default/armbian-zram-config <<'EOF'
ENABLED=true
SWAP=true
ZRAM_PERCENTAGE=50
SWAP_ALGORITHM=lz4
SWAP_PRIORITY=5
EOF
systemctl enable armbian-zram-config.service >/dev/null 2>&1 || true
sed -i '/[[:space:]]swap[[:space:]]/d' /etc/fstab
printf 'vm.swappiness=100\n' > /etc/sysctl.d/99-zram.conf

echo "== [x96mini] Russian locale + keyboard layout (us,ru; Alt+Shift)"
sed -i -E 's/^# *ru_RU.UTF-8 UTF-8/ru_RU.UTF-8 UTF-8/' /etc/locale.gen
locale-gen >/dev/null 2>&1 || true
cat > /etc/default/keyboard <<'EOF'
XKB_MODEL="pc105"
XKB_LAYOUT="us,ru"
XKB_VARIANT=","
XKB_OPTIONS="grp:alt_shift_toggle"
EOF

echo "== [x96mini] SSV6051P Wi-Fi driver (DKMS, SDIO_USE_SLOW_CLOCK)"
mkdir -p /usr/src/ssv6051-1.0
cp -a /tmp/overlay/ssv6051-1.0/. /usr/src/ssv6051-1.0/
KV=$(ls /lib/modules | head -n1)
echo "   kernel: $KV"
dkms add -m ssv6051 -v 1.0
dkms build -m ssv6051 -v 1.0 -k "$KV"
dkms install -m ssv6051 -v 1.0 -k "$KV"
install -m 644 /tmp/overlay/firmware/ssv6051-sw.bin /lib/firmware/ssv6051-sw.bin
install -m 644 /tmp/overlay/firmware/ssv6051-wifi.cfg /lib/firmware/ssv6051-wifi.cfg
printf 'ssv6051\n' > /etc/modules-load.d/ssv6051.conf

echo "== [x96mini] boot: p281 dtb + vendor u-boot chainload (u-boot.ext)"
EXTLINUX=/boot/extlinux/extlinux.conf
if [ -f "$EXTLINUX" ]; then
  # the stock line is lowercase and indented ("  fdt /dtb/...p212.dtb") - match it case-insensitively
  sed -i -E 's|^[[:space:]]*[Ff][Dd][Tt][[:space:]=].*|  fdt /dtb/amlogic/meson-gxl-s905w-p281.dtb|' "$EXTLINUX"
  grep -qiE '^[[:space:]]*fdt[[:space:]=]' "$EXTLINUX" || echo '  fdt /dtb/amlogic/meson-gxl-s905w-p281.dtb' >> "$EXTLINUX"
else
  echo "WARNING: $EXTLINUX missing" >&2
fi
# S905W is GXL: the GXL chainloader u-boot-s905x-s912 must be used for u-boot.ext,
# NOT u-boot-s905 (that one is GXBB/S905-non-X and hangs with a black screen on GXL).
if [ -f /boot/u-boot-s905x-s912 ] && [ ! -e /boot/u-boot.ext ]; then
  cp /boot/u-boot-s905x-s912 /boot/u-boot.ext
fi

echo "== [x96mini] SD wear: volatile journal, /tmp tmpfs"
mkdir -p /etc/systemd/journald.conf.d
printf '[Journal]\nStorage=volatile\n' > /etc/systemd/journald.conf.d/volatile.conf
grep -q '^tmpfs /tmp ' /etc/fstab || \
  printf 'tmpfs /tmp tmpfs defaults,noatime,mode=1777,size=512M 0 0\n' >> /etc/fstab

echo "== [x96mini] rclone cloud mount unit (shipped disabled; edit REMOTE then enable)"
mkdir -p /mnt/cloud
cat > /etc/systemd/system/rclone-cloud.service <<'EOF'
[Unit]
Description=rclone cloud mount (/mnt/cloud)
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=root
ExecStart=/usr/bin/rclone mount --config /root/.config/rclone/rclone.conf \
  --vfs-cache-mode writes --cache-dir /tmp/rclone-cache --dir-cache-time 10m \
  REMOTE_NAME: /mnt/cloud
ExecStop=/bin/fusermount3 -u /mnt/cloud
Restart=on-failure
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF

echo "== [x96mini] user skeleton: IceWM session, auto-start X on tty1"
cat > /etc/skel/.xinitrc <<'EOF'
#!/bin/sh
exec icewm-session
EOF
chmod 755 /etc/skel/.xinitrc
cp /etc/skel/.xinitrc /etc/skel/.xsession
cat > /etc/skel/.profile <<'EOF'
if [ -n "$BASH_VERSION" ] && [ -f "$HOME/.bashrc" ]; then
    . "$HOME/.bashrc"
fi
# auto-start the graphical session on the first console
if [ -z "$DISPLAY" ] && [ "$(tty)" = "/dev/tty1" ] && command -v startx >/dev/null 2>&1; then
    exec startx
fi
EOF

echo "== [x96mini] qa.sh"
cat > /usr/local/sbin/qa.sh <<'EOF'
#!/bin/bash
# Quick hardware/software QA report -> /root/qa-report.txt
OUT=/root/qa-report.txt
{
  echo "== date: $(date -Is)"
  echo "== uname: $(uname -a)"
  echo "== os: $(. /etc/os-release; echo "$PRETTY_NAME")"
  echo "== cmdline: $(cat /proc/cmdline)"
  echo -n "== dtb model: "; tr '\0' ' ' < /proc/device-tree/model 2>/dev/null; echo
  echo "== memory:"; free -m
  echo "== disk:"; df -h / /boot /tmp
  echo "== swap:"; swapon --show; zramctl 2>/dev/null
  echo "== modules of interest:"; lsmod | grep -E 'ssv6051|lima|meson|vdec|cfg80211|mac80211' || true
  echo "== dmesg err/warn:"; dmesg --level=err,warn | tail -40
  echo "== network:"; ip -br a; nmcli -t -f NAME,DEVICE,TYPE device 2>/dev/null; iw dev 2>/dev/null
  echo "== wifi hw:"; iw list 2>/dev/null | grep -E 'Wiphy|interface|channel|band' | head -20
  echo "== drm:"; ls /sys/class/drm/ 2>/dev/null; for c in /sys/class/drm/card*/status; do echo "$c: $(cat $c 2>/dev/null)"; done
  echo "== v4l2:"; v4l2-ctl --list-devices 2>/dev/null; v4l2-ctl -d /dev/video0 --list-formats 2>/dev/null | head
  echo "== sound:"; aplay -l 2>/dev/null; pactl info 2>/dev/null | head -3
  echo "== thermal:"; for z in /sys/class/thermal/thermal_zone*; do [ -e "$z/temp" ] && echo "$z $(cat $z/type 2>/dev/null) $(cat $z/temp)"; done
  echo "== boot blame:"; systemd-analyze blame 2>/dev/null | head -20
  echo "== failed units:"; systemctl --failed --no-legend 2>/dev/null
  echo "== locales:"; locale -a | grep -i ru
} > "$OUT" 2>&1
echo "saved to $OUT"
EOF
chmod 755 /usr/local/sbin/qa.sh

echo "== [x96mini] customize-image.sh finished"

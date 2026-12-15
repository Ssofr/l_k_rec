# X96 Mini (S905W, gxl_p281_2g) Armbian build

Custom Armbian image produced by `armbian/build@main` in GitHub Actions.

Contents:
- `aml-s9xx-box`, Debian Trixie, Minimal base, `current` kernel branch.
- Kernel headers baked into the image (`INSTALL_HEADERS=yes`) so DKMS builds
  against the exact kernel that boots.
- SSV6051P WiFi driver preinstalled via DKMS (`-DSDIO_USE_SLOW_CLOCK`,
  HT/AMPDU disabled), firmware and cfg preinstalled, module loaded at boot.
- FDT forced to `meson-gxl-s905w-p281.dtb`; `u-boot.ext` created from
  `u-boot-s905` for chainloading the vendor u-boot.
- IceWM + pcmanfm desktop, rclone, iw.
- `/tmp` tmpfs and volatile systemd journal to spare the boot SD card.

No credentials are stored in this repository. First boot still runs Armbian's
interactive setup (root password / user / locale); configure WiFi there.

Build: run workflow `Build X96 Mini Armbian` manually. Artifacts are published
as a GitHub Release (`.xz` + `.sha` only).

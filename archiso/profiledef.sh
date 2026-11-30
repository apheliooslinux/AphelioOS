#!/usr/bin/env bash
# shellcheck disable=SC2034

iso_name="aphelio-os"
iso_label="APHELIO_OS_$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y%m)"
iso_publisher="Aphelio OS Project"
iso_application="Aphelio OS Pro Live/Install ISO (x86-64-v3)"
iso_version="$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y.%m.%d)"
install_dir="arch"
buildmodes=('iso')
bootmodes=('bios.syslinux' 'uefi.systemd-boot')
arch="x86_64"
pacman_conf="pacman.conf"
airootfs_image_type="squashfs"
airootfs_image_tool_options=('-comp' 'zstd' '-Xcompression-level' '15' '-b' '1M')
bootstrap_tarball_compression=('zstd' '-c' '-T0' '--auto-threads=logical' '--long=24')
file_permissions=(
  ["/etc/shadow"]="0:0:400"
  ["/etc/gshadow"]="0:0:400"
  ["/etc/sudoers.d"]="0:0:750"
  ["/etc/sudoers.d/wheel"]="0:0:440"
  ["/etc/sudoers.d/aphelio-ctl"]="0:0:440"
  ["/root"]="0:0:750"
  ["/usr/local/bin/aphelio-session"]="0:0:755"
  ["/usr/local/bin/aphelio-shell"]="0:0:755"
  ["/usr/local/bin/aphelio-control-center"]="0:0:755"
  ["/usr/local/bin/aphelio-snap-watch"]="0:0:755"
  ["/usr/local/bin/aphelio-themer"]="0:0:755"
  ["/usr/local/bin/aphelio-gamemode"]="0:0:755"
  ["/usr/local/bin/aphelio-store"]="0:0:755"
  ["/usr/local/bin/aphelio-doctor"]="0:0:755"
  ["/usr/local/bin/aphelio-connect"]="0:0:755"
  ["/usr/local/bin/aphelio-hw-detect"]="0:0:755"
  ["/usr/local/bin/aphelio-installer"]="0:0:755"
  ["/usr/local/bin/aphelio-apply-branding"]="0:0:755"
  ["/usr/local/bin/aphelio-live-init"]="0:0:755"
  ["/usr/share/aphelio/assets/wallpapers"]="0:0:1777"
)

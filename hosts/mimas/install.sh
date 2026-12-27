#!/usr/bin/env bash
# Partition mimas's NVMe, make the ZFS pool that disks.nix mounts, and mount it all at /mnt for
# `nixos-install`. This ERASES THE WHOLE DISK. Run it as root from the NixOS installer:
#
#   sudo ./install.sh --yes-wipe
set -euo pipefail

disk=/dev/disk/by-id/nvme-Samsung_SSD_980_PRO_2TB_S6B0NS0W603054B
pool=mimas

if [ "${1:-}" != --yes-wipe ]; then
  echo "This erases everything on $disk:" >&2
  lsblk -o NAME,SIZE,FSTYPE,LABEL "$disk" >&2
  echo "Rerun with --yes-wipe to go ahead." >&2
  exit 1
fi

if zpool list "$pool" >/dev/null 2>&1; then
  echo "A pool named $pool is already imported; export or destroy it first." >&2
  exit 1
fi

# Clear old signatures, then TRIM the whole disk so the pool starts on a clean SSD.
wipefs --all "$disk"-part* "$disk" || true
blkdiscard --force "$disk" || true
sgdisk --zap-all "$disk"

sgdisk \
  --new=1:1M:+4G --typecode=1:EF00 --change-name=1:mimas-boot \
  --new=2:0:0 --typecode=2:BF00 --change-name=2:mimas-zfs \
  "$disk"
udevadm settle

mkfs.vfat -F 32 -n BOOT /dev/disk/by-partlabel/mimas-boot

# ashift=12: 4 KiB sectors. TRIM runs weekly from services.zfs.trim instead of `autotrim`.
# normalization=formD: compare file names by their Unicode-normalized form.
#
# compatibility: mimas runs zfs_master, whose pools keep to openzfs-2.4 so any 2.4 release can
# import them (see packages/zfs_master). The installer's ZFS 2.3 doesn't know that set, so make
# the pool with 2.3's, and after the first boot raise it and turn on 2.4's features:
#
#   sudo zpool set compatibility=openzfs-2.4 mimas && sudo zpool upgrade mimas
#
# Never a `zpool upgrade` without a compatibility set: master's newer features would lock out
# every release.
zpool create -f \
  -o ashift=12 \
  -o compatibility=openzfs-2.3 \
  -o autotrim=off \
  -O acltype=posixacl \
  -O xattr=sa \
  -O dnodesize=auto \
  -O compression=zstd \
  -O normalization=formD \
  -O relatime=on \
  -O canmount=off \
  -O mountpoint=none \
  "$pool" "$disk"-part2

zfs create -o canmount=off "$pool"/system
zfs create -o mountpoint=legacy "$pool"/system/root
zfs create -o mountpoint=legacy -o atime=off -o com.sun:auto-snapshot=false "$pool"/system/nix
zfs create -o mountpoint=legacy "$pool"/system/var
zfs create -o canmount=off "$pool"/user
zfs create -o mountpoint=legacy "$pool"/user/home
zfs create -o canmount=off -o mountpoint=none -o refreservation=20G "$pool"/reserved

mount -t zfs "$pool"/system/root /mnt
mkdir -p /mnt/boot /mnt/nix /mnt/var /mnt/home
mount -t zfs "$pool"/system/nix /mnt/nix
mount -t zfs "$pool"/system/var /mnt/var
mount -t zfs "$pool"/user/home /mnt/home
mount -o fmask=0077,dmask=0077 /dev/disk/by-partlabel/mimas-boot /mnt/boot

zpool status "$pool"
zfs list -o name,used,avail,mountpoint,canmount -r "$pool"
findmnt -R /mnt
echo
echo "Mounted at /mnt. Next, make the password files that users.nix names:"
echo "  install -d -m 0700 /mnt/var/lib/secrets"
echo "  for u in philip root; do (umask 077; h=\$(mkpasswd) && echo \"\$h\" > /mnt/var/lib/secrets/\$u.crypt); done"
echo "Then nixos-install --no-root-passwd --flake <this repo>#mimas, and export the pool"
echo "(umount -R /mnt && zpool export $pool) before rebooting, so the new system imports it cleanly."

# Mimas's one disk, a 2 TB Samsung 980 PRO, as ./install.sh lays it out:
#
#   part 1  4 GiB  EFI System  FAT32, label mimas-boot  -> /boot
#   part 2  rest   Solaris root, label mimas-zfs        -> the pool `mimas`
#
#   mimas                 (canmount=off; zstd, xattr=sa, acltype=posixacl, ...)
#   ├── system            (canmount=off)
#   │   ├── root          -> /
#   │   ├── nix           -> /nix      atime=off, no auto-snapshots
#   │   └── var           -> /var
#   ├── user              (canmount=off)
#   │   └── home          -> /home
#   └── reserved          (refreservation=20G, never mounted)
#
# The datasets use `mountpoint=legacy`, so they're mounted here, by systemd, and not by ZFS's own
# mount service. `/`, `/nix` and `/var` are mounted in the initrd, since NixOS needs them to boot.
# `reserved` holds back 20 GiB, so a full pool can be fixed by shrinking it
# (`zfs set refreservation=10G mimas/reserved`) instead of failing with every write.
{
  fileSystems."/boot" = {
    device = "/dev/disk/by-partlabel/mimas-boot";
    fsType = "vfat";
    options = [
      "fmask=0077"
      "dmask=0077"
    ];
  };

  fileSystems."/" = {
    device = "mimas/system/root";
    fsType = "zfs";
  };

  fileSystems."/nix" = {
    device = "mimas/system/nix";
    fsType = "zfs";
  };

  fileSystems."/var" = {
    device = "mimas/system/var";
    fsType = "zfs";
  };

  fileSystems."/home" = {
    device = "mimas/user/home";
    fsType = "zfs";
  };

  # Rolling snapshots of every dataset whose `com.sun:auto-snapshot` isn't false: by default four
  # 15-minute, 24 hourly, 7 daily, 4 weekly and 12 monthly. `/nix` opts out in install.sh; it's
  # rebuilt from the flake.
  services.zfs.autoSnapshot.enable = true;
}

{ pkgs, ... }:

{
  # systemd-boot on the FAT32 ESP at /boot, which holds the kernels and initrds. Twenty generations
  # fit easily in its 4 GiB.
  boot.loader.systemd-boot.enable = true;
  boot.loader.systemd-boot.configurationLimit = 20;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.timeout = 1;

  # Root is on ZFS, on the same version of the kernel as zebul (./kernel). No OpenZFS release supports 7.3
  # yet, so this runs the flake's `zfs_master` (packages/zfs_master), and the kernel has its driver built in.
  # The pool keeps to `compatibility=openzfs-2.4` (see install.sh), so falling back to a release
  # is `pkgs.zfs_2_4` here with the 6.18 LTS kernel in place of ./kernel, and the pool imports unchanged.
  boot.supportedFilesystems.zfs = true;
  boot.zfs.package = pkgs.zfs_master;
  # There's no module to add. NixOS wants one, of the same version as the commands.
  boot.zfs.modulePackage = pkgs.emptyDirectory // {
    inherit (pkgs.zfs_master) version;
  };

  # Import the pool in the initrd only if it was cleanly exported or last used by this host ID
  # (see configuration.nix); never take a pool another system may still have open.
  boot.zfs.forceImportRoot = false;

  # Wait for the pool's partition (disks.nix), instead of looking for it once a second. With the drivers built
  # in, the first look came before udev had made the links it's found by.
  boot.initrd.systemd.services.zfs-import-mimas = {
    wants = [ "dev-disk-by\\x2dpartlabel-mimas\\x2dzfs.device" ];
    after = [ "dev-disk-by\\x2dpartlabel-mimas\\x2dzfs.device" ];
  };

  # Scrub monthly; TRIM weekly (`services.zfs.trim`, on by default), with the pool's `autotrim`
  # off (see install.sh).
  services.zfs.autoScrub.enable = true;

  # There's no screen or keyboard here to get out of a hang with. Have the board's watchdog reset it when
  # systemd hasn't answered for 30 s, because it or the kernel froze, and have the kernel reboot 30 s after
  # a panic instead of staying there.
  systemd.settings.Manager.RuntimeWatchdogSec = "30s";
  boot.kernelParams = [ "panic=30" ];
}

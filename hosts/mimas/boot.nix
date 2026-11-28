{ config, pkgs, ... }:

{
  # systemd-boot on the FAT32 ESP at /boot, which holds the kernels and initrds. Twenty generations
  # of ZFS-carrying initrds fit easily in its 4 GiB.
  boot.loader.systemd-boot.enable = true;
  boot.loader.systemd-boot.configurationLimit = 20;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.timeout = 1;

  # Root is on ZFS, on the same kernel as zebul. No OpenZFS release supports 7.3 yet, so this runs
  # the flake's `zfs_master` (packages/zfs_master), with its kernel module built for this kernel.
  # The pool keeps to `compatibility=openzfs-2.4` (see install.sh), so falling back to a release
  # is `pkgs.zfs_2_4` here with the 6.18 LTS kernel, and the pool imports unchanged.
  boot.kernelPackages = pkgs.linuxKernel.packages.linux_7_3;
  boot.supportedFilesystems.zfs = true;
  boot.zfs.package = pkgs.zfs_master;
  boot.zfs.modulePackage = pkgs.zfs_master.kernelModule config.boot.kernelPackages;

  # Import the pool in the initrd only if it was cleanly exported or last used by this host ID
  # (see configuration.nix); never take a pool another system may still have open.
  boot.zfs.forceImportRoot = false;

  # Scrub monthly; TRIM weekly (`services.zfs.trim`, on by default), with the pool's `autotrim`
  # off (see install.sh).
  services.zfs.autoScrub.enable = true;

  # The initrd is systemd-based. If the pool won't import, drop to a root shell instead of
  # hanging, to `zpool import` by hand.
  boot.initrd.systemd.emergencyAccess = true;

  # No swap partition or zvol (swap on a zvol can deadlock under memory pressure). Compressed swap
  # in RAM gives systemd-oomd a memory-pressure signal.
  swapDevices = [ ];
  zramSwap.enable = true;
}

{
  networking.hostName = "mimas";

  # ZFS stamps this into the pool and won't import a pool last used under another host ID without
  # being forced, so it must stay the same for the life of the pool. Made with
  # `head -c4 /dev/urandom | od -A n -t x4`.
  networking.hostId = "10296479";

  system.stateVersion = "27.05";

  nixpkgs.hostPlatform = "x86_64-linux";
  nixpkgs.config = {
    allowAliases = false;
    allowUnfree = true;
    warnUndeclaredOptions = true;
  };

  imports = [
    # Reusable modules from modules/nixos/
    ../../modules/nixos/bash.nix
    ../../modules/nixos/monolithic-kernel
    ../../modules/nixos/nix.nix
    ../../modules/nixos/nixos-init.nix
    ../../modules/nixos/ssh.nix
    ../../modules/nixos/systemd.nix
    ../../modules/nixos/terminfo.nix

    # Mimas-specific modules
    ./boot.nix
    ./deployment.nix
    ./disks.nix
    ./hardware.nix
    ./kernel
    ./network.nix
    ./nix.nix
    ./users.nix
  ];

  # We're in Tacoma, WA, USA, in the Pacific time zone.
  time.timeZone = "America/Los_Angeles";
  i18n.defaultLocale = "en_US.UTF-8";

  programs.git.enable = true;
}

{
  networking.hostName = "zebul";
  system.stateVersion = "23.05";

  nixpkgs.hostPlatform = "x86_64-linux";
  nixpkgs.config = {
    allowAliases = false;
    allowUnfree = true;
    cudaSupport = true;
    warnUndeclaredOptions = true;
  };

  imports = [
    # Reusable modules from modules/nixos/
    ../../modules/nixos/alsa-ucm.nix
    ../../modules/nixos/bash.nix
    ../../modules/nixos/boot-analysis.nix
    ../../modules/nixos/canoe.nix
    ../../modules/nixos/fonts.nix
    ../../modules/nixos/git.nix
    ../../modules/nixos/h.nix
    ../../modules/nixos/kernel-debug
    ../../modules/nixos/lucent.nix
    ../../modules/nixos/monolithic-kernel
    ../../modules/nixos/nix.nix
    ../../modules/nixos/nixos-init.nix
    ../../modules/nixos/sound.nix
    ../../modules/nixos/ssh.nix
    ../../modules/nixos/systemd.nix
    ../../modules/nixos/tmp-per-boot.nix
    ../../modules/nixos/pki
    ../../modules/nixos/profiles.nix
    ../../modules/nixos/wayshot.nix
    ../../modules/nixos/yubikey
    ../../modules/nixos/zoom.nix

    # Zebul-specific modules
    ./azure.nix
    ./boot.nix
    ./c920
    ./canoe.nix
    ./deployment.nix
    ./greetd.nix
    ./h.nix
    ./hardware.nix
    ./kernel/default.nix
    ./keyring.nix
    ./lucent.nix
    ./network.nix
    ./nix.nix
    ./programs.nix
    ./sound.nix
    ./sudo.nix
    ./swayimg.nix
    ./tpm2.nix
    ./users.nix
    ./wayshot.nix
  ];
}

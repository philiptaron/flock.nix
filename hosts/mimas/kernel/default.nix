{ pkgs, ... }:

{
  # ../../../modules/nixos/monolithic-kernel builds the kernel, with every driver in it, and says how to
  # change what it has.
  # - modules.txt is a snapshot of the modules mimas had loaded when its kernel still had them
  # - modules-wanted.txt has those to build besides, for what's only plugged in or started now and then
  # - force.config has options to set over that
  boot.monolithicKernel = {
    enable = true;
    stock = pkgs.linuxKernel.kernels.linux_7_3;
    configfile = ./config;
    modules = [
      ./modules.txt
      ./modules-wanted.txt
    ];
    force = [ ./force.config ];
  };
}

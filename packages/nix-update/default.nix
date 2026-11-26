{ pkgs, ... }:

pkgs.nix-update.override {
  nix = pkgs.nixVersions.latest;
}

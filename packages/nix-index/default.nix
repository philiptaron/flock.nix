{ pkgs, ... }:

pkgs.nix-index.override {
  nix = pkgs.nixVersions.latest;
}

{ pkgs, ... }:

pkgs.nurl.override {
  nix = pkgs.nixVersions.latest;
}

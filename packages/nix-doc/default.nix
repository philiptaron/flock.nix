{ pkgs, ... }:

pkgs.nix-doc.override {
  nix = pkgs.nixVersions.latest;
}

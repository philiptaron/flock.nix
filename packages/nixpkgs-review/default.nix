{ pkgs, ... }:

pkgs.nixpkgs-review.override {
  nix = pkgs.nixVersions.latest;
  withNom = true;
}

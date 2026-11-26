{ nixVersions, prev }:

prev.nixpkgs-review.override {
  nix = nixVersions.latest;
  withNom = true;
}

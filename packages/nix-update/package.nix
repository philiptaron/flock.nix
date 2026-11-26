{ nixVersions, prev }:

prev.nix-update.override {
  nix = nixVersions.latest;
}

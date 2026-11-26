{ nixVersions, prev }:

prev.nix-index.override {
  nix = nixVersions.latest;
}

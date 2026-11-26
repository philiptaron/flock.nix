{ nixVersions, prev }:

prev.nix-doc.override {
  nix = nixVersions.latest;
}

{ nixVersions, prev }:

prev.nurl.override {
  nix = nixVersions.latest;
}

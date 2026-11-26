{
  git,
  nixVersions,
  prev,
}:

prev.nurl.override {
  nix = nixVersions.latest;
  # The system's git, rather than a third, smaller one.
  gitMinimal = git;
}

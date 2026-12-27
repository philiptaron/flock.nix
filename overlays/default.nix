# This repository's packages, as an overlay of the whole package set. Each packages/<name>/package.nix
# is the package <name>, replacing nixpkgs' own where the names match, so everything in the set that
# takes <name> gets this one. It can take the sets after and before this overlay as `final` and
# `prev`, and this flake's inputs as `inputs`; its other arguments come from `final`, as with
# callPackage. A package that changes nixpkgs' <name> starts from `prev.<name>`, since asking for
# <name> itself would get this package.
#
# Each python-packages/<name>/package.nix does the same for the Python package <name>, in every
# Python's package set. It starts from `prev.<name>`, where `prev` is that set before this overlay.
#
# Each kernel-packages/<name>/package.nix does the same for the package <name> of every kernel's set
# (`linuxPackages`, `boot.kernelPackages`), whose packages are built for that kernel.
#
# Names that nixpkgs points at one of several versions, which moves under us, are poisoned: using
# one throws, so whatever takes it has to be given the version it means here, through its own
# packages/<name>.
#
# Changes to an upstream's code are commits in its `h` clone (`h go <owner>/<repo>`), on a branch
# of their own, so they can be rebased and sent upstream. A package carries them in one of two ways:
#
# - As patch files beside its package.nix, exported from that branch with
#   `git -c format.signoff=false format-patch <base> --no-numbered --zero-commit --no-signature`,
#   where <base> is the upstream commit the package builds, usually a release's tag. To change them
#   or carry them to a new version, commit or rebase on the branch and export over the files. If
#   the branch is gone, make a new one on <base> and `git am` the files to get it back.
# - As a fork on GitHub, whose main branch is our commits on upstream's main, rebased onto it from
#   time to time and force-pushed. The package fetches a commit of the fork's main, with `version`
#   the last release, `-unstable-`, and the commit's date.
{ inputs }:
final: prev:
let
  # The names come from prev's lib, since the fixed point needs this overlay's names before it can
  # give final a lib.
  inherit (prev) lib;

  scopeCallPackage = final.newScope { inherit final prev inputs; };
  # The scope's callPackage gives the arguments, but the package.nix is called directly, since
  # callPackage would put its own `.override` on the result in place of the package's: that of the
  # nixpkgs package it changes, or one the package.nix makes itself.
  callPackage =
    file:
    let
      package = import file;
      wanted = lib.functionArgs package;
    in
    package (builtins.intersectAttrs wanted (scopeCallPackage (lib.setFunctionArgs lib.id wanted) { }));

  # A package.nix that takes `prev` changes nixpkgs' <name>, so it's left out of a nixpkgs that has
  # none, such as an older release.
  changesMissing =
    name:
    let
      file = ../packages/${name}/package.nix;
    in
    (lib.functionArgs (import file)) ? prev && !(prev ? ${name});

  poison =
    name: choices:
    throw "`${name}` is poisoned in this flake's overlay (overlays/default.nix); pick one of ${choices}, through a packages/<name> for whatever takes `${name}`";
in
lib.mapAttrs (name: _: callPackage ../packages/${name}/package.nix) (
  lib.filterAttrs (name: type: type == "directory" && !changesMissing name) (
    builtins.readDir ../packages
  )
)
// {
  pythonPackagesExtensions = prev.pythonPackagesExtensions ++ [
    (
      _: pythonPrev:
      lib.mapAttrs (name: _: import ../python-packages/${name}/package.nix { prev = pythonPrev; }) (
        builtins.readDir ../python-packages
      )
    )
  ];

  kernelPackagesExtensions = prev.kernelPackagesExtensions ++ [
    (
      _: kernelPrev:
      lib.mapAttrs (name: _: import ../kernel-packages/${name}/package.nix { prev = kernelPrev; }) (
        builtins.readDir ../kernel-packages
      )
    )
  ];

  nix = poison "nix" "`nixVersions.*`";
  zfs = poison "zfs" "`zfs_2_*` or `zfs_master`";
}

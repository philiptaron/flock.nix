# This repository's packages, as an overlay of the whole package set. Each packages/<name>/package.nix
# is the package <name>, replacing nixpkgs' own where the names match, so everything in the set that
# takes <name> gets this one. It can take the sets after and before this overlay as `final` and
# `prev`, and this flake's inputs as `inputs`; its other arguments come from `final`, as with
# callPackage. A package that changes nixpkgs' <name> starts from `prev.<name>`, since asking for
# <name> itself would get this package.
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
in
lib.mapAttrs (name: _: callPackage ../packages/${name}/package.nix) (
  lib.filterAttrs (_: type: type == "directory") (builtins.readDir ../packages)
)

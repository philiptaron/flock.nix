# nixpkgs' colmena, as long as it's the release of the colmena input that flake.nix builds the hive
# with. The CLI and the hive's evaluator come from one release, so when nixpkgs moves on, this throws
# until the input's tag in flake.nix moves with it.
{
  inputs,
  lib,
  prev,
}:

let
  pinned = (lib.importTOML (inputs.colmena + "/Cargo.toml")).package.version;
in
assert lib.assertMsg (prev.colmena.version == pinned)
  "nixpkgs has colmena ${prev.colmena.version}, but flake.nix pins the colmena input at ${pinned}; move inputs.colmena.url to v${prev.colmena.version}";
prev.colmena

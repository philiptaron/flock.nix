# nixpkgs' colmena, as long as it's the release of the colmena input that flake.nix builds the hive
# with. The CLI and the hive's evaluator come from one release, so when nixpkgs moves on, this throws
# until the input's tag in flake.nix moves with it.
#
# It also escalates once, not twice, for `colmena apply-local --sudo`: zebul's sudo takes a YubiKey
# touch every time, and setting the profile and activating it were a touch each.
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
prev.colmena.overrideAttrs (old: {
  # Patches we carry, from commits in the `h` clone of nix-community/colmena.
  # overlays/default.nix says how to change them.
  patches = old.patches or [ ] ++ [
    ./0001-apply-local-escalate-privileges-once-to-switch-the-p.patch
  ];
})

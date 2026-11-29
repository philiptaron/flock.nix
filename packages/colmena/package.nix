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
  # Patches we carry, exported from commits on the escalate-once branch of the `h` clone of
  # nix-community/colmena. To change one, or carry them to a new version:
  # 1. `h go nix-community/colmena` and `git switch escalate-once`; if that's gone,
  #    `git switch -c escalate-once v${old.version}` and `git am` the patches here,
  # 2. commit a change, or rebase onto the new version's tag,
  # 3. and export them over the files here with
  #    `git -c format.signoff=false format-patch v${old.version} --no-numbered --zero-commit --no-signature`.
  patches = old.patches or [ ] ++ [
    ./0001-apply-local-escalate-privileges-once-to-switch-the-p.patch
  ];
})

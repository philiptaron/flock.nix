# Only the profiles NixOS builds from the configuration: the user's packages and the system's.
#
# NixOS also lists ~/.nix-profile, ${XDG_STATE_HOME}/nix/profile (/nix/profile when XDG_STATE_HOME
# is unset), ~/.local/state/nix/profile and /nix/var/nix/profiles/default, the profiles that
# `nix profile install` and `nix-env -i` fill. Dropping them takes them out of PATH, XDG_DATA_DIRS,
# NIX_PROFILES and the rest of the variables made from the profiles, so a package installed by hand
# goes nowhere: what's on PATH is what the configuration says.
{ lib, ... }:

{
  environment.profiles = lib.mkForce [
    "/etc/profiles/per-user/$USER"
    "/run/current-system/sw"
  ];
}

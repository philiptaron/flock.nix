# wayshot, ahead of nixpkgs at upstream's latest release, with patches that let a key binding take
# screenshots without a script around it (see hosts/zebul/wayshot.nix):
#
# - Clicking the notification opens the screenshot, not its folder.
# - Esc while choosing what to capture cancels without a "Screenshot Failed" notification.
# - --choose-toplevel and --choose-output can choose with a dmenu-style command, such as Canoe's
#   picker, given the lines xdg-desktop-portal-wlr gives its choosers.
# - The notification's process doesn't keep the caller's output open while it waits.
#
# Once nixpkgs has this version, the assert fails: drop `version`, `src` and `cargoHash`, and keep
# the patches for as long as upstream lacks them.
{
  fetchFromGitHub,
  lib,
  prev,
}:

let
  version = "1.7.1";
in
assert lib.assertMsg (lib.versionOlder prev.wayshot.version version)
  "nixpkgs has wayshot ${prev.wayshot.version}, which packages/wayshot builds ${version} to be ahead of; build nixpkgs' version instead";
prev.wayshot.overrideAttrs (old: {
  inherit version;
  src = fetchFromGitHub {
    owner = "waycrate";
    repo = "wayshot";
    tag = "v${version}-wayshot";
    hash = "sha256-UXDOK3GD1v+ZiNQ98Q22TnU+bSLAliiskAj4iCThRFY=";
  };
  cargoHash = "sha256-abkedmr1tbrPVa1yp8mIlOciVbmAqN3A6Tz7HVGn5SY=";

  # Patches we carry, from commits in the `h` clone of waycrate/wayshot.
  # overlays/default.nix says how to change them.
  patches = old.patches or [ ] ++ [
    ./0001-feat-open-the-screenshot-from-its-notification.patch
    ./0002-fix-don-t-report-a-cancelled-selection-as-a-failure.patch
    ./0003-feat-choose-outputs-and-windows-with-a-dmenu-style-c.patch
    ./0004-fix-don-t-hold-the-caller-s-output-open-while-waitin.patch
  ];
})

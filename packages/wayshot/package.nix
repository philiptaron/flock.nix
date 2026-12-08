# nixpkgs' wayshot, with patches that let a key binding take screenshots without a script around it
# (see hosts/zebul/wayshot.nix):
#
# - Clicking the notification opens the screenshot, not its folder.
# - Esc while choosing what to capture cancels without a "Screenshot Failed" notification.
# - --choose-toplevel and --choose-output can choose with a dmenu-style command, such as Canoe's
#   picker, given the lines xdg-desktop-portal-wlr gives its choosers.
# - The notification's process doesn't keep the caller's output open while it waits.
#
# Keep each patch for as long as upstream lacks it.
{ prev }:

prev.wayshot.overrideAttrs (old: {
  # Patches we carry, from commits in the `h` clone of waycrate/wayshot.
  # overlays/default.nix says how to change them.
  patches = old.patches or [ ] ++ [
    ./0001-feat-open-the-screenshot-from-its-notification.patch
    ./0002-fix-don-t-report-a-cancelled-selection-as-a-failure.patch
    ./0003-feat-choose-outputs-and-windows-with-a-dmenu-style-c.patch
    ./0004-fix-don-t-hold-the-caller-s-output-open-while-waitin.patch
  ];
})

# Zoom, installed with nixpkgs' `programs.zoom-us`, which builds it for the sound server and desktop
# portals the system has, along with what Zoom needs from the desktop around it.
#
# Under Canoe (canoe.nix), Zoom's main and meeting windows never ask for an xdg-decoration, so Canoe
# takes them to draw their own decorations and gives them no frame, and with no frame,
# double-clicking an edge to grow the window has nothing to work on. A rule has Canoe frame them
# anyway. Zoom's own title bar stays, since the meeting window keeps its buttons there.
{ lib, options, ... }:

{
  config = lib.mkMerge [
    { programs.zoom-us.enable = true; }

    (lib.optionalAttrs (options.programs ? canoe) {
      programs.canoe.settings.rules = [
        {
          match_app_id = "Zoom";
          match_props = "toplevel";
          force_ssd = true;
        }
      ];
    })
  ];
}

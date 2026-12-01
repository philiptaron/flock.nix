{ lib, pkgs, ... }:

let
  # fuzzel runs a program whose desktop entry says `Terminal=true` in `$TERMINAL -e`, and nothing
  # sets TERMINAL; without a terminal it runs the program bare, and Vim exits at once. Run them in
  # Ghostty, Canoe's terminal.
  fuzzelConfig = (pkgs.formats.ini { }).generate "fuzzel.ini" {
    main.terminal = "${lib.getExe pkgs.ghostty} -e";
  };
in
{
  # fuzzel picks windows for wayshot (wayshot.nix); Canoe's own launcher is on Super+Space
  # (canoe.nix). It reads its configuration from ~/.config/fuzzel, so it's linked there rather than
  # put on any profile.
  systemd.user.tmpfiles.users.philip.rules = [
    "L+ %h/.config/fuzzel/fuzzel.ini - - - - ${fuzzelConfig}"
  ];
}

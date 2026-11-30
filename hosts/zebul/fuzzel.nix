{
  config,
  lib,
  pkgs,
  ...
}:

let
  systemctl = lib.getExe' config.systemd.package "systemctl";

  # fuzzel runs a program whose desktop entry says `Terminal=true` in `$TERMINAL -e`, and nothing
  # sets TERMINAL; without a terminal it runs the program bare, and Vim exits at once. Run them in
  # Ghostty, Canoe's terminal.
  fuzzelConfig = (pkgs.formats.ini { }).generate "fuzzel.ini" {
    main.terminal = "${lib.getExe pkgs.ghostty} -e";
  };

  # Besides programs, fuzzel lists logging out, rebooting and powering off. Logging out stops
  # canoe.service, which ends canoe-session and goes back to tuigreet; logind lets the active
  # session reboot and power off without asking.
  entries = [
    (pkgs.makeDesktopItem {
      name = "log-out";
      desktopName = "Log Out";
      icon = "system-log-out";
      exec = "${systemctl} --user stop canoe.service";
    })
    (pkgs.makeDesktopItem {
      name = "reboot";
      desktopName = "Reboot";
      icon = "system-reboot";
      exec = "${systemctl} reboot";
    })
    (pkgs.makeDesktopItem {
      name = "power-off";
      desktopName = "Power Off";
      icon = "system-shutdown";
      exec = "${systemctl} poweroff";
    })
  ];
in
{
  # fuzzel is Canoe's launcher, which canoe.nix has Canoe run by its full path on Super+Space. It
  # reads its configuration from ~/.config/fuzzel and desktop entries from ~/.local/share/applications
  # among others, so they're linked there rather than put on any profile.
  systemd.user.tmpfiles.users.philip.rules = [
    "L+ %h/.config/fuzzel/fuzzel.ini - - - - ${fuzzelConfig}"
  ]
  ++ map (
    entry:
    "L+ %h/.local/share/applications/${entry.name} - - - - ${entry}/share/applications/${entry.name}"
  ) entries;
}

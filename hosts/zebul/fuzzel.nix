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
  # fuzzel is Canoe's launcher, on Super+Space. Besides programs, it lists logging out, rebooting
  # and powering off. Logging out stops canoe.service, which ends canoe-session and goes back to
  # tuigreet; logind lets the active session reboot and power off without asking.
  users.users.philip.packages = [
    pkgs.fuzzel
    (pkgs.makeDesktopItem {
      name = "log-out";
      desktopName = "Log Out";
      icon = "system-log-out";
      exec = "systemctl --user stop canoe.service";
    })
    (pkgs.makeDesktopItem {
      name = "reboot";
      desktopName = "Reboot";
      icon = "system-reboot";
      exec = "systemctl reboot";
    })
    (pkgs.makeDesktopItem {
      name = "power-off";
      desktopName = "Power Off";
      icon = "system-shutdown";
      exec = "systemctl poweroff";
    })
  ];
  systemd.user.tmpfiles.users.philip.rules = [
    "L+ %h/.config/fuzzel/fuzzel.ini - - - - ${fuzzelConfig}"
  ];
}

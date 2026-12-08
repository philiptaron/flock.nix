{ lib, pkgs, ... }:

{
  # The desktop is Canoe (modules/nixos/canoe.nix).
  #
  # The terminal (Super+Shift+Return), foot unless `terminal_cmd` says otherwise, is Ghostty. The
  # launcher (Super+Space) is Canoe's own: `canoe` in a command Canoe starts is the running Canoe,
  # so it matches the session. It lists Log Out, Power Off and Reboot after the applications, and
  # runs those whose entries want a terminal in Ghostty. Lucent's (lucent.nix) count of missed
  # notifications, an iconlet, goes in the top-right corner, by the popups, and stays above
  # windows, where it can be seen.
  #
  # Nothing locks the screen, as under GNOME. With `lock_cmd` empty, Super+L and
  # `loginctl lock-session` do nothing, and sleep isn't held off to lock first.
  #
  # Print Screen takes screenshots with wayshot (wayshot.nix), on GNOME's keys: Print drags out a
  # region, Shift+Print takes every screen, and Alt+Print a window, picked with a click. Each is
  # saved in ~/Pictures/Screenshots and copied, and its notification opens it when clicked.
  programs.canoe.settings = {
    terminal_cmd = lib.getExe pkgs.ghostty;
    launcher_cmd = [
      "canoe"
      "launcher"
    ];
    lock_cmd = [ ];
    hotkeys = {
      "Print" = [
        (lib.getExe pkgs.wayshot)
        "--geometry"
      ];
      "Shift+Print" = [ (lib.getExe pkgs.wayshot) ];
      "Alt+Print" = [
        (lib.getExe pkgs.wayshot)
        "--choose-toplevel"
      ];
    };
    rules = [
      {
        match_app_id = "lucent";
        icon_anchor = "top-right";
        icon_above_windows = true;
      }
    ];
  };

  # GTK 4 programs, libadwaita's included, read ~/.config/gtk-4.0/gtk.css above their own styles.
  # gtk.css takes them toward Canoe's look a widget at a time, starting with tab bars, like
  # Ghostty's: silver, with the shown tab highlighted navy.
  systemd.user.tmpfiles.users.philip.rules = [
    "L+ %h/.config/gtk-4.0/gtk.css - - - - ${./gtk.css}"
  ];
}

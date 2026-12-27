{ lib, pkgs, ... }:

{
  # The desktop is Canoe (modules/nixos/canoe.nix).
  #
  # The terminal (Super+Shift+Return), foot unless `terminal_cmd` says otherwise, is Ghostty. The
  # launcher (Super+Space) is Canoe's own: `canoe` in a command Canoe starts is the running Canoe,
  # so it matches the session. It lists Log Out, Power Off and Reboot after the applications, and
  # runs those whose entries want a terminal in Ghostty. Print Screen's keys are wayshot's
  # (wayshot.nix), and Lucent's iconlet goes where lucent.nix says.
  #
  # Nothing locks the screen, as under GNOME. With `lock_cmd` empty, Super+L and
  # `loginctl lock-session` do nothing, and sleep isn't held off to lock first.
  programs.canoe.settings = {
    terminal_cmd = lib.getExe pkgs.ghostty;
    launcher_cmd = [
      "canoe"
      "launcher"
    ];
    lock_cmd = [ ];
  };

  # GTK programs draw their symbolic icons from Canoe's theme, unless the user's own dconf settings
  # name another.
  programs.dconf.profiles.user.databases = [
    { settings."org/gnome/desktop/interface".icon-theme = "canoe-win3x"; }
  ];

  # GTK 4 programs, libadwaita's included, read ~/.config/gtk-4.0/gtk.css above their own styles.
  # gtk.css takes them toward Canoe's look a widget at a time, starting with tab bars, like
  # Ghostty's: silver, with the shown tab highlighted navy.
  systemd.user.tmpfiles.users.philip.rules = [
    "L+ %h/.config/gtk-4.0/gtk.css - - - - ${./gtk.css}"
  ];
}

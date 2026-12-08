{
  config,
  lib,
  pkgs,
  ...
}:

{
  # The desktop is Canoe (packages/canoe), a stacking Wayland compositor. It keeps the mode the
  # console left on the monitor, so its first frame is a page flip. Its session runs it as the user
  # service canoe.service, which brings up graphical-session.target: xdg-desktop-portal, PipeWire
  # and yubikey-touch-detector run with that.
  services.displayManager.sessionPackages = [ pkgs.canoe ];
  systemd.packages = [ pkgs.canoe ];

  # Restarting Canoe ends the session, so a switch leaves the running one alone, as NixOS does for
  # display managers; a new Canoe takes over at the next login. The drop-in this makes would also
  # set the minimal PATH NixOS gives services, in place of the login's, which canoe-session hands
  # the user manager and Canoe hands the programs it starts.
  systemd.user.services.canoe = {
    restartIfChanged = false;
    environment.PATH = lib.mkForce null;
  };

  # PipeWire, and so WirePlumber, starts with the session too, not when something first connects to
  # its socket. Desktops whose shell has a volume control start it that way at login; Canoe's
  # doesn't, so the first program to make a sound waited a couple of seconds for WirePlumber to set
  # up the sound cards, and one that looked for a device found none.
  systemd.user.services.pipewire = lib.mkIf config.services.pipewire.enable {
    wantedBy = [ "graphical-session.target" ];
  };

  # Canoe reads its configuration only from ~/.config/canoe/canoe.toml. It runs what its key
  # bindings start by their full paths, set here, rather than from PATH: the terminal
  # (Super+Shift+Return), foot unless `terminal_cmd` says otherwise, is Ghostty. The launcher
  # (Super+Space) is Canoe's own: `canoe` in a command Canoe starts is the running Canoe, so it
  # matches the session. It lists Log Out, Power Off and Reboot after the applications, and runs
  # those whose entries want a terminal in Ghostty. Lucent's (lucent.nix) count of missed
  # notifications, an iconlet, goes in the top-right corner, by the popups, and stays above
  # windows, where it can be seen.
  #
  # Nothing locks the screen, as under GNOME. With `lock_cmd` empty, Super+L and
  # `loginctl lock-session` do nothing, and sleep isn't held off to lock first.
  #
  # Print Screen takes screenshots with wayshot (wayshot.nix), on GNOME's keys: Print drags out a
  # region, Shift+Print takes every screen, and Alt+Print a window, picked with a click. Each is
  # saved in ~/Pictures/Screenshots and copied, and its notification opens it when clicked.
  #
  # GTK 4 programs, libadwaita's included, read ~/.config/gtk-4.0/gtk.css above their own styles.
  # gtk.css takes them toward Canoe's look a widget at a time, starting with tab bars, like
  # Ghostty's: silver, with the shown tab highlighted navy.
  systemd.user.tmpfiles.users.philip.rules =
    let
      canoeConfig = (pkgs.formats.toml { }).generate "canoe.toml" {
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
    in
    [
      "L+ %h/.config/canoe/canoe.toml - - - - ${canoeConfig}"
      "L+ %h/.config/gtk-4.0/gtk.css - - - - ${./gtk.css}"
    ];

  # Portals for the "canoe" desktop, which Canoe exports as XDG_CURRENT_DESKTOP to D-Bus activation
  # and the systemd user manager: canoe-portals.conf, from the package, sends screen capture to
  # xdg-desktop-portal-wlr and the rest to xdg-desktop-portal-gtk.
  xdg.portal = {
    enable = true;
    wlr.enable = true;

    # Canoe asks what to share, single windows included: it dims the screens and highlights the
    # window or screen under the pointer. These are the settings of Canoe's
    # contrib/xdg-desktop-portal-wlr/canoe; NixOS hands the portal its configuration with --config.
    wlr.settings.screencast = {
      chooser_type = "dmenu";
      chooser_cmd = "${lib.getExe pkgs.canoe} share-picker";
    };

    extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
    configPackages = [ pkgs.canoe ];
  };

  # GTK programs keep their settings in dconf.
  programs.dconf.enable = true;

  # oo7 is the Secret Service: libsecret's clients (git's credential helper, `secret-tool`) keep
  # their secrets in it. It reads gnome-keyring's old keyrings in ~/.local/share/keyrings. pam_oo7
  # unlocks it at login, through `login`, which greetd's PAM service stacks.
  services.oo7.enable = true;

  # The SSH agent: gcr's, a systemd user service that doesn't need GNOME.
  services.gnome.gcr-ssh-agent.enable = true;

  # wireplumber queries UPower and logs errors when it's not activatable.
  services.upower.enable = true;
}

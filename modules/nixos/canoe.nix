# Canoe (packages/canoe), a stacking Wayland compositor, as the desktop session. It keeps the mode
# the console left on the monitor, so its first frame is a page flip. Its session runs it as the
# user service canoe.service, which brings up graphical-session.target, and the session's user
# services, PipeWire's among them, run with that.
#
# `programs.canoe.settings` is everyone's canoe.toml, in /etc/xdg/canoe, where Canoe looks when the
# user has none of their own in ~/.config/canoe. The modules that set up what Canoe starts, such as
# the programs on its hotkeys, add to the settings.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (lib) mkOption;
  cfg = config.programs.canoe;
  toml = pkgs.formats.toml { };
  canoeToml = toml.generate "canoe.toml" cfg.settings;
in

{
  options.programs.canoe = {
    settings = mkOption {
      type = toml.type;
      default = { };
      description = ''
        Canoe's configuration, as canoe.toml takes it. Canoe runs what its key bindings start by
        their full paths, rather than from PATH.
      '';
      example = lib.literalExpression ''
        {
          terminal_cmd = lib.getExe pkgs.ghostty;
          lock_cmd = [ ];
        }
      '';
    };
  };

  config = {
    services.displayManager.sessionPackages = [ pkgs.canoe ];
    systemd.packages = [ pkgs.canoe ];

    # Restarting Canoe ends the session, so a switch leaves the running one alone, as NixOS does for
    # display managers; a new Canoe takes over at the next login. The drop-in this makes would also
    # set the minimal PATH NixOS gives services, in place of the login's, which canoe-session hands
    # the user manager and Canoe hands the programs it starts.
    systemd.user.services.canoe = {
      restartIfChanged = false;
      environment.PATH = lib.mkForce null;
      # Its end is the end of the session, so systemd-oomd should take another program first.
      serviceConfig.ManagedOOMPreference = "avoid";
    };

    # PipeWire, and so WirePlumber, starts with the session too, not when something first connects
    # to its socket. Desktops whose shell has a volume control start it that way at login; Canoe's
    # doesn't, so the first program to make a sound waited a couple of seconds for WirePlumber to
    # set up the sound cards, and one that looked for a device found none.
    systemd.user.services.pipewire = lib.mkIf config.services.pipewire.enable {
      wantedBy = [ "graphical-session.target" ];
    };

    environment.etc."xdg/canoe/canoe.toml".source = canoeToml;

    # Portals for the "canoe" desktop, which Canoe exports as XDG_CURRENT_DESKTOP to D-Bus
    # activation and the systemd user manager: canoe-portals.conf, from the package, sends screen
    # capture to xdg-desktop-portal-wlr and the rest to xdg-desktop-portal-gtk.
    xdg.portal = {
      enable = true;
      wlr.enable = true;

      # Canoe asks what to share, single windows included: it dims the screens and highlights the
      # window or screen under the pointer. These are the settings of Canoe's
      # contrib/xdg-desktop-portal-wlr/canoe; NixOS hands the portal its configuration with
      # --config.
      wlr.settings.screencast = {
        chooser_type = "dmenu";
        chooser_cmd = "${lib.getExe pkgs.canoe} share-picker";
      };

      extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
      configPackages = [ pkgs.canoe ];
    };

    # GTK programs keep their settings in dconf.
    programs.dconf.enable = true;
  };
}

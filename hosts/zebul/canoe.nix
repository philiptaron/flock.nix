{ lib, pkgs, ... }:

{
  # The desktop is Canoe (packages/canoe), a stacking Wayland compositor. It keeps the mode the
  # console left on the monitor, so its first frame is a page flip. Its session runs it as the user
  # service canoe.service, which brings up graphical-session.target: xdg-desktop-portal and
  # yubikey-touch-detector run with that.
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

  # What Canoe's key bindings start: fuzzel (Super+Space) and swaylock (Super+L), which needs a PAM
  # service to check the password with. The terminal (Super+Shift+Return) is Ghostty, set below,
  # and fuzzel runs programs that want a terminal, like Vim, in Ghostty too.
  #
  # Notifications are Lucent's (packages/lucent): D-Bus starts it for a notification, through the
  # activation file it puts in the system profile's share/dbus-1, and it exits once the last one
  # closes. `lucent` is also its command line, which runs its OSD.
  #
  # fuzzel also lists logging out, rebooting and powering off. Logging out stops canoe.service, which
  # ends canoe-session and goes back to tuigreet; logind lets the active session reboot and power
  # off without asking.
  environment.systemPackages = [
    pkgs.fuzzel
    pkgs.lucent
    pkgs.swaylock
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
  security.pam.services.swaylock = { };

  # Canoe reads its configuration only from ~/.config/canoe/canoe.toml. Its terminal is foot unless
  # `terminal_cmd` says otherwise. Lucent's count of missed notifications, an iconlet, goes in the
  # top-right corner, by the popups, and stays above windows, where it can be seen.
  #
  # Lucent reads ~/.config/lucent/config.toml each time D-Bus starts it. Its popups take Canoe's
  # look: Canoe's font (`sans`, at its 15 logical pixels, which is 11pt), solid colours from its
  # palette (menu silver, title bar navy), and square corners with a black frame.
  #
  # GTK 4 programs, libadwaita's included, read ~/.config/gtk-4.0/gtk.css above their own styles.
  # gtk.css takes them toward Canoe's look a widget at a time, starting with tab bars, like
  # Ghostty's: silver, with the shown tab highlighted navy.
  systemd.user.tmpfiles.users.philip.rules =
    let
      toml = pkgs.formats.toml { };
      ini = pkgs.formats.ini { };
      canoeConfig = toml.generate "canoe.toml" {
        terminal_cmd = lib.getExe pkgs.ghostty;
        rules = [
          {
            match_app_id = "lucent";
            icon_anchor = "top-right";
            icon_above_windows = true;
          }
        ];
      };
      # fuzzel runs a program whose desktop entry says `Terminal=true` in `$TERMINAL -e`, and
      # nothing sets TERMINAL; without a terminal it runs the program bare, and Vim exits at once.
      fuzzelConfig = ini.generate "fuzzel.ini" {
        main.terminal = "${lib.getExe pkgs.ghostty} -e";
      };
      lucentConfig = toml.generate "lucent.toml" {
        # 15 seconds rather than 5, unless the program asks for its own. One that times out before
        # the pointer rests on it is kept, and counted by an iconlet on the desktop; double-clicking
        # that shows them again.
        general.timeout = 15000;

        theme = {
          preset = "opaque";
          font = "sans";
          app_name_size = 11;
          summary_size = 11;
          body_size = 11;
          background = "#C0C0C0";
          border = "#000000";
          border_top = "#000000";
          border_width = 2;
          radius = 0;
          padding = 10;
          app_name = "#000080";
          summary = "#000000";
          body = "#000000";
          accent = "#000080";
          progress_track = "#808080";
          progress_fill = "#000080";
          critical = "#800000";
        };
      };
    in
    [
      "L+ %h/.config/canoe/canoe.toml - - - - ${canoeConfig}"
      "L+ %h/.config/fuzzel/fuzzel.ini - - - - ${fuzzelConfig}"
      "L+ %h/.config/lucent/config.toml - - - - ${lucentConfig}"
      "L+ %h/.config/gtk-4.0/gtk.css - - - - ${./gtk.css}"
    ];

  # Log in through greetd with tuigreet, a text greeter on tty1, in the console's font, so the boot
  # goes from bootvine's tree to the login and on to Canoe with no compositor in between: bootvine
  # (tty12) to tuigreet (tty1) is a switch between text consoles, and tty1 to Canoe is a page flip.
  # tuigreet sets XDG_SESSION_TYPE, XDG_SESSION_DESKTOP and, from the session's DesktopNames,
  # XDG_CURRENT_DESKTOP, and clears tty1 and hides its cursor before the session starts. greetd's
  # PAM service stacks `login`, so pam_oo7 still unlocks the Secret Service.
  services.greetd = {
    enable = true;
    useTextGreeter = true;
    settings.default_session.command = lib.concatStringsSep " " [
      (lib.getExe pkgs.tuigreet)
      "--time"
      "--remember"
      "--remember-session"
      "--asterisks"
    ];
  };

  # Where tuigreet's --remember and --remember-session keep the last user and session.
  systemd.tmpfiles.rules = [ "d /var/cache/tuigreet 0755 greeter greeter -" ];

  # Start greetd as soon as it's ordered to, the moment bootvine hands the console over. The module's
  # `Type=idle` keeps boot messages off a text greeter by holding it back while jobs are pending,
  # for up to 5 seconds, which it always took. bootvine keeps systemd's status lines off the console
  # for the rest of the boot, even after it hands over, and the kernel's console messages are kept
  # to errors (boot.nix), so there is nothing to wait for.
  systemd.services.greetd.serviceConfig.Type = lib.mkForce "simple";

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
      chooser_cmd = "${lib.getExe pkgs.canoe} --share-picker";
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

  # `secret-tool` (from libsecret) stores and retrieves passwords in the Secret Service from the CLI.
  # https://gnome.pages.gitlab.gnome.org/libsecret/
  users.users.philip.packages = [ pkgs.libsecret ];
}

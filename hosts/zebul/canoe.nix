{
  config,
  lib,
  pkgs,
  ...
}:

let
  systemctl = "${config.systemd.package}/bin/systemctl";

  # Canoe doesn't start graphical-session.target, which xdg-desktop-portal and other user services
  # (yubikey-touch-detector) need. Once it's up, a startup command exports the session's
  # environment to the user manager, then starts canoe-session.target, which binds the graphical
  # session to it. Canoe exports the environment itself too, but without waiting for it.
  startSession = pkgs.writeShellScript "canoe-session-start" ''
    ${pkgs.dbus}/bin/dbus-update-activation-environment --systemd \
      WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE
    exec ${systemctl} --user start canoe-session.target
  '';

  # The session runs Canoe and stops the graphical session when it exits, so its services don't
  # outlive it while the user manager stays up.
  session = pkgs.writeShellScript "canoe-session" ''
    ${lib.getExe pkgs.canoe} "$@"
    status=$?
    ${systemctl} --user stop canoe-session.target
    exit $status
  '';

  # Canoe's session file, starting the session above. It keeps the name canoe.desktop, so
  # tuigreet's remembered session still matches.
  sessionPackage = pkgs.runCommand "canoe-session" { passthru.providedSessions = [ "canoe" ]; } ''
    install -Dm644 ${pkgs.canoe}/share/wayland-sessions/canoe.desktop \
      $out/share/wayland-sessions/canoe.desktop
    substituteInPlace $out/share/wayland-sessions/canoe.desktop \
      --replace-fail "Exec=${lib.getExe pkgs.canoe}" "Exec=${session}"
  '';
in
{
  # The desktop is Canoe (packages/canoe), a stacking Wayland compositor. It keeps the mode the
  # console left on the monitor, so its first frame is a page flip.
  services.displayManager.sessionPackages = [ sessionPackage ];

  systemd.user.targets.canoe-session = {
    description = "Canoe session";
    documentation = [ "man:systemd.special(7)" ];
    bindsTo = [ "graphical-session.target" ];
    wants = [ "graphical-session-pre.target" ];
    after = [ "graphical-session-pre.target" ];
  };

  # What Canoe's key bindings start: fuzzel (Super+Space) and swaylock (Super+L), which needs a PAM
  # service to check the password with. The terminal (Super+Shift+Return) is Ghostty, set below.
  environment.systemPackages = with pkgs; [
    fuzzel
    swaylock
  ];
  security.pam.services.swaylock = { };

  # Canoe reads its configuration only from ~/.config/canoe/canoe.toml. Its terminal is foot unless
  # `terminal_cmd` says otherwise.
  systemd.user.tmpfiles.users.philip.rules =
    let
      canoeConfig = (pkgs.formats.toml { }).generate "canoe.toml" {
        terminal_cmd = lib.getExe pkgs.ghostty;
        startup_cmds = [ "${startSession}" ];
      };
    in
    [ "L+ %h/.config/canoe/canoe.toml - - - - ${canoeConfig}" ];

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

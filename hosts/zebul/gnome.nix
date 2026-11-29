{
  config,
  lib,
  pkgs,
  ...
}:

let
  # System-wide monitors.xml, so mutter runs the monitor at 175Hz instead of the EDID-preferred
  # 60Hz, the same mode the console and cage are at, and its first commit is a page flip.
  # The monitor may appear on DP-1, DP-2, or DP-3 depending on GPU port assignment.
  #
  # The layout mode must be `logical`: mutter's native backend looks configurations up only under
  # its default layout mode, which is `logical`, so a `physical` one is never used.
  monitorsXml = pkgs.writeText "monitors.xml" ''
    <monitors version="2">
      <configuration>
        <layoutmode>logical</layoutmode>
        <logicalmonitor>
          <x>0</x>
          <y>0</y>
          <scale>1</scale>
          <primary>yes</primary>
          <monitor>
            <monitorspec>
              <connector>DP-1</connector>
              <vendor>GSM</vendor>
              <product>38GL950G</product>
              <serial>#ASOV/tjWDm7d</serial>
            </monitorspec>
            <mode>
              <width>3840</width>
              <height>1600</height>
              <rate>174.971</rate>
            </mode>
          </monitor>
        </logicalmonitor>
      </configuration>
      <configuration>
        <layoutmode>logical</layoutmode>
        <logicalmonitor>
          <x>0</x>
          <y>0</y>
          <scale>1</scale>
          <primary>yes</primary>
          <monitor>
            <monitorspec>
              <connector>DP-2</connector>
              <vendor>GSM</vendor>
              <product>38GL950G</product>
              <serial>#ASOV/tjWDm7d</serial>
            </monitorspec>
            <mode>
              <width>3840</width>
              <height>1600</height>
              <rate>174.971</rate>
            </mode>
          </monitor>
        </logicalmonitor>
      </configuration>
      <configuration>
        <layoutmode>logical</layoutmode>
        <logicalmonitor>
          <x>0</x>
          <y>0</y>
          <scale>1</scale>
          <primary>yes</primary>
          <monitor>
            <monitorspec>
              <connector>DP-3</connector>
              <vendor>GSM</vendor>
              <product>38GL950G</product>
              <serial>#ASOV/tjWDm7d</serial>
            </monitorspec>
            <mode>
              <width>3840</width>
              <height>1600</height>
              <rate>174.971</rate>
            </mode>
          </monitor>
        </logicalmonitor>
      </configuration>
    </monitors>
  '';
in
{
  services.xserver = {
    enable = true;
    updateDbusEnvironment = true;

    # See `nixos/modules/services/x11/xserver.nix` and the list of included packages.
    excludePackages = [ pkgs.xterm ];

    # Configure keymap in X11
    xkb.layout = "us";
    xkb.variant = "";
  };

  services.displayManager = {
    # Enable the GNOME Desktop Environment (minimal!), with the session's output in the journal.
    # greetd starts the session with its output on tty1, and gnome-session's first line ("Starting
    # GNOME session target") landed there in the moment before mutter draws. GDM's
    # gdm-wayland-session did this for us. systemd-cat execs gnome-session once it has
    # connected the output, so gnome-session is still the session's process.
    sessionPackages = [
      (pkgs.runCommand "gnome-session-sessions-in-journal"
        { passthru.providedSessions = pkgs.gnome-session.sessions.providedSessions; }
        ''
          mkdir -p $out/share/wayland-sessions
          # Only the Exec line: TryExec has to stay a bare path.
          sed 's|^Exec=|Exec=${lib.getExe' pkgs.systemd "systemd-cat"} --identifier=gnome-session |' \
            ${pkgs.gnome-session.sessions}/share/wayland-sessions/gnome.desktop \
            > $out/share/wayland-sessions/gnome.desktop
          grep -q '^Exec=.*systemd-cat' $out/share/wayland-sessions/gnome.desktop
        ''
      )
    ];
  };

  # Log in through greetd with tuigreet, a text greeter on tty1, in the console's font, so the boot
  # goes from bootvine's tree to the login and on to GNOME with no compositor in between: bootvine
  # (tty12) to tuigreet (tty1) is a switch between text consoles, and tty1 to mutter is a page flip.
  # tuigreet sets XDG_SESSION_TYPE, XDG_SESSION_DESKTOP and, from the session's DesktopNames,
  # XDG_CURRENT_DESKTOP, and clears tty1 and hides its cursor before the session starts. greetd's
  # PAM service stacks `login`, so pam_oo7 still unlocks the Secret Service.
  #
  # Without GDM, GNOME Shell doesn't offer to lock the screen: it only does when GDM answers on
  # D-Bus (`canLock()` in js/misc/loginManager.js).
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

  # AccountsService gives GNOME Shell and Settings your name and picture. GDM's module, and then
  # ReGreet's, turned it on.
  services.accounts-daemon.enable = true;

  # Turn on GNOME systemd packages
  systemd.packages = [
    pkgs.gnome-session
    pkgs.gnome-settings-daemon
    pkgs.gnome-shell
  ];

  environment.systemPackages = with pkgs; [
    # The GNOME shell is the core GNOME package
    gnome-shell

    # The GNOME settings daemon handles DPMS, power management, and other background tasks
    gnome-settings-daemon

    # The logs for GNOME
    gnome-logs

    # GNOME's Bluetooth agent
    gnome-bluetooth
  ];

  # Most of GNOME uses dconf, and this is the hook to NixOS.
  programs.dconf.enable = true;

  # Use GVFS to provide SMB and NFS mounting in GNOME (plus Trash)
  services.gvfs.enable = true;

  # oo7 is the Secret Service: libsecret's clients (git's credential helper, `secret-tool`) keep
  # their secrets in it. It replaces gnome-keyring, which needs gcr 3 where the rest of GNOME is on
  # gcr 4, and reads gnome-keyring's keyrings in ~/.local/share/keyrings. pam_oo7 unlocks it at
  # login, through `login`, which greetd's PAM service stacks.
  services.oo7.enable = true;

  # Enable the GCR SSH agent.
  services.gnome.gcr-ssh-agent.enable = true;

  # gsd-power and wireplumber query UPower at login and log errors when it's
  # not activatable.
  services.upower.enable = true;

  # Enable discovery of GNOME stuff. We'll try to get a smaller hammer over time.
  # Ideally, each different extension should end up adding its own thing here, I think.
  environment.pathsToLink = [ "/share" ];

  services.udev.packages = with pkgs; [
    # Force enable KMS modifiers for devices that require them.
    # https://gitlab.gnome.org/GNOME/mutter/-/merge_requests/1443
    mutter
  ];

  # Various customizations of GNOME.
  users.users.philip.packages = with pkgs; [
    # `apostrophe` lets me edit Markdown in style with a GNOME-native application.
    # https://apps.gnome.org/Apostrophe/
    apostrophe

    # `dconf-editor` is a GSettings editor for GNOME.
    # https://wiki.gnome.org/Apps/DconfEditor
    dconf-editor

    # `gnome-calculator` solves mathematical equations
    # https://wiki.gnome.org/Apps/Calculator
    gnome-calculator

    # `gnome-characters` finds and copies any Unicode character by name or code point.
    # https://apps.gnome.org/Characters/
    gnome-characters

    # `gnome-control-center` allows controlling settings in the GNOME desktop
    # https://gitlab.gnome.org/GNOME/gnome-control-center
    gnome-control-center

    # `gnome-font-viewer` does what it says on the tin: it views fonts.
    # https://gitlab.gnome.org/GNOME/gnome-font-viewer
    gnome-font-viewer

    # `gnome-sound-recorder` is a simple and modern sound recorder.
    # https://wiki.gnome.org/Apps/SoundRecorder
    gnome-sound-recorder

    # Utility used in the GNOME desktop environment for taking screenshots
    # https://gitlab.gnome.org/GNOME/gnome-screenshot
    gnome-screenshot

    # `nautilus` is the file manager for GNOME. It's also known as "Files".
    # https://apps.gnome.org/Nautilus/
    nautilus

    # `secret-tool` (from libsecret) stores and retrieves passwords in the Secret Service from the CLI.
    # https://gnome.pages.gitlab.gnome.org/libsecret/
    libsecret

    # A simple app icon taskbar. Show running apps and favorites on the main panel.
    # https://extensions.gnome.org/extension/4944/app-icons-taskbar/
    gnomeExtensions.app-icons-taskbar

    # Adds a clock to the desktop.
    # https://extensions.gnome.org/extension/5156/desktop-clock/
    gnomeExtensions.desktop-clock

    # `gnome-connections` is a remote desktop client for the GNOME desktop environment.
    # https://gitlab.gnome.org/GNOME/connections
    gnome-connections

    # `loupe` is a simple image viewer application written with GTK4 and Rust.
    # https://gitlab.gnome.org/GNOME/loupe
    loupe
  ];

  # Enable XDG portal support
  xdg.portal.enable = true;
  xdg.portal.configPackages = [ pkgs.gnome-session ];
  xdg.portal.extraPortals = [
    pkgs.xdg-desktop-portal-gnome
    pkgs.xdg-desktop-portal-gtk
  ];

  # Mutter reads ~/.config/monitors.xml first, then this one: g_get_system_config_dirs() includes
  # /etc/xdg/.
  # See mutter/src/backends/meta-monitor-config-store.c
  environment.etc."xdg/monitors.xml".source = monitorsXml;
}

{ lib, pkgs, ... }:

{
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
}

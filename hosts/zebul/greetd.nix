{ lib, pkgs, ... }:

let
  # The device unit for NVIDIA's framebuffer, by the alias the udev rule below gives it.
  nvidiaFramebuffer = "sys-subsystem-graphics-devices-nvidia\\x2dfb.device";
in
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

  # Give the greeter its own PAM service, without pam_systemd, so logind registers no session for it
  # and starts no user manager. greetd uses greetd-greeter for the greeter when it exists and the
  # greetd service otherwise. user@999 did nothing for tuigreet, but greetd waited for it to start
  # before showing the greeter, and it took 0.86 s at boot, 0.70 s of it enumerating devices while
  # their drivers were still probing. Logins still go through the greetd service, pam_systemd and
  # pam_oo7 included.
  security.pam.services.greetd-greeter = { };

  # Where tuigreet's --remember and --remember-session keep the last user and session.
  systemd.tmpfiles.rules = [ "d /var/cache/tuigreet 0755 greeter greeter -" ];

  # Start greetd as soon as it's ordered to, the moment bootvine hands the console over. The module's
  # `Type=idle` keeps boot messages off a text greeter by holding it back while jobs are pending,
  # for up to 5 seconds, which it always took. bootvine keeps systemd's status lines off the console
  # for the rest of the boot, even after it hands over, and the kernel's console messages are kept
  # to errors (boot.nix), so there is nothing to wait for.
  systemd.services.greetd.serviceConfig.Type = lib.mkForce "simple";

  # Show the greeter once NVIDIA's framebuffer has the console. nvidia_drm takes it over from the
  # boot framebuffer as it loads, dropping it to an 80x25 placeholder and back to 480x100, and
  # tuigreet doesn't redraw when its terminal is resized, so a greeter drawn before that was left
  # garbled. Tag NVIDIA's framebuffer for systemd, which udev sees as the takeover finishes, and
  # have greetd wait for it, about 0.4 s after the GPU probe lets go of the console. If it never
  # comes, greetd starts anyway after 20 s.
  services.udev.extraRules = ''
    SUBSYSTEM=="graphics", KERNEL=="fb[0-9]*", ATTR{name}=="nvidia-drmdrmfb", TAG+="systemd", ENV{SYSTEMD_ALIAS}+="/sys/subsystem/graphics/devices/nvidia-fb"
  '';
  systemd.services.greetd = {
    wants = [ nvidiaFramebuffer ];
    after = [ nvidiaFramebuffer ];
  };
  systemd.units.${nvidiaFramebuffer} = {
    overrideStrategy = "asDropin";
    text = ''
      [Unit]
      JobRunningTimeoutSec=20s
    '';
  };
}

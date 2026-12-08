# Notifications are Lucent's (packages/lucent): D-Bus starts it for a notification, and it exits
# once the last one closes. Nothing runs `lucent` by name, so it's not on PATH.
#
# This installs the D-Bus activation file itself, in place of the package's, so that it can start
# Lucent with `--config` and `programs.lucent.settings`, the same for everyone, with nothing in
# anyone's ~/.config. Without settings, it starts Lucent plainly, and Lucent reads each user's
# ~/.config/lucent/config.toml. The file is named after the D-Bus name it activates, as dbus-broker
# wants, which the package's isn't.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (lib) mkOption;
  cfg = config.programs.lucent;
  toml = pkgs.formats.toml { };
  lucentToml = toml.generate "lucent.toml" cfg.settings;
  command = [
    (lib.getExe cfg.package)
  ]
  ++ lib.optionals (cfg.settings != { }) [
    "--config"
    "${lucentToml}"
  ];
in

{
  options.programs.lucent = {
    package = lib.mkPackageOption pkgs "lucent" { };

    settings = mkOption {
      type = toml.type;
      default = { };
      description = ''
        Lucent's configuration, as config.toml takes it. `lucent --default-config` prints the
        default, with every setting.
      '';
      example = lib.literalExpression ''
        {
          general.timeout = 15000;
          theme.preset = "opaque";
        }
      '';
    };
  };

  config.services.dbus.packages = [
    (pkgs.writeTextDir "share/dbus-1/services/org.freedesktop.Notifications.service" ''
      [D-BUS Service]
      Name=org.freedesktop.Notifications
      Exec=${lib.escapeShellArgs command}
    '')
  ];
}

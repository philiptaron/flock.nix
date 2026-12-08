# wayshot (packages/wayshot) takes screenshots. `programs.wayshot.settings` is its configuration,
# and `programs.wayshot.finalPackage` runs it with that, through `--config`, so the configuration
# is the same for everyone and nothing goes in anyone's ~/.config. It isn't put on PATH; whatever
# starts it, such as a compositor's hotkeys, runs the final package from the store.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (lib) mkOption;
  cfg = config.programs.wayshot;
  toml = pkgs.formats.toml { };
  wayshotToml = toml.generate "wayshot.toml" cfg.settings;
in

{
  options.programs.wayshot = {
    package = lib.mkPackageOption pkgs "wayshot" { };

    settings = mkOption {
      type = toml.type;
      default = { };
      description = ''
        wayshot's configuration, as config.toml takes it. A [base] table leaves every key it doesn't
        set unset rather than at wayshot's default, so one that sets any has to say `file` too.
      '';
      example = lib.literalExpression ''
        {
          base = {
            file = true;
            clipboard = true;
          };
          file.path = "~/Pictures/Screenshots";
        }
      '';
    };

    finalPackage = mkOption {
      type = lib.types.package;
      readOnly = true;
      description = ''
        wayshot, run with `settings` as its configuration. It takes `--config` only once, so this
        one can't be given another.
      '';
    };
  };

  config.programs.wayshot.finalPackage = pkgs.symlinkJoin {
    name = "wayshot-configured";
    paths = [ cfg.package ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/wayshot --add-flags "--config ${wayshotToml}"
    '';
    meta.mainProgram = "wayshot";
  };
}

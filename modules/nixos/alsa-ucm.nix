# The ALSA use case configurations (UCM) that PipeWire reads, chosen without rebuilding alsa-lib.
#
# UCM files say how to drive each sound card: which PCM device is which output, which controls to
# set. alsa-lib links in the alsa-ucm-conf it was built with, so changing that package everywhere
# rebuilds everything that takes alsa-lib, browsers and Electron included. Only what drives the
# cards reads them, though, and here that is PipeWire and WirePlumber, which `ALSA_CONFIG_UCM2`
# points at `hardware.alsa.ucm.package` instead. Every other program keeps its alsa-lib's own
# files, which match the version that reads them.
{
  config,
  lib,
  ...
}:

let
  cfg = config.hardware.alsa.ucm;
  pipewire = config.services.pipewire;
  environment = lib.mkIf (cfg.package != null) {
    ALSA_CONFIG_UCM2 = "${cfg.package}/share/alsa/ucm2";
  };
  wireplumberEnvironment = lib.mkIf pipewire.wireplumber.enable environment;
in

{
  options.hardware.alsa.ucm.package = lib.mkOption {
    type = lib.types.nullOr lib.types.package;
    default = null;
    description = ''
      The UCM files for PipeWire and WirePlumber, an alsa-ucm-conf with patches for this machine's
      cards, say. When null, they use the ones alsa-lib was built with.
    '';
    example = lib.literalExpression ''
      pkgs.alsa-ucm-conf.overrideAttrs (old: {
        patches = old.patches or [ ] ++ [ ./0001-my-card.patch ];
      })
    '';
  };

  config = lib.mkIf pipewire.enable (
    lib.mkMerge [
      (lib.mkIf pipewire.systemWide {
        systemd.services.pipewire.environment = environment;
        systemd.services.wireplumber.environment = wireplumberEnvironment;
      })
      (lib.mkIf (!pipewire.systemWide) {
        systemd.user.services.pipewire.environment = environment;
        systemd.user.services.wireplumber.environment = wireplumberEnvironment;
      })
    ]
  );
}

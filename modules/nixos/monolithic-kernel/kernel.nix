# Build a kernel with no support for modules, for boot.monolithicKernel.
#
# Import this rather than callPackage it: the result has to keep manualConfig's own `override`, by which
# NixOS adds boot.kernelPatches.
{
  lib,
  pkgs,

  version,
  modDirVersion,
  src,
  kernelPatches,
  # The whole config, with CONFIG_MODULES off and CONFIG_CMDLINE_BOOL on
  configfile,
  # The settings of the drivers (boot.monolithicKernel.commandLine). What the boot loader passes comes
  # after them, and so wins.
  commandLine,
}:

(pkgs.linuxKernel.manualConfig {
  inherit
    version
    modDirVersion
    src
    kernelPatches
    configfile
    ;
}).overrideAttrs
  (old: {
    # The settings aren't in the config that Nix reads, since some come from packages for this kernel.
    postConfigure = (old.postConfigure or "") + ''
      scripts/config --file "$buildRoot/.config" --set-str CMDLINE ${lib.escapeShellArg commandLine}
      make "''${makeFlags[@]}" olddefconfig
      grep -qxF CONFIG_CMDLINE=\"${lib.escapeShellArg commandLine}\" "$buildRoot/.config"
    '';

    # NixOS and kmod know what's built in by an index beside the modules, or here, where they'd be.
    postInstall = ''
      index=$out/lib/modules/${modDirVersion}
      mkdir -p "$index"
      cp "$buildRoot"/modules.builtin{,.modinfo} "$index/"
      touch "$index/modules.order"
      ${lib.getExe' pkgs.kmod "depmod"} -b "$out" -a ${modDirVersion}
    ''
    + old.postInstall;
  })

{ lib, pkgs, ... }:

{
  boot.kernelPackages = pkgs.linuxKernel.packages.linux_7_3;

  # Suppress the codec-less AMD HD-audio controller (0000:17:00.6) that this
  # MSI X670E board exposes. It has no codec wired to it, so every boot logs
  # "snd_hda_intel 0000:17:00.6: no codecs found!" and registers an empty
  # card. Audio actually runs through the MSI USB audio device (see
  # ../sound.nix). This mirrors the kernel's existing denylist entry for the
  # sibling MSI X870E Tomahawk; it is in upstreamable form for alsa-devel.
  boot.kernelPatches = [
    {
      name = "hda/intel: denylist codec-less HDA controller on MSI X670E Carbon";
      patch = ./0001-hda-intel-denylist-x670e-carbon.patch;
    }

    # Build Terminus 8x16 into the kernel, and draw the console in it from the kernel's first line
    # on. setfont can't do that: the console starts in a built-in font until systemd-vconsole-setup
    # runs, and fbcon goes back to a built-in font whenever it moves to a new framebuffer, as when
    # nvidia-drm takes over from simpledrm. With the font built in, the console, and bootvine on it,
    # is in one font throughout. The patch is generated: see terminus-8x16/default.nix.
    {
      name = "lib/fonts: add Terminus 8x16 font";
      patch = pkgs.callPackage ./terminus-8x16 { };
      structuredExtraConfig.FONT_TER8x16 = lib.kernel.yes;
    }
  ];

  boot.kernelParams = [ "fbcon=font:TER8x16" ];
}

{ lib, pkgs, ... }:

{
  # modules.txt lists the modules zebul loads, one name per line, the form `make localmodconfig
  # LSMOD=modules.txt` takes, for a config cut down from nixpkgs' to build in a fraction of the time:
  # nixpkgs' builds about 7,500 modules and zebul loads about 170. It's a snapshot of /proc/modules
  # (`cut -d ' ' -f 1 /proc/modules | sort`), so add to it whatever turns out to be missing.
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

    # The MSI USB audio device's snd-usb-audio probe switches each of its 68 altsettings in and out
    # and sets each one's sample rate, about 5 seconds every boot, before PipeWire can see the card
    # that feeds the Polk. QUIRK_FLAG_SKIP_IFACE_SETUP skips that, as upstream does for the sibling
    # MSI MAG X570S. From the alc4080-x670e-carbon-skip-iface-setup-7.3.8 branch of the Linux h
    # clone; its alc4080-x670e-carbon-skip-iface-setup branch has it on mainline, for alsa-devel.
    {
      name = "ALSA: usb-audio: Skip probe-time interface setup for MSI X670E Carbon";
      patch = ./0001-usb-audio-skip-iface-setup-x670e-carbon.patch;
    }

    # The same MSI USB audio device takes 0.8 s to answer each request for its configuration
    # descriptor, whatever its length, and the kernel asks twice, for the header and then the whole
    # thing: 1.7 s before the card that feeds the Polk can even start probing. A USB quirk asks once,
    # for 4096 bytes. From the usb-one-config-request-x670e-carbon-7.3.8 branch of the Linux h clone.
    {
      name = "USB: core: Fetch the whole configuration in one request when slow";
      patch = ./0001-USB-core-Fetch-the-whole-configuration-in-one-reques.patch;
    }

    # The MSI USB audio device's snd-usb-audio probe asks a clock for its sample rates twice per
    # altsetting, though the answer depends only on the clock: 158 requests for 6 answers, at 3 to
    # 6 ms each, 0.74 s of every boot before the card that feeds the Polk exists. Ask each clock
    # once per probe. From the usb-audio-clock-range-cache-7.3.8 branch of the Linux h clone; its
    # usb-audio-clock-range-cache branch has it on mainline, for alsa-devel.
    {
      name = "ALSA: usb-audio: Ask each clock for its sample rates once per probe";
      patch = ./0001-ALSA-usb-audio-Ask-each-clock-for-its-sample-rates-o.patch;
    }

    # initcall_debug reports each module's init as taking the time since whichever initcall started
    # last, because one shared start time is overwritten as udev loads modules in parallel: nvidia's
    # 1.57 s probe came out as 27 ms. Time each initcall separately. From the
    # initcall-debug-calltime-7.3.8 branch of the Linux h clone; its initcall-debug-calltime branch
    # has it on mainline.
    {
      name = "init: Time each initcall separately for initcall_debug";
      patch = ./0001-init-Time-each-initcall-separately-for-initcall_debu.patch;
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

{ lib, pkgs, ... }:

let
  # The kernel whose version, source and config zebul's is made from
  stock = pkgs.linuxKernel.kernels.linux_7_3;
  stockPackages = pkgs.linuxKernel.packages.linux_7_3;

  nvidia = {
    inherit (stockPackages.nvidiaPackages.latest) version;
    inherit (stockPackages.nvidiaPackages.latest.open) src;
  };
  # The prebuilt parts of NVIDIA's driver, for make: a patch can't carry an object file.
  nvidiaObjects =
    let
      objects = pkgs.callPackage ./nvidia/objects.nix nvidia;
    in
    [
      "NVIDIA_BINARY_OBJECT=${objects}/nv-kernel.o"
      "NVIDIA_MODESET_BINARY_OBJECT=${objects}/nv-modeset-kernel.o"
    ];
in
{
  # ../../../modules/nixos/monolithic-kernel builds the kernel, with every driver in it, and says how to
  # change what it has.
  # - modules.txt is a snapshot of the modules zebul had loaded when its kernel still had them
  # - modules-wanted.txt has those to build besides, for what's only plugged in or started now and then
  # - force.config has options to set over that
  boot.monolithicKernel = {
    enable = true;
    inherit stock;
    configfile = ./config;
    modules = [
      ./modules.txt
      ./modules-wanted.txt
    ];
    force = [ ./force.config ];
    makeFlags = nvidiaObjects;
  };

  # It makes a screen when it starts, which would be the console's
  boot.extraModprobeConfig = ''
    options vkms create_default_dev=0
  '';

  # The commands for ZFS, which is built in. No pool is mounted at boot, so NixOS's services for
  # it are left out. Pools keep the ID of the host that has them.
  environment.systemPackages = [ pkgs.zfs_master ];
  networking.hostId = "69281921";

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

    # The driver for the board's fan controller, which fancontrol uses (../hardware.nix). It's not in
    # the kernel upstream; the patch is generated from nixpkgs' package of it: see
    # nct6687/default.nix. force.config turns it on.
    {
      name = "hwmon: add nct6687";
      patch = pkgs.callPackage ./nct6687 { inherit (stockPackages.nct6687d) src; };
    }

    # NVIDIA's open driver, which isn't in the kernel upstream either. The version is that of
    # the driver's userspace (../hardware.nix), and the patch is generated: see nvidia/default.nix.
    # force.config turns it on.
    {
      name = "gpu: import NVIDIA's open kernel modules";
      patch = pkgs.callPackage ./nvidia nvidia;
    }
  ]
  # What builds NVIDIA's driver into the kernel, from the zebul-7.3.11 branch of the Linux h clone. The
  # first gives a directory a list of what the kernel exports, which NVIDIA's conftest.sh asks about, by
  # building it after the others.
  #
  # The last seven are for the boot. fbcon waits for nvidia-drm, so that the driver can start the GPU without
  # the console lock, which PID 1 needs: it waited 1.35 s for that. fbcon starts on simpledrm if the driver
  # fails, or after 10 s. The driver starts once DRM is there, not after every other one, and clears its
  # uncached buffers and looks for PCI devices faster, and asks for the GPU's UUID when the GPU is running,
  # not before.
  ++
    map
      (patch: {
        name = lib.removeSuffix ".patch" (baseNameOf patch);
        inherit patch;
      })
      [
        ./nvidia/0001-kbuild-build-directories-that-ask-for-the-kernel-s-e.patch
        ./nvidia/0002-gpu-build-NVIDIA-s-open-kernel-modules-with-the-kern.patch
        ./nvidia/0003-gpu-nvidia-open-Probe-the-GPU-synchronously.patch
        ./nvidia/0004-gpu-nvidia-open-Leave-DMODULE-to-the-kernel-s-build.patch
        ./nvidia/0005-gpu-nvidia-open-Link-the-files-the-modules-share-onc.patch
        ./nvidia/0006-gpu-nvidia-open-Let-the-driver-be-built-in.patch
        ./nvidia/0007-gpu-nvidia-open-Have-suspend-wait-while-the-built-in.patch
        ./nvidia/0008-fbcon-Let-a-driver-hold-off-the-deferred-takeover.patch
        ./nvidia/0009-gpu-nvidia-open-Start-fbcon-on-nvidia-drm.patch
        ./nvidia/0010-gpu-nvidia-open-Don-t-make-init-wait-for-the-console.patch
        ./nvidia/0011-gpu-nvidia-open-Start-right-after-DRM.patch
        ./nvidia/0012-gpu-nvidia-open-Clear-uncached-memory-8-bytes-at-a-ti.patch
        ./nvidia/0013-gpu-nvidia-open-Only-search-one-bus-for-a-PCI-device.patch
        ./nvidia/0014-gpu-nvidia-open-Get-the-GPU-s-UUID-once-it-runs.patch
      ];
}

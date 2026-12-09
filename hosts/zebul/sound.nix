{ lib, pkgs, ... }:

let
  amixer = lib.getExe' pkgs.alsa-utils "amixer";
  # For one boot: aplay's settings and any underruns, in the journal, to see why the chime's first
  # half-second came out garbled once it started before greetd.
  systemdCat = lib.getExe' pkgs.systemd "systemd-cat";
in
{
  # Zebul audio topology
  # =====================
  #
  # This machine (MSI X670E board, EVGA GA102/RTX 3090 Ti) exposes *three*
  # independent audio subsystems. Only one of them is actually used, so the
  # boot log is noisy with failures from the other two. None of that is a
  # problem; the notes below exist so we don't keep re-investigating it.
  #
  # 1. MSI onboard USB audio chip  -- THE ONE WE USE
  #      USB id 0db0:d6e7 "Micro Star International USB Audio", wired internally
  #      to the AMD 600-series chipset USB controller (0000:14:00.0, port 3-9).
  #      It shows up as ALSA card "Generic USB Audio" / PipeWire node
  #      "alsa_output.usb-Generic_USB_Audio-00.HiFi__SPDIF__sink".
  #      Its optical S/PDIF output feeds the Polk soundbar. This path works on
  #      every boot and is the default sink. The no-suspend rule below keeps it
  #      from dropping clock lock (see comment on the rule).
  #
  # 2. Realtek ALC1220 analog codec  -- DEAD, UNUSED
  #      PCI 0000:17:00.6 "AMD Ryzen HD Audio Controller", DeviceName "Realtek
  #      ALC1220". The codec has NEVER enumerated on this machine -- every boot
  #      logs:
  #          snd_hda_intel 0000:17:00.6: no codecs found!
  #      and ALSA registers an empty card2 with no codec#0. This drives the
  #      analog 3.5mm jacks, which we don't use. The message is harmless; do
  #      not chase it unless the analog jacks are ever actually needed (then
  #      it's a BIOS "HD Audio Controller" / kernel-quirk investigation).
  #
  # 3. Nvidia GA102 HDMI/DP audio  -- WORKS, but effectively unusable here
  #      PCI 0000:01:00.1, ALSA card "HDA NVidia". The codec enumerates fine.
  #      The only sink the GPU sees is the LG 38GL950G monitor on DisplayPort
  #      (card1-DP-3, valid audio ELD), and that monitor has no speakers -- only
  #      a headphone passthrough jack. No HDMI device (e.g. the soundbar over
  #      HDMI/ARC) ever completes an audio handshake: all HDMI pins read
  #      monitor_present=0. So "Nvidia audio doesn't work" is expected -- there's
  #      simply nowhere for its output to go. Stay on the optical S/PDIF path.

  # The S/PDIF output is one USB interface that snd-usb-audio splits into two PCM devices: device 2
  # has the interface's PCM altsets, and device 3 only an IEC61937 one, for compressed audio. The
  # ALC4080's UCM files send S/PDIF to device 3 unless the board is listed for device 2, as some
  # MSI and ASUS boards are. The patch lists this one, from a commit on the
  # alc4080-x670e-carbon-spdif branch of philiptaron/alsa-ucm-conf, sent upstream; the h clone's
  # alc4080-x670e-carbon-spdif-1.2.16.1 branch has it on the release nixpkgs builds.
  hardware.alsa.ucm.package = pkgs.alsa-ucm-conf.overrideAttrs (old: {
    patches = old.patches or [ ] ++ [
      ./alsa-ucm-conf/0001-USB-Audio-ALC4080-correct-S-PDIF-PCM-device-for-USB-.patch
    ];
  });

  # As the MSI's USB audio comes up, around when greetd starts, the login chime
  # (packages/login-chime) plays on the S/PDIF output, straight to ALSA, from udev, as the card's
  # control device, the last of its devices, is added. The S/PDIF switch goes on first, as the UCM
  # files switch it on, since no sound server has set the card up yet. The chime opens with an
  # oboe's F alone, which is what the Polk swallows while it locks on; the bassoons come in after
  # that, heard whole.
  #
  # Until the chime is done, udev holds back the card's own event that marks it initialized,
  # SOUND_INITIALIZED, and PipeWire leaves a card alone until then, so a login partway through
  # sets the card up once the chime is done, rather than finding it busy. amixer takes the
  # control's name unquoted, since udev quotes it.
  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="sound", KERNEL=="controlC*", ATTRS{id}=="Audio", \
      RUN+="${amixer} -q -c Audio cset 'name=PCM Playback Switch,index=2' on", \
      RUN+="${pkgs.runtimeShell} -c '${lib.getExe pkgs.login-chime} -v -D hw:CARD=Audio,DEV=2 2>&1 | ${systemdCat} -t login-chime'"
  '';

  # Keep the S/PDIF sink always running so the Polk soundbar never loses clock lock.
  # Without this, PipeWire suspends the node when idle, the S/PDIF transmitter stops
  # sending valid frames, and the soundbar fails to re-acquire sync. It also starts running as
  # soon as WirePlumber sets it up, rather than when something first plays: the login chime's
  # signal stops with it, and the Polk would swallow the start of that first sound while it locked
  # on again.
  environment.etc."wireplumber/wireplumber.conf.d/51-spdif-no-suspend.conf".text = ''
    monitor.alsa.rules = [
      {
        matches = [
          {
            node.name = "alsa_output.usb-Generic_USB_Audio-00.HiFi__SPDIF__sink"
          }
        ]
        actions = {
          update-props = {
            session.suspend-timeout-seconds = 0
            node.always-process = true
          }
        }
      }
    ]
  '';

  # Every user's manager listens on PipeWire's sockets, the greeter's included, which plays
  # nothing: the login chime plays from udev. The sockets are conditioned on a user who isn't a
  # system user, in drop-ins, since patching the pipewire package would rebuild all that takes it.
  systemd.user.sockets.pipewire.unitConfig.ConditionUser = "!@system";
  systemd.user.sockets.pipewire-pulse.unitConfig.ConditionUser = "!@system";
}

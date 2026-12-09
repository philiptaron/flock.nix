{ pkgs, ... }:

let
  # The login chime plays on the S/PDIF output, PCM device 2 of the MSI's USB audio, switched on as
  # the UCM files switch it on, at the volume used in the session, and is timed on the webcam's
  # microphone. At login, the session starts the S/PDIF output again.
  login-chime = pkgs.login-chime.override {
    card = "Audio";
    device = 2;
    controls = [ "name='PCM Playback Switch',index=2" ];
    volume = 0.71;
    microphone = "C920";
    output = "alsa_output.usb-Generic_USB_Audio-00.HiFi__SPDIF__sink";
  };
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

  # When greetd starts, the greeter plays the login chime (packages/login-chime) on the S/PDIF
  # output, straight to ALSA. The chime opens with an oboe's A alone, which is what the Polk
  # swallows while it locks on; login-chime listens for it on the webcam and says in the journal how
  # long the Polk took (`journalctl -b _SYSTEMD_USER_UNIT=login-chime.service`). The bassoons come
  # in after that, heard whole. login-chime.session hands the S/PDIF output over to the session:
  # its WirePlumber waits for the chime to be done, and the output starts again at login, so the
  # Polk locks on before anything in the session plays.
  users.users.greeter.packages = [ login-chime ];
  users.users.philip.packages = [ login-chime.session ];

  # Keep the S/PDIF sink always running so the Polk soundbar never loses clock lock.
  # Without this, PipeWire suspends the node when idle, the S/PDIF transmitter stops
  # sending valid frames, and the soundbar fails to re-acquire sync.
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
          }
        }
      }
    ]
  '';
}

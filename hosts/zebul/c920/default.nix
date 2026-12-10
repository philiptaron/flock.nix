# The Logitech HD Pro Webcam C920 (046d:082d): its camera, and its microphone, which sound-test
# listens on.
{ pkgs, ... }:

{
  # The webcam's snd-usb-audio probe switches each of its microphone's three altsettings in and out
  # and sets each one's sample rate, 232 ms of a 279 ms probe on every boot, since it takes 56 ms
  # to switch an interface. snd-usb-audio probes one device at a time, so the card that feeds the
  # Polk waits behind it whenever they probe together. QUIRK_FLAG_SKIP_IFACE_SETUP skips that, as
  # for the MSI audio (../kernel). From the c920-skip-iface-setup-7.3.8 branch of the Linux h clone;
  # its c920-skip-iface-setup branch has it on mainline, for alsa-devel.
  boot.kernelPatches = [
    {
      name = "ALSA: usb-audio: Skip probe-time interface setup for Logitech C920";
      patch = ./0001-ALSA-usb-audio-Skip-probe-time-interface-setup-for-L.patch;
    }
  ];

  # Keep the webcam out of USB autosuspend. Its sleeping is all cost: whatever opens it next waits
  # ~0.3 s for it to wake, or ~2 s when the kernel resets it rather than resuming it, as it does on
  # the first wake after boot. WirePlumber probes the ALSA cards one at a time on its main thread,
  # the webcam's microphone among them, so every card after it waits too.
  services.udev.packages = [
    (pkgs.replaceVarsWith {
      name = "90-logitech-c920-no-autosuspend.rules";
      src = ./no-autosuspend.rules;
      dir = "etc/udev/rules.d";
      replacements.shell = pkgs.runtimeShell;
    })
  ];
}

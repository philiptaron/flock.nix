# The Logitech HD Pro Webcam C920 (046d:082d): its camera, and its microphone, which sound-test
# listens on.
{ pkgs, ... }:

{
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

# nixpkgs' logitech-udev-rules (Solaar's, solaar.udev) and one more, which keeps the C920 webcam out
# of USB autosuspend. Its sleeping is all cost: whatever opens it next waits ~0.3s for it to wake,
# or ~2s when the kernel resets it rather than resuming it, as it does on the first wake after
# boot. WirePlumber probes the ALSA cards one at a time on its main thread, the webcam's microphone
# among them, so every card after it waits too.
{
  prev,
  replaceVars,
  runCommand,
  runtimeShell,
}:

let
  c920 = replaceVars ./c920-no-autosuspend.rules { shell = runtimeShell; };
in
runCommand prev.logitech-udev-rules.name { inherit (prev.logitech-udev-rules) meta; } ''
  mkdir -p $out/etc/udev/rules.d
  ln -s ${prev.logitech-udev-rules}/etc/udev/rules.d/* $out/etc/udev/rules.d/
  ln -s ${c920} $out/etc/udev/rules.d/90-logitech-c920-no-autosuspend.rules
''

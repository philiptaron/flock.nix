# `sound-test` plays "front left" and "front right" through the default output and listens for them
# on the webcam's microphone, then says whether it heard each. See sound-test.sh.
{
  coreutils,
  gawk,
  jq,
  pipewire,
  sound-theme-freedesktop,
  sox,
  writeShellApplication,
}:

writeShellApplication {
  name = "sound-test";
  runtimeInputs = [
    coreutils
    gawk
    jq
    pipewire
    sox
  ];
  runtimeEnv.SOUNDS = "${sound-theme-freedesktop}/share/sounds/freedesktop/stereo";
  text = builtins.readFile ./sound-test.sh;
}

# `login-sound` starts the default output with a tone, times how long its receiver takes to lock on
# by listening on the webcam's microphone, and then plays the login sound. See login-sound.sh.
#
# The tone is 440 Hz for 2.5 seconds, quiet, fading out at the end. A receiver that is still locking
# on swallows its start, so it starts at full level, past the briefest fade against a click, and
# what's heard first marks the lock.
{
  coreutils,
  gawk,
  jq,
  lib,
  pipewire,
  runCommand,
  sound-theme-freedesktop,
  sox,
  writeShellApplication,
}:

let
  tone = runCommand "login-sound-tone.wav" { nativeBuildInputs = [ sox ]; } ''
    sox -n -r 48000 -c 2 -b 16 $out synth 2.5 sine 440 fade q 0.02 2.5 0.8 gain -20
  '';
in
writeShellApplication {
  name = "login-sound";
  runtimeInputs = [
    coreutils
    gawk
    jq
    pipewire
    sox
  ];
  runtimeEnv = {
    TONE = tone;
    LOGIN_SOUND = "${sound-theme-freedesktop}/share/sounds/freedesktop/stereo/service-login.oga";
  };
  text = builtins.readFile ./login-sound.sh;
  meta = {
    description = "Time an output's receiver locking on, by ear, then play the login sound";
    platforms = lib.platforms.linux;
  };
}

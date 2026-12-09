# `login-sound` starts the default output with the login chime, times how long its receiver takes
# to lock on by listening on the webcam's microphone, and says so. See login-sound.sh.
#
# The chime is a double-reed cadence, built by chime.py: an oboe's A, alone from the start, which
# the receiver swallows while it locks on and the microphone listens for, then bassoons on an A7
# resolving to D. Here it gets a room, and loses anything above where the reeds reach, which is
# only the hiss of their breath. It is quiet: 14 dB below full scale at its loudest.
{
  coreutils,
  gawk,
  jq,
  lib,
  pipewire,
  python3,
  runCommand,
  sox,
  writeShellApplication,
}:

let
  chime =
    runCommand "login-chime.wav"
      {
        nativeBuildInputs = [
          (python3.withPackages (ps: [ ps.numpy ]))
          sox
        ];
      }
      ''
        python3 -P ${./chime.py} dry.wav
        sox dry.wav -r 48000 -c 2 -b 16 $out lowpass 5000 remix 1 1 \
          reverb 45 50 85 100 25 pad 0 0.4 gain -n -14 dither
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
  runtimeEnv.CHIME = chime;
  text = builtins.readFile ./login-sound.sh;
  passthru = { inherit chime; };
  meta = {
    description = "Play the login chime, timing the output's receiver locking on, by ear";
    platforms = lib.platforms.linux;
  };
}

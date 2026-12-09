# The login chime: a double-reed cadence, built by chime.py. An oboe's F, alone from the start,
# which an S/PDIF receiver swallows while it locks on, then bassoons on an F7 resolving to
# B-flat. Here it gets a room, and loses anything above where the reeds reach, which is only the
# hiss of their breath. It is quiet: 14 dB below full scale at its loudest, before its volume, which
# `login-chime.override { volume = ...; }` sets, as wpctl takes it, on a cubic scale.
#
# The chime is share/login-chime/chime.wav; what plays it, and when, is the system's to say.
{
  lib,
  python3,
  sox,
  stdenvNoCC,
}:

lib.makeOverridable (
  {
    volume ? 1,
  }:
  stdenvNoCC.mkDerivation {
    pname = "login-chime";
    version = "0";

    src = lib.fileset.toSource {
      root = ./.;
      fileset = ./chime.py;
    };

    nativeBuildInputs = [
      (python3.withPackages (ps: [ ps.numpy ]))
      sox
    ];

    buildPhase = ''
      runHook preBuild
      python3 -P chime.py dry.wav
      sox -R dry.wav -r 48000 -c 2 -b 16 chime.wav lowpass 5000 remix 1 1 \
        gain -3 reverb 45 50 85 100 25 pad 0 0.25 gain -n -14 \
        vol ${builtins.toJSON (volume * volume * volume)} dither
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      install -Dm644 chime.wav $out/share/login-chime/chime.wav
      runHook postInstall
    '';

    meta = {
      description = "A login chime: an oboe's F, then bassoons on an F7 resolving to B-flat";
      platforms = lib.platforms.all;
    };
  }
) { }

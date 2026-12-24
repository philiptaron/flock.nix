# The login chime: a double-reed cadence. An oboe's F alone, then bassoons on an F7 resolving to
# B-flat, in a small room, 14 dB below full scale at its loudest.
{
  alsa-utils,
  lib,
  makeWrapper,
  python3,
  sox_ng,
  stdenvNoCC,
}:

stdenvNoCC.mkDerivation {
  pname = "login-chime";
  version = "0";

  src = lib.fileset.toSource {
    root = ./.;
    fileset = ./chime.py;
  };

  nativeBuildInputs = [
    makeWrapper
    (python3.withPackages (ps: [ ps.numpy ]))
    sox_ng
  ];

  buildPhase = ''
    runHook preBuild
    python3 -P chime.py dry.wav
    sox -R dry.wav -r 48000 -c 2 -b 16 chime.wav lowpass 5000 remix 1 1 \
      gain -3 reverb 45 50 85 100 25 pad 0 0.25 gain -n -14 dither
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm644 chime.wav $out/share/login-chime/chime.wav
    makeWrapper ${lib.getExe' alsa-utils "aplay"} $out/bin/login-chime \
      --append-flags $out/share/login-chime/chime.wav
    runHook postInstall
  '';

  meta = {
    description = "A login chime: an oboe's F, then bassoons on an F7 resolving to B-flat";
    platforms = lib.platforms.linux;
    mainProgram = "login-chime";
  };
}

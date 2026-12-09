# `login-chime` plays the login chime when a greeter's session starts, and with a microphone, times
# how long the output's receiver takes to lock on, by ear. See login-chime.sh.
#
# The chime is a double-reed cadence, built by chime.py: an oboe's A, alone from the start, which
# the receiver swallows while it locks on and the microphone listens for, then bassoons on an A7
# resolving to D. Here it gets a room, and loses anything above where the reeds reach, which is
# only the hiss of their breath. It is quiet: 14 dB below full scale at its loudest.
#
# The package goes in the greeter's packages: its systemd user unit, login-chime.service, is wanted
# by default.target, so it starts with the greeter's user manager. It plays straight to ALSA, so a
# login partway through doesn't cut it off.
#
# `login-chime.session` goes in the packages of those who log in after the greeter. Their
# WirePlumber waits for the greeter's login-chime to be done before it sets up the sound cards, in
# case of a login before the chime is. Then login-chime-start-output.service, wanted by
# graphical-session.target, starts the output with `login-chime.silence`: it stopped with the
# chime, and would stay suspended until something played, the receiver swallowing the start of
# that while it locked on again.
#
# What it plays on, and how, is set with `login-chime.override`:
#
# - card, device: the ALSA card, by its id, and its PCM device, that the chime plays on.
# - controls: ALSA controls on the card to switch on first, such as those the card's UCM files
#   switch on for that device, since no sound server has set the card up yet.
# - volume: the chime's volume, as wpctl takes it, as it would be in the session.
# - microphone: the ALSA card, by its id, of the microphone to listen on; with none, the chime
#   isn't timed.
# - output: the node.name of the PipeWire output the session starts, rather than the default one.
# - greeter: the user the greeter runs as, whose login-chime the session waits for.
{
  alsa-utils,
  bashNonInteractive,
  coreutils,
  gawk,
  jq,
  lib,
  makeWrapper,
  pipewire,
  procps,
  python3,
  runCommand,
  shellcheck,
  sox,
  stdenvNoCC,
}:

lib.makeOverridable (
  {
    card ? null,
    device ? 0,
    controls ? [ ],
    volume ? null,
    microphone ? null,
    output ? null,
    greeter ? "greeter",
  }:
  let
    # A command line for a unit's Exec*=: each argument quoted, with systemd's specifiers and
    # variables escaped.
    exec =
      command: args:
      lib.concatMapStringsSep " " (
        arg: builtins.replaceStrings [ "%" "$" ] [ "%%" "$$" ] (builtins.toJSON arg)
      ) ([ command ] ++ args);

    number = value: if builtins.isString value then value else builtins.toJSON value;
  in
  stdenvNoCC.mkDerivation (finalAttrs: {
    pname = "login-chime";
    version = "0";

    src = lib.fileset.toSource {
      root = ./.;
      fileset = lib.fileset.unions [
        ./chime.py
        ./login-chime.sh
        ./start-output.sh
        ./wait-for-greeter.sh
      ];
    };

    nativeBuildInputs = [
      makeWrapper
      (python3.withPackages (ps: [ ps.numpy ]))
      sox
    ];
    buildInputs = [ bashNonInteractive ];

    buildPhase = ''
      runHook preBuild
      python3 -P chime.py dry.wav
      sox -R dry.wav -r 48000 -c 2 -b 16 chime.wav lowpass 5000 remix 1 1 \
        reverb 45 50 85 100 25 pad 0 0.4 gain -n -14 dither
      runHook postBuild
    '';

    doCheck = true;
    nativeCheckInputs = [ shellcheck ];
    checkPhase = ''
      runHook preCheck
      shellcheck login-chime.sh start-output.sh wait-for-greeter.sh
      runHook postCheck
    '';

    # Without a card, the package still builds, but its unit is left out: there's nothing to play
    # on.
    unit = lib.optionalString (card != null) ''
      [Unit]
      Description=Play the login chime

      [Service]
      Type=exec
      ExecStart=${
        exec "${placeholder "out"}/bin/login-chime" (
          [
            "--card"
            card
            "--device"
            (number device)
          ]
          ++ lib.concatMap (control: [
            "--control"
            control
          ]) controls
          ++ lib.optionals (volume != null) [
            "--volume"
            (number volume)
          ]
          ++ lib.optionals (microphone != null) [
            "--microphone"
            microphone
          ]
        )
      }
      RuntimeMaxSec=30

      [Install]
      WantedBy=default.target
    '';
    passAsFile = [ "unit" ];

    installPhase = ''
      runHook preInstall
      install -Dm644 chime.wav $out/share/login-chime/chime.wav
      install -Dm755 login-chime.sh $out/bin/login-chime
      install -Dm755 start-output.sh $out/libexec/login-chime/start-output
      install -Dm755 wait-for-greeter.sh $out/libexec/login-chime/wait-for-greeter
      wrapProgram $out/bin/login-chime \
        --prefix PATH : ${
          lib.makeBinPath [
            alsa-utils
            coreutils
            gawk
            sox
          ]
        } \
        --set CHIME $out/share/login-chime/chime.wav
      wrapProgram $out/libexec/login-chime/start-output \
        --prefix PATH : ${
          lib.makeBinPath [
            coreutils
            jq
            pipewire
          ]
        } \
        --set SILENCE ${finalAttrs.passthru.silence}
      wrapProgram $out/libexec/login-chime/wait-for-greeter \
        --prefix PATH : ${
          lib.makeBinPath [
            coreutils
            procps
          ]
        }
      if [[ -s $unitPath ]]; then
        units=$out/share/systemd/user
        install -Dm644 $unitPath $units/login-chime.service
        mkdir $units/default.target.wants
        ln -s ../login-chime.service $units/default.target.wants/
      fi
      runHook postInstall
    '';

    passthru = {
      # A tenth of a second of silence.
      silence = runCommand "silence.wav" { nativeBuildInputs = [ sox ]; } ''
        sox -n -r 48000 -c 2 -b 16 $out trim 0 0.1
      '';

      session = stdenvNoCC.mkDerivation {
        pname = "login-chime-session";
        inherit (finalAttrs) version;
        dontUnpack = true;

        wireplumber = ''
          [Service]
          ExecStartPre=${exec "${finalAttrs.finalPackage}/libexec/login-chime/wait-for-greeter" [ greeter ]}
        '';
        startOutput = ''
          [Unit]
          Description=Start the output the login chime played on, so its receiver locks on before anything plays
          PartOf=graphical-session.target
          After=pipewire.service wireplumber.service

          [Service]
          Type=exec
          ExecStart=${
            exec "${finalAttrs.finalPackage}/libexec/login-chime/start-output" (
              lib.optional (output != null) output
            )
          }

          [Install]
          WantedBy=graphical-session.target
        '';
        passAsFile = [
          "wireplumber"
          "startOutput"
        ];

        installPhase = ''
          runHook preInstall
          units=$out/share/systemd/user
          install -Dm644 $wireplumberPath $units/wireplumber.service.d/login-chime.conf
          install -Dm644 $startOutputPath $units/login-chime-start-output.service
          mkdir $units/graphical-session.target.wants
          ln -s ../login-chime-start-output.service $units/graphical-session.target.wants/
          runHook postInstall
        '';
      };
    };

    meta = {
      description = "Play the login chime as a greeter starts, timing the output's receiver locking on";
      platforms = lib.platforms.linux;
      mainProgram = "login-chime";
    };
  })
) { }

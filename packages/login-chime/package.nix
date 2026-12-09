# `login-chime` plays the login chime as the sound card it plays on comes up, which is a few
# seconds into the boot, around when the greeter does.
#
# The chime is a double-reed cadence, built by chime.py: an oboe's A, alone from the start, which
# an S/PDIF receiver swallows while it locks on, then bassoons on an A7 resolving to D. Here it
# gets a room, and loses anything above where the reeds reach, which is only the hiss of their
# breath. It is quiet: 14 dB below full scale at its loudest, before its volume.
#
# The package goes in systemd.packages and services.udev.packages. Its udev rule has the card's
# device unit want login-chime.service, so the chime plays when the card first appears. The
# service runs as root and plays straight to ALSA, with aplay, since no sound server has the card
# yet. A login partway through doesn't cut it off: the stream stays open while the device's ACLs
# move to the session. If the PCM device is already open, the chime doesn't play.
#
# `login-chime.session` goes in the packages of those who log in. Their WirePlumber waits for the
# chime to be done before it sets up the sound cards, in case of a login before the chime is,
# since it would find the PCM device busy. Then login-chime-start-output.service, wanted by
# graphical-session.target, starts the output with `login-chime.silence`: it stopped with the
# chime, and would stay suspended until something played, the receiver swallowing the start of
# that while it locked on again.
#
# What it plays on, and how, is set with `login-chime.override`:
#
# - card, device: the ALSA card, by its id, and its PCM device, that the chime plays on.
# - controls: ALSA controls on the card to switch on first, as amixer cset takes them, such as
#   those the card's UCM files switch on for that device, since no sound server has set the card
#   up yet.
# - volume: the chime's volume, as wpctl takes it, as it would be in the session.
# - output: the node.name of the PipeWire output the session starts, rather than the default one.
{
  alsa-utils,
  bashNonInteractive,
  coreutils,
  gnugrep,
  jq,
  lib,
  makeWrapper,
  pipewire,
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
    volume ? 1,
    output ? null,
  }:
  let
    # A command line for a unit's Exec*=: each argument quoted, with systemd's specifiers and
    # variables escaped.
    exec =
      command: args:
      lib.concatMapStringsSep " " (
        arg: builtins.replaceStrings [ "%" "$" ] [ "%%" "$$" ] (builtins.toJSON arg)
      ) ([ command ] ++ args);

    status = "/proc/asound/${card}/pcm${toString device}p/sub0/status";
  in
  stdenvNoCC.mkDerivation (finalAttrs: {
    pname = "login-chime";
    version = "0";

    src = lib.fileset.toSource {
      root = ./.;
      fileset = lib.fileset.unions [
        ./chime.py
        ./start-output.sh
      ];
    };

    nativeBuildInputs = [
      makeWrapper
      (python3.withPackages (ps: [ ps.numpy ]))
      sox
    ];
    buildInputs = [ bashNonInteractive ];

    # wpctl's volumes are on a cubic scale.
    buildPhase = ''
      runHook preBuild
      python3 -P chime.py dry.wav
      sox -R dry.wav -r 48000 -c 2 -b 16 chime.wav lowpass 5000 remix 1 1 \
        reverb 45 50 85 100 25 pad 0 0.4 gain -n -14 \
        vol ${builtins.toJSON (volume * volume * volume)} dither
      runHook postBuild
    '';

    doCheck = true;
    nativeCheckInputs = [ shellcheck ];
    checkPhase = ''
      runHook preCheck
      shellcheck start-output.sh
      runHook postCheck
    '';

    # Without a card, the package still builds, but its unit and rule are left out: there's
    # nothing to play on.
    unit = lib.optionalString (card != null) ''
      [Unit]
      Description=Play the login chime

      [Service]
      Type=exec
      ExecCondition=${
        exec (lib.getExe' gnugrep "grep") [
          "-qx"
          "closed"
          status
        ]
      }
      ${lib.concatMapStrings (control: ''
        ExecStartPre=${
          exec (lib.getExe' alsa-utils "amixer") [
            "-q"
            "-c"
            card
            "cset"
            control
            "on"
          ]
        }
      '') controls}
      ExecStart=${
        exec (lib.getExe' alsa-utils "aplay") [
          "-q"
          "-D"
          "hw:CARD=${card},DEV=${toString device}"
          "${placeholder "out"}/share/login-chime/chime.wav"
        ]
      }
      RuntimeMaxSec=30
    '';
    rule = lib.optionalString (card != null) ''
      ACTION=="add", SUBSYSTEM=="sound", KERNEL=="controlC*", ATTRS{id}=="${card}", ENV{SYSTEMD_WANTS}+="login-chime.service"
    '';
    passAsFile = [
      "unit"
      "rule"
    ];

    installPhase = ''
      runHook preInstall
      install -Dm644 chime.wav $out/share/login-chime/chime.wav
      install -Dm755 start-output.sh $out/libexec/login-chime/start-output
      wrapProgram $out/libexec/login-chime/start-output \
        --prefix PATH : ${
          lib.makeBinPath [
            coreutils
            jq
            pipewire
          ]
        } \
        --set SILENCE ${finalAttrs.passthru.silence}
      if [[ -s $unitPath ]]; then
        install -Dm644 $unitPath $out/lib/systemd/system/login-chime.service
        install -Dm644 $rulePath $out/lib/udev/rules.d/90-login-chime.rules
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

        # The wait gives up after 10 seconds, and WirePlumber starts all the same.
        wireplumber = ''
          [Service]
          ExecStartPre=-${
            exec (lib.getExe' coreutils "timeout") [
              "10"
              (lib.getExe bashNonInteractive)
              "-c"
              "while [[ -e ${status} && $(<${status}) != closed ]]; do ${lib.getExe' coreutils "sleep"} 0.05; done"
            ]
          }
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
      description = "Play the login chime as the sound card comes up";
      platforms = lib.platforms.linux;
    };
  })
) { }

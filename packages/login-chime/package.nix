# `login-chime` plays the login chime as the sound card it plays on comes up, which is a few
# seconds into the boot, around when the greeter does.
#
# The chime is a double-reed cadence, built by chime.py: an oboe's A, alone from the start, which
# an S/PDIF receiver swallows while it locks on, then bassoons on an A7 resolving to D. Here it
# gets a room, and loses anything above where the reeds reach, which is only the hiss of their
# breath. It is quiet: 14 dB below full scale at its loudest, before its volume.
#
# `login-chime` is a template: only `login-chime.override`, told what to play on, gives the
# package. That goes in services.udev.packages. Its udev rule, 90-login-chime.rules, plays the
# chime with aplay, straight to ALSA, as the card is added. udev holds back the event that marks
# the card initialized until it's done, so a sound server leaves the card alone while it plays: a
# session's WirePlumber, at a login partway through, sets the card up once the chime is done.
#
# `login-chime.session` goes in the packages of those who log in. Its
# login-chime-start-output.service, wanted by graphical-session.target, starts the output with
# `login-chime.silence`: it stopped with the chime, and would stay suspended until something played,
# the receiver swallowing the start of that while it locked on again.
#
# What it plays on, and how, is set with `login-chime.override`, and filled into the rule and the
# unit here:
#
# - card, device: the ALSA card, by its id, and its PCM device, that the chime plays on. The card
#   has to be given.
# - controls: ALSA controls on the card to switch on first, as amixer cset takes them but without
#   quotes, such as those the card's UCM files switch on for that device, since no sound server has
#   set the card up yet.
# - volume: the chime's volume, as wpctl takes it, as it would be in the session.
# - output: the node.name of the PipeWire output the session starts, rather than the default one.
{
  alsa-utils,
  bashNonInteractive,
  coreutils,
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

{
  override = lib.makeOverridable (
    {
      card ? null,
      device ? 0,
      controls ? [ ],
      volume ? 1,
      output ? null,
    }:
    assert card != null || throw "login-chime: give `.override` the card to play on";
    # udev quotes the controls in single quotes.
    assert
      lib.all (control: !lib.hasInfix "'" control) controls
      || throw "login-chime: give the controls without quotes";

    stdenvNoCC.mkDerivation (finalAttrs: {
      pname = "login-chime";
      version = "0";

      src = lib.fileset.toSource {
        root = ./.;
        fileset = lib.fileset.unions [
          ./90-login-chime.rules
          ./chime.py
          ./login-chime-start-output.service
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
          gain -3 reverb 45 50 85 100 25 pad 0 0.25 gain -n -14 \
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

      # The RUN+= lines for the rule's @controls@.
      controls = lib.concatMapStringsSep "\n" (
        control: "RUN+=\"${lib.getExe' alsa-utils "amixer"} -q -c ${card} cset '${control}' on\""
      ) controls;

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
        mkdir -p $out/lib/udev/rules.d
        substitute 90-login-chime.rules $out/lib/udev/rules.d/90-login-chime.rules \
          --subst-var-by card ${card} \
          --subst-var controls \
          --subst-var-by aplay ${lib.getExe' alsa-utils "aplay"} \
          --subst-var-by device ${toString device} \
          --subst-var-by chime $out/share/login-chime/chime.wav
        ! grep -rn '@[A-Za-z]*@' $out/lib
        runHook postInstall
      '';

      passthru = {
        # A tenth of a second of silence.
        silence = runCommand "silence.wav" { nativeBuildInputs = [ sox ]; } ''
          sox -n -r 48000 -c 2 -b 16 $out trim 0 0.1
        '';

        session = stdenvNoCC.mkDerivation {
          pname = "login-chime-session";
          inherit (finalAttrs) version src;

          installPhase = ''
            runHook preInstall
            units=$out/share/systemd/user
            mkdir -p $units/graphical-session.target.wants
            substitute login-chime-start-output.service $units/login-chime-start-output.service \
              --subst-var-by startOutput ${finalAttrs.finalPackage}/libexec/login-chime/start-output \
              --subst-var-by output ${lib.escapeShellArg (if output == null then "" else output)}
            ln -s ../login-chime-start-output.service $units/graphical-session.target.wants/
            ! grep -rn '@[A-Za-z]*@' $units
            runHook postInstall
          '';
        };
      };

      meta = {
        description = "Play the login chime as the sound card comes up";
        platforms = lib.platforms.linux;
      };
    })
  );
}

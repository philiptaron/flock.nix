# `sound-test` plays "front left" and "front right" through the default output and listens for them
# on the webcam's microphone, then says whether it heard each. See sound-test.sh.
#
# Its desktop entry puts it in the launcher, with Adwaita's speaker for an icon, put in hicolor
# under the program's name so it's found whatever the icon theme.
{
  adwaita-icon-theme,
  coreutils,
  gawk,
  jq,
  lib,
  libnotify,
  makeDesktopItem,
  pipewire,
  runCommand,
  sound-theme-freedesktop,
  sox_ng,
  symlinkJoin,
  writeShellApplication,
}:

let
  script = writeShellApplication {
    name = "sound-test";
    runtimeInputs = [
      coreutils
      gawk
      jq
      libnotify
      pipewire
      sox_ng
    ];
    runtimeEnv.SOUNDS = "${sound-theme-freedesktop}/share/sounds/freedesktop/stereo";
    text = builtins.readFile ./sound-test.sh;
  };

  desktopItem = makeDesktopItem {
    name = "sound-test";
    desktopName = "Sound Test";
    comment = "Play a sound on each speaker and listen for it on the webcam";
    exec = "sound-test";
    icon = "sound-test";
    categories = [
      "AudioVideo"
      "Audio"
    ];
    keywords = [
      "speaker"
      "microphone"
      "audio"
    ];
  };

  icon = runCommand "sound-test-icon" { } ''
    install -Dm644 ${adwaita-icon-theme}/share/icons/Adwaita/symbolic/devices/audio-speakers-symbolic.svg \
      $out/share/icons/hicolor/scalable/apps/sound-test.svg
  '';
in
symlinkJoin {
  name = "sound-test";
  paths = [
    script
    desktopItem
    icon
  ];
  meta = {
    description = "Play a sound on each speaker and listen for it on the webcam";
    mainProgram = "sound-test";
    platforms = lib.platforms.linux;
  };
}

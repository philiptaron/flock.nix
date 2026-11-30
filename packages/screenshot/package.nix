# `screenshot region|screen|window` takes a screenshot with wayshot, saves it and copies it, and
# says so in a notification that opens it when clicked. Canoe runs it on Print; see
# hosts/zebul/canoe.nix.
{
  coreutils,
  fuzzel,
  jq,
  lib,
  libnotify,
  wayshot,
  writeShellApplication,
  xdg-utils,
}:

writeShellApplication {
  name = "screenshot";
  runtimeInputs = [
    coreutils
    fuzzel
    jq
    libnotify
    wayshot
    xdg-utils
  ];
  text = builtins.readFile ./screenshot.sh;
  meta = {
    description = "Take a screenshot, save and copy it, and open it from a notification";
    platforms = lib.platforms.linux;
  };
}

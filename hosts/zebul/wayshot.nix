{ lib, pkgs, ... }:

let
  # wayshot (packages/wayshot) reads ~/.config/wayshot/config.toml. A [base] table there leaves
  # every key it doesn't set unset rather than at wayshot's default, so `file` has to be said.
  wayshotConfig = (pkgs.formats.toml { }).generate "wayshot.toml" {
    base = {
      # Save each screenshot, and copy it too.
      file = true;
      clipboard = true;

      # Pick windows (--choose-toplevel) with Canoe's picker, which shares screens too, rather
      # than in a terminal: it dims the screen and highlights the window under the pointer, and a
      # click picks it.
      chooser = "${lib.getExe pkgs.canoe} --share-picker";
    };

    # Where GNOME saved them, under its name for them.
    file = {
      path = "~/Pictures/Screenshots";
      name_format = "Screenshot From %Y-%m-%d %H-%M-%S";
      encoding = "png";
    };

    # Lucent (lucent.nix) keeps a notification for its own timeout, not wayshot's 5 seconds, and
    # plays the sound theme's shutter, as GNOME did. Clicking it opens the screenshot with xdg-open.
    notification = {
      app_name = "Screenshot";
      timeout_ms = 0;
      sound_name = "screen-capture";
    };
  };
in
{
  # wayshot takes screenshots; Canoe runs it on Print Screen (canoe.nix).
  users.users.philip.packages = [ pkgs.wayshot ];
  systemd.user.tmpfiles.users.philip.rules = [
    "L+ %h/.config/wayshot/config.toml - - - - ${wayshotConfig}"
  ];
}

# `ghostty-layout open <layout>` opens a Ghostty window of tabs, each split into two panes, where
# each pane is a zmx session on a remote host. See ghostty-layout.sh.
#
# The layouts, and the desktop entries that open them, are the user's own, in ~/.config and
# ~/.local/share/applications.
{
  coreutils,
  ghostty,
  glib,
  lib,
  openssh,
  util-linux,
  writeShellApplication,
}:

writeShellApplication {
  name = "ghostty-layout";
  runtimeInputs = [
    coreutils
    ghostty
    glib
    openssh
    util-linux
  ];
  text = builtins.readFile ./ghostty-layout.sh;
  meta = {
    description = "Open a Ghostty window of tabs of split panes, each a zmx session on a remote host";
    mainProgram = "ghostty-layout";
    platforms = lib.platforms.linux;
  };
}

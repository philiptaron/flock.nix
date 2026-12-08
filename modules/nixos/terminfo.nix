# Terminfo for terminals that log in to this host.
#
# SSH sessions from Ghostty arrive with TERM=xterm-ghostty, which ncurses' own database lacks;
# without Ghostty's entry, curses programs like htop refuse to start. The `terminfo` output holds
# only share/terminfo, so it puts nothing on PATH: NixOS' terminfo module links system.path's
# share/terminfo into /etc/terminfo and TERMINFO_DIRS, and its own `enableAllTerminfo` installs
# these outputs the same way.
{ pkgs, ... }:
{
  environment.systemPackages = [ pkgs.ghostty.terminfo ];
}

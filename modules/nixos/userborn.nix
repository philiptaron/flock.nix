# Users and groups from userborn, in place of NixOS's Perl activation script.
#
# Userborn never reuses a UID or GID and never changes one that's already given out. A user dropped
# from the config is disabled, not deleted. Users stay mutable: a password set with `passwd` holds,
# since userborn only replaces a hash when the config gives one. Its first run imports the Perl
# script's UID and GID maps from /var/lib/nixos, so that allocations survive the switch.
# https://github.com/nikstur/userborn
{
  services.userborn.enable = true;
}

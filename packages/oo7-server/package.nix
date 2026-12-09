# oo7's Secret Service daemon, kept out of system users' sessions. NixOS has every user's manager
# start oo7-daemon, the greeter's included, which has no secrets to keep, so the unit is
# conditioned on a user who isn't a system user, as NixOS's own nixos-activation.service is. From
# the skip-system-users-0.7.3 branch of the oo7 h clone.
{ prev }:

prev.oo7-server.overrideAttrs (old: {
  patches = old.patches or [ ] ++ [
    ./0001-server-Don-t-start-the-daemon-for-system-users.patch
  ];
  # The patch is from the repository's root, and the build from its server directory.
  patchFlags = [ "-p2" ];
})

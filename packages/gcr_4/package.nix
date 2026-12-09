# GCR 4, with its SSH agent kept out of system users' sessions. NixOS has every user's manager
# start gcr-ssh-agent, the greeter's included, which has no use for an SSH agent, so the socket
# and the service are conditioned on a user who isn't a system user, as NixOS's own
# nixos-activation.service is. From the skip-system-users-4.4.1 branch of the gcr h clone.
{ prev }:

prev.gcr_4.overrideAttrs (old: {
  patches = old.patches or [ ] ++ [
    ./0001-gcr-ssh-agent-Don-t-start-for-system-users.patch
  ];
})

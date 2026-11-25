# fastfetch reports ZFS pools through libzfs, so it takes `zfs`, which the overlay poisons. This is
# the release nixpkgs' `zfs` points at.
{ prev, zfs_2_4 }:

prev.fastfetch-unwrapped.override { zfs = zfs_2_4; }

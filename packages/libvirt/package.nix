# libvirt's storage driver manages ZFS pools with the zfs and zpool commands, so it takes `zfs`,
# which the overlay poisons. This is the release nixpkgs' `zfs` points at, so this is nixpkgs'
# libvirt, and its tests are nixpkgs' own; their VMs would also take the poisoned `nix`. A host
# whose pools run OpenZFS master would give libvirt `zfs_master`.
{ prev, zfs_2_4 }:

(prev.libvirt.override { zfs = zfs_2_4; }).overrideAttrs (prevAttrs: {
  passthru = removeAttrs prevAttrs.passthru [ "tests" ];
})

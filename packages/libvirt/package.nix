# libvirt's storage driver manages ZFS pools with the zfs and zpool commands, so it takes `zfs`,
# which the overlay poisons. This is the release nixpkgs' `zfs` points at, so this is nixpkgs'
# libvirt, and its tests are nixpkgs' own; their VMs would also take the poisoned `nix`. A host
# whose pools run OpenZFS master would give libvirt `zfs_master`.
#
# Guests here are QEMU's, so libvirt is built without its Xen driver (and the Xen it brings) and
# without its Cloud Hypervisor driver.
{
  lib,
  prev,
  stdenv,
  zfs_2_4,
}:

(prev.libvirt.override {
  zfs = zfs_2_4;
  enableXen = false;
}).overrideAttrs
  (prevAttrs: {
    mesonFlags =
      assert stdenv.hostPlatform.isLinux -> lib.elem "-Ddriver_ch=enabled" prevAttrs.mesonFlags;
      map (
        flag: if flag == "-Ddriver_ch=enabled" then "-Ddriver_ch=disabled" else flag
      ) prevAttrs.mesonFlags;
    passthru = removeAttrs prevAttrs.passthru [ "tests" ];
  })

# A kernel patch that adds NVIDIA's open kernel modules to the kernel's source, in drivers/gpu/nvidia-open:
# the 200 or so files of kernel-open that depend on the kernel, as they are. Its nvidia-peermem, for
# InfiniBand cards, is left out. The patches beside this file go on top of it, in order, and build it.
#
# The files that don't depend on the kernel are built apart (objects.nix).
{
  runCommand,
  # The version and source of the driver's open kernel modules
  version,
  src,
}:

runCommand "linux-gpu-nvidia-open-${version}.patch" { } ''
  new=b/drivers/gpu/nvidia-open
  mkdir -p a $new
  cp ${src}/COPYING $new/
  cp ${src}/kernel-open/Kbuild $new/Kbuild.nvidia
  cp -r ${src}/kernel-open/{common,nvidia,nvidia-drm,nvidia-modeset,nvidia-uvm,conftest.sh,header-presence-tests.mk} $new/

  # diff exits 1 when the files differ, which they always do here.
  diff -Nur a b > $out || [ $? -eq 1 ]
  grep -q '^+++ b/drivers/gpu/nvidia-open/nvidia/nv.c' $out
''

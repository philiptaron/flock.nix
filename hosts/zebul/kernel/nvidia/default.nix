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
  # 0010 keeps the driver off the console lock by a flag, sysmem_mapped_console, that nothing else uses.
  # Hash what reads or sets it, and the functions that take the lock, so that a release that changes any of
  # it stops here. If the flag is still only read around those calls, and only set when the card is found,
  # put the new hash in.
  (
    cd ${src}
    lock='os_(dis|en)able_console_access'
    grep -rE "$lock|sysmem_mapped_console" src kernel-open | LC_ALL=C sort
    grep -rlE --include='*.c' "$lock" src kernel-open | LC_ALL=C sort | xargs awk '
      FNR == 1 { text = ""; body = 0 }
      !body && /^$/ { text = ""; next }
      { text = text $0 "\n" }
      /^\{/ { body = 1 }
      /^\}/ {
        if (text ~ /os_(dis|en)able_console_access/) printf "%s\n%s", FILENAME, text
        text = ""
        body = 0
      }'
  ) > console-lock
  echo "5d76d1661f406eb74df75e976fee184d86e328f60696c503b49418f7c0fadfd8  console-lock" | sha256sum -c || {
    echo "NVIDIA's driver uses the console lock differently now; see hosts/zebul/kernel/nvidia/default.nix"
    exit 1
  }

  new=b/drivers/gpu/nvidia-open
  mkdir -p a $new
  cp ${src}/COPYING $new/
  cp ${src}/kernel-open/Kbuild $new/Kbuild.nvidia
  cp -r ${src}/kernel-open/{common,nvidia,nvidia-drm,nvidia-modeset,nvidia-uvm,conftest.sh,header-presence-tests.mk} $new/

  # diff exits 1 when the files differ, which they always do here.
  diff -Nur a b > $out || [ $? -eq 1 ]
  grep -q '^+++ b/drivers/gpu/nvidia-open/nvidia/nv.c' $out
''

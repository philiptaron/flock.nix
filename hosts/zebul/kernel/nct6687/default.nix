# A kernel patch that adds nct6687, the driver for the board's fan controller, to the kernel's own
# drivers, so that it's built and installed with them.
#
# Two parts, in one patch file:
# - hwmon-add-nct6687.patch wires the driver in: its Kconfig option (SENSORS_NCT6687) and Makefile
#   line, next to the in-tree driver for the same family, which can't set the fans' speeds.
# - drivers/hwmon/nct6687.c, the driver, from the source of nixpkgs' nct6687d, so it follows that.
#
# The driver slept a full second while it loaded, between two reads of the EC's address (`ssleep(1)`
# in nct6687_find), where LibreHardwareMonitor, which it follows, waits 1 ms (`Thread.Sleep(1)`). The
# other patch sleeps 1 ms, as upstream does since Fred78290/nct6687d#227, which nixpkgs' version
# predates; it's from the msleep-address-verify branch of the nct6687d h clone.
{
  runCommand,
  # The source of nixpkgs' nct6687d
  src,
}:

runCommand "linux-hwmon-nct6687.patch" { } ''
  cp ${src}/nct6687.c .
  chmod +w nct6687.c
  patch -p1 < ${./0001-Sleep-1-ms-not-1-s-between-the-two-reads-of-the-EC-a.patch}

  {
    cat ${./hwmon-add-nct6687.patch}
    # diff exits 1 when the files differ, which they always do here.
    diff -Nu --label /dev/null --label b/drivers/hwmon/nct6687.c /dev/null nct6687.c \
      || [ $? -eq 1 ]
  } > $out
  grep -q '^+++ b/drivers/hwmon/nct6687.c$' $out
''

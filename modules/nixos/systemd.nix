# Settings of systemd itself, and of what it starts at every boot, for every host.
{ config, ... }:

{
  # The systemd built for the kernel that runs it (kernel-packages/systemd): its BPF programs are compiled
  # against that kernel's types.
  systemd.package = config.boot.kernelPackages.systemd;

  # PID 1 rate limits its watch on the mount table, by default to 5 events a second, and starts no
  # mount while the limit is in effect. Its own early mounts use up the 5 at once, so what comes next
  # waits until a second after the first of them: 0.7 s for zebul's root, and on mimas 0.6 s for /sysroot,
  # 0.8 s for /etc and 0.9 s for /boot and /home. A 100 ms window keeps the limit but holds a mount back
  # for no more than that.
  #
  # The initrd makes a dozen or so mounts and nothing else mounts there, so it has nothing to guard
  # against; with the window alone, mounting /sysroot and /sysroot/run on zebul still hit the limit three
  # times, for 23-88 ms each. Let it take 50 changes per window.
  boot.initrd.systemd.managerEnvironment = {
    SYSTEMD_DEFAULT_MOUNT_RATE_LIMIT_INTERVAL_SEC = "100ms";
    SYSTEMD_DEFAULT_MOUNT_RATE_LIMIT_BURST = "50";
  };
  # The stage 2 manager has the same limit. It inherits the initrd's environment, so without its own
  # burst it would go on with the initrd's 50. 5 is systemd's default.
  systemd.managerEnvironment = {
    SYSTEMD_DEFAULT_MOUNT_RATE_LIMIT_INTERVAL_SEC = "100ms";
    SYSTEMD_DEFAULT_MOUNT_RATE_LIMIT_BURST = "5";
  };

  # networkd isn't done with a link, and so the machine isn't online, before the link has its own IPv6
  # address. The kernel holds that back for up to 1 s at random, and 1 s more to ask if another machine has
  # it. The address is made from the MAC address, or at random, so none does: don't ask, on any interface.
  boot.kernel.sysctl."net.ipv6.conf.*.accept_dad" = 0;

  # No swap partition, and no zvol on mimas either: swap on one can deadlock under memory pressure.
  # Compressed swap in RAM gives systemd-oomd a memory-pressure signal; without any swap it logs "memory
  # pressure usage will be degraded".
  zramSwap.enable = true;
  # Free pages as they fall out of use, but don't go through the whole device when it's turned on, as the
  # default does. It's new and empty then, and sysinit.target waited 0.15 to 0.18 s for that.
  services.zram-generator.settings.zram0.options = "discard=pages";

  # Have systemd-oomd watch what users run. NixOS starts it, but has it watch nothing. When everything in a
  # user's slice has been stalled on memory for most of 30 s, it kills the unit there that reclaims most.
  # System services aren't included, so that it doesn't take Tailscale or a Nix build for one.
  systemd.oomd.enableUserSlices = true;

  # When the initrd can't mount the root, give a root shell to fix it from (`zpool import` by hand, say)
  # instead of hanging.
  boot.initrd.systemd.emergencyAccess = true;

  # Move the log of the boot from memory to /var 2 s after basic.target. In systemd's own unit it comes
  # before systemd-tmpfiles-setup, so sysinit.target and everything after it wait for it: 0.07 s on mimas,
  # and on zebul, with its debug logging, 0.2 to 0.6 s for 28,000 messages. A crash before then loses the
  # log of that boot. When the boot ends in a rescue shell, the log is moved right away.
  systemd.services.systemd-journal-flush.enable = false;
  systemd.services.late-journal-flush = {
    description = "Flush Journal to Persistent Storage, Late";
    wantedBy = [
      "emergency.target"
      "rescue.target"
    ];
    after = [
      "systemd-journald.service"
      "systemd-remount-fs.service"
    ];
    conflicts = [ "shutdown.target" ];
    before = [ "shutdown.target" ];
    unitConfig = {
      DefaultDependencies = false;
      RequiresMountsFor = "/var/log/journal";
    };
    restartIfChanged = false;
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${config.systemd.package}/bin/journalctl --flush";
      TimeoutSec = 90;
    };
  };
  systemd.timers.late-journal-flush = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnActiveSec = 2;
      AccuracySec = "100ms";
    };
  };
}

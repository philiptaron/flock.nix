{ lib, pkgs, ... }:

{
  # Use Limine bootloader to set GOP resolution before Linux boots.
  # This gives simpledrm native resolution instead of firmware's 1024x768 default.
  boot.loader.limine.enable = true;
  boot.loader.limine.efiInstallAsRemovable = true; # Install to fallback path so firmware boots Limine by default
  boot.loader.limine.resolution = "3840x1600x32"; # Framebuffer for Linux/simpledrm
  boot.loader.limine.style.interface.resolution = "3840x1600"; # Bootloader menu
  boot.loader.efi.canTouchEfiVariables = true;

  # Draw the menu in the kernel console's font: Terminus 8x16, built into Limine (./limine), with no
  # gap between glyphs, as fbcon draws it. It's doubled, since 8x16 is too small to read a menu in
  # on the 3840x1600 screen; that's also Limine's own default from 2560x1440 up.
  boot.loader.limine.package = pkgs.callPackage ./limine { };
  boot.loader.limine.style.graphicalTerminal.font = {
    scale = "2x2";
    spacing = 0;
  };

  # Allow editing an entry's kernel command line in the Limine menu. This is the way in when sudo
  # can't be used (it takes a YubiKey touch): append `systemd.unit=rescue.target` and log in with
  # the root password. `init=/bin/sh` is no good here, since without udev there's no USB keyboard.
  # Limine ignores this when it sees Secure Boot active; this MSI firmware boots it unsigned and
  # Limine sees Secure Boot as off.
  boot.loader.limine.enableEditor = true;

  # Show the generation menu briefly; the default 5s was the single largest
  # software-controlled chunk of boot time.
  boot.loader.timeout = 1;

  # systemd-boot-random-seed runs because Limine sets LoaderFeatures, and writes a seed to
  # /boot/loader/random-seed for the next boot. Limine never reads it: it seeds the kernel from the
  # firmware's RNG and its own RandomSeed variable, and doesn't claim the random-seed feature. The
  # unit is ordered before sysinit.target, though, so the whole boot waited on mounting /boot, and
  # /boot's fsck writes to the console, which the GPU probe holds locked for 1.5 s.
  systemd.services.systemd-boot-random-seed.enable = false;

  # gpt-auto made /boot an automount that fscks the ESP first, and systemd-fsck opens /dev/console
  # every time, which waits for the console lock the GPU probe holds. Services with ProtectSystem=
  # make /boot read-only, which mounts it, so the first of them, dbus-broker, waited 1.4 s for the
  # probe, and basic.target with it. Mount it as gpt-auto did, but without the fsck.
  fileSystems."/boot" = {
    device = "/dev/disk/by-partuuid/d9afa06d-4bfc-477e-8dd3-3aa94e4d4f1e";
    fsType = "vfat";
    options = [
      "fmask=0177"
      "dmask=0077"
      "nodev"
      "nosuid"
      "noexec"
      "nosymfollow"
      "x-systemd.automount"
      "x-systemd.idle-timeout=120"
    ];
    noCheck = true;
  };

  # The initrd is always systemd-based now that nixpkgs removed the scripted one.
  boot.initrd.systemd.tpm2.enable = true;
  boot.initrd.systemd.emergencyAccess = true;

  # Root is a plain ext4 partition on NVMe found via gpt-auto, so the initrd
  # only needs the NVMe driver plus what systemd itself requires. The NixOS
  # default list pulls in AHCI and the USB stack, which made the initrd wait
  # ~3.7s for udevd to finish enumerating slow USB devices (webcam, USB audio)
  # and probing ten empty SATA ports before it could switch root.
  #
  # The USB host controllers' drivers are here, though, and nothing that binds
  # to a USB device. The kernel enumerates each hub's ports in its own work
  # queue, so USB enumeration starts about 1.8s sooner, in the initrd, without
  # holding up switch-root. Drivers for the devices themselves (usbhid,
  # snd-usb-audio, uvcvideo) wait for stage 2: loading one in the initrd would
  # have udevd wait on a hub that's still enumerating, as before. That puts the
  # S/PDIF output's card (sound.nix) up sooner.
  #
  # Trade-off: no USB keyboard in the initrd emergency shell. Older generations
  # in the Limine menu still carry USB-capable initrds if that's ever needed.
  boot.initrd.includeDefaultModules = false;
  boot.initrd.availableKernelModules = lib.mkForce [
    "autofs4" # systemd's automount support
    "efivarfs"
    "nvme"
    "xhci_pci" # the CPU's USB controllers
    "xhci_pci_prom21" # the 600-series chipset's USB controllers
    "r8169" # the onboard 2.5GbE, so its link negotiates while the rest boots (network.nix)
  ];

  # No disk is on SATA, but the board's two SATA controllers have eight ports, and ahci probes
  # them one at a time (the controllers ask for staggered spin-up), about 0.31s apiece, from 3.3s
  # to 5.9s. The probes are async, and every module load waits on all async work before it
  # finishes, so for those 2.6s no driver could load: snd-usb-audio, uvcvideo, nct6687 and the
  # rest all finished just after the last port came up empty. Don't load ahci at all.
  # Plugging in a SATA disk means taking this out.
  #
  # udev loads these by alias at boot and each one's init finds nothing to drive and fails. Freeing
  # a module whose init failed waits out kvfree_rcu_barrier() (lib/codetag.c, with CODE_TAGGING),
  # which holds the slab allocator's mutex for about 0.35 s while it flushes every cache on every
  # CPU. Six of these ran back to back from 2.8 s to 4.2 s, and every module that makes a slab cache
  # meanwhile (vfat, for mounting /boot, which dbus-broker and so basic.target waited on) waited.
  boot.blacklistedKernelModules = [
    "ahci"
    "fjes" # Fujitsu Extended Socket network; not a Fujitsu server
    "acpi_cpufreq" # amd-pstate-epp drives the CPU
    "msi_ec" # MSI laptops' embedded controller
    "fmpm" # AMD FRU memory poison manager, for server platforms
    "amd64_edac" # ECC error reporting; the DIMMs aren't ECC
  ];

  # Preload ext4 rather than letting the kernel usermode-helper modprobe it
  # mid-mount; that modprobe took 1.5s during the udev coldplug storm.
  boot.initrd.kernelModules = [ "ext4" ];

  # The console font is built into the kernel (kernel/default.nix: Terminus 8x16, 480x100 characters
  # on the 3840x1600 screen), so no font is set here: setfont would only swap it for itself.
  console.enable = true;
  console.earlySetup = true;

  # So the initrd's systemd-vconsole-setup sets the console up, and stage 2's would only set the
  # same keymap again. But udev's coldplug starts it before sysinit.target, and it waits for the
  # console lock, which the GPU probe holds for 1.5 s, so the whole boot waited for the probe.
  # Mask it, and NixOS's unit that restarts it when the console config changes: a change to
  # console.* takes a reboot.
  systemd.services.systemd-vconsole-setup.enable = false;
  systemd.services.reload-systemd-vconsole-setup.enable = false;

  # Show the boot as bootvine's live tree of systemd jobs instead of scrolling log lines. It starts
  # in the initrd about a second after the kernel, answers any passphrase prompt in place, and
  # hands the console over once the display manager takes its terminal. It comes back to show the
  # shutdown. https://codeberg.org/wvhulle/bootvine
  services.bootvine.enable = true;

  # bootvine quiets the kernel console while it runs; keep what the kernel prints before it starts
  # to errors.
  boot.consoleLogLevel = 3;

  # Request 175Hz refresh rate for when NVIDIA takes over from simpledrm.
  # Limine sets the GOP resolution (3840x1600), these params set the refresh rate.
  # The LG 38GL950G EDID has 60Hz as preferred, but we want 175Hz.
  # The connector may appear as DP-1, DP-2, or DP-3 depending on GPU port.
  boot.kernelParams = [
    "video=DP-1:3840x1600@175"
    "video=DP-2:3840x1600@175"
    "video=DP-3:3840x1600@175"
    # For one boot: the initrd's systemd at debug level, to see what the root mount waits on for
    # the ~0.75 s between the root device appearing and the mount starting.
    "rd.systemd.log_level=debug"
    # For one boot: stage 2's systemd at debug level too, to see whether its mounts (/tmp,
    # /run/wrappers) also wait on the mount table's rate limit.
    "systemd.log_level=debug"
    # For one boot: log each module's init and how long it took, to see what snd-usb-audio's
    # registration waits for, 1.2 s after the GPU probe ends.
    "initcall_debug"
    # For one boot: a kernel stack trace whenever a task goes to sleep uninterruptibly, kept from
    # boot onward until the buffer (16 MiB per CPU) fills, on the same clock as the journal. To
    # see what held up networkd's 0.68 s RTM_GETLINK for enp14s0 and snd-usb-audio at once.
    # Read /sys/kernel/tracing/trace as root after boot.
    ''trace_trigger="sched_switch.stacktrace if prev_state == 2"''
    "trace_options=nooverwrite"
    "trace_buf_size=16M"
    "trace_clock=mono"
  ];

  # No software RAID in this system.
  boot.swraid.enable = false;

  # Use `systemd-gpt-auto-root` to detect the root filesystem partition.
  boot.initrd.supportedFilesystems = [ "ext4" ];
  boot.initrd.systemd.root = "gpt-auto";

  # PID 1 rate limits its watch on the mount table, by default to 5 events a second, and starts no
  # mount while the limit is in effect. Its own early mounts use up the 5 at once, so in the initrd
  # the root mount sat 0.7 s after fsck finished, until a second after the first of them. A 100 ms
  # window keeps the limit but holds a mount back for no more than that. The stage 2 manager has
  # the same limit, so it gets the same window.
  boot.initrd.systemd.managerEnvironment.SYSTEMD_DEFAULT_MOUNT_RATE_LIMIT_INTERVAL_SEC = "100ms";
  systemd.managerEnvironment.SYSTEMD_DEFAULT_MOUNT_RATE_LIMIT_INTERVAL_SEC = "100ms";
  # The initrd makes a dozen or so mounts and nothing else mounts there, so it has nothing to guard
  # against; with the window alone, mounting /sysroot and /sysroot/run still hit the limit three
  # times, for 23-88 ms each. Let it take 50 changes per window.
  boot.initrd.systemd.managerEnvironment.SYSTEMD_DEFAULT_MOUNT_RATE_LIMIT_BURST = "50";

  # No swap devices in this system (maybe a bad call.)
  swapDevices = [ ];

  # Compressed swap in RAM so systemd-oomd has a real memory-pressure signal;
  # without any swap it logs "memory pressure usage will be degraded".
  zramSwap.enable = true;

  # We're in Tacoma, WA, USA.
  location.latitude = 47.2656321;
  location.longitude = -122.4575112;

  # We're in the Pacific time zone.
  time.timeZone = "America/Los_Angeles";
  i18n.defaultLocale = "en_US.UTF-8";
  i18n.extraLocaleSettings = {
    LC_ADDRESS = "en_US.UTF-8";
    LC_IDENTIFICATION = "en_US.UTF-8";
    LC_MEASUREMENT = "en_US.UTF-8";
    LC_MONETARY = "en_US.UTF-8";
    LC_NAME = "en_US.UTF-8";
    LC_NUMERIC = "en_US.UTF-8";
    LC_PAPER = "en_US.UTF-8";
    LC_TELEPHONE = "en_US.UTF-8";
    LC_TIME = "en_US.UTF-8";
  };

  # Define my user account.
  users.users.philip = {
    isNormalUser = true;
    description = "Philip Taron";
    extraGroups = [
      "podman"
      "tss"
      "wheel"
      "wireshark"
    ];
  };
}

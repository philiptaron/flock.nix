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

  # /boot is 1.9 GB, and with every driver built into the kernel and the GPU's firmware in the initrd, a
  # generation can take 115 MB of it.
  boot.loader.limine.maxGenerations = 10;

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

  # No disk is on SATA, but the board's two SATA controllers have eight ports, and ahci probes them one
  # at a time (the controllers ask for staggered spin-up), about 0.31 s apiece. The build fails if the
  # kernel has it. Plugging in a SATA disk means taking this out, and adding ahci to
  # kernel/modules-wanted.txt.
  boot.blacklistedKernelModules = [ "ahci" ];

  # The console font is built into the kernel (modules/nixos/monolithic-kernel: Terminus 8x16, 480x100 characters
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
  # systemd's udev rule restarts it for each console, which fails now that it's masked. An empty file of the
  # rule's name takes its place, as the last package with one wins. The initrd has rules of its own.
  services.udev.packages = lib.mkAfter [
    (pkgs.writeTextDir "lib/udev/rules.d/90-vconsole.rules" "")
  ];

  # Show the boot as bootvine's live tree of systemd jobs instead of scrolling log lines. It starts
  # in the initrd about a second after the kernel, answers any passphrase prompt in place, and
  # hands the console over once the display manager takes its terminal. It comes back to show the
  # shutdown. https://codeberg.org/wvhulle/bootvine
  services.bootvine.enable = true;

  # bootvine quiets the kernel console while it runs; keep what the kernel prints before it starts
  # to errors.
  boot.consoleLogLevel = 3;

  # Request 160Hz refresh rate for when NVIDIA takes over from simpledrm. Canoe keeps the console's mode.
  # Limine sets the GOP resolution (3840x1600), these params set the refresh rate.
  # The LG 38GL950G EDID has 60Hz as preferred. It goes up to 175Hz, but 8 bits per color don't fit
  # the DisplayPort link at that rate, and the driver sends 6. At 160Hz it sends 8.
  # The connector may appear as DP-1, DP-2, or DP-3 depending on GPU port.
  boot.kernelParams = [
    "video=DP-1:3840x1600@160"
    "video=DP-2:3840x1600@160"
    "video=DP-3:3840x1600@160"
    # Don't set the IOMMU up to deliver interrupts straight to virtual machines, which is for a PCI device
    # passed through to one. Starting that polls the hardware for up to 45 ms, before the GPU's driver starts.
    "amd_iommu_intr=legacy"
    # Record how each boot went, to look into later. In a virtual machine this added 0.09 s to the
    # 1.5 s it took to reach the basic system.
    #
    # systemd at debug level, in the initrd and in stage 2: what each unit and mount waited on
    "rd.systemd.log_level=debug"
    "systemd.log_level=debug"
    # Room for all of that while journald is busy. It takes no messages for the 0.2 s or more that it moves
    # the initrd's log to /var, and with systemd's default of 512 waiting, whatever logged next stopped until
    # it was done: the greeter came 0.2 s later for it. The queue only takes memory while it's in use.
    "sysctl.net.unix.max_dgram_qlen=65536"
    # Each driver's init and probe, and how long it took
    "initcall_debug"
  ];

  # No software RAID in this system.
  boot.swraid.enable = false;

  # Use `systemd-gpt-auto-root` to detect the root filesystem partition.
  boot.initrd.supportedFilesystems = [ "ext4" ];
  boot.initrd.systemd.root = "gpt-auto";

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
}

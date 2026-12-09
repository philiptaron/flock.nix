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
  ];

  # No disk is on SATA, but the board's two SATA controllers have eight ports, and ahci probes
  # them one at a time (the controllers ask for staggered spin-up), about 0.31s apiece, from 3.3s
  # to 5.9s. The probes are async, and every module load waits on all async work before it
  # finishes, so for those 2.6s no driver could load: snd-usb-audio, uvcvideo, nct6687 and the
  # rest all finished just after the last port came up empty. Don't load ahci at all.
  # Plugging in a SATA disk means taking this out.
  boot.blacklistedKernelModules = [ "ahci" ];

  # Preload ext4 rather than letting the kernel usermode-helper modprobe it
  # mid-mount; that modprobe took 1.5s during the udev coldplug storm.
  boot.initrd.kernelModules = [ "ext4" ];

  # The console font is built into the kernel (kernel/default.nix: Terminus 8x16, 480x100 characters
  # on the 3840x1600 screen), so no font is set here: setfont would only swap it for itself.
  console.enable = true;
  console.earlySetup = true;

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
    # For a while: log when each module's init starts and how long it takes, to see what holds back
    # the S/PDIF device's snd-usb-audio probe at boot.
    "initcall_debug"
    # For one boot: the USB core's debug messages, to see what the S/PDIF device's 1.7 s of
    # descriptor reads at boot is spent on, with room in the kernel's log for them.
    "dyndbg=\"module usbcore +p\""
    "log_buf_len=16M"
  ];

  # No software RAID in this system.
  boot.swraid.enable = false;

  # Use `systemd-gpt-auto-root` to detect the root filesystem partition.
  boot.initrd.supportedFilesystems = [ "ext4" ];
  boot.initrd.systemd.root = "gpt-auto";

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

{
  config,
  lib,
  pkgs,
  ...
}:

{
  # Only the firmware zebul's devices load, instead of all of linux-firmware (840 MiB) and the
  # rest of `hardware.enableRedistributableFirmware`: the MediaTek MT7922's Wi-Fi and Bluetooth,
  # and the RTL8125B Ethernet. The NVIDIA driver brings its GSP firmware, and the CPU's microcode
  # and the wireless regulatory database are below. A device that wants more (the 7950X's
  # integrated GPU, if it's turned on in the firmware setup) logs "Direct firmware load for <file>
  # failed"; `modinfo -F firmware <module>` lists what a driver can ask for.
  hardware.firmware = [
    (pkgs.runCommand "zebul-firmware" { } ''
      cd ${pkgs.linux-firmware}/lib/firmware
      for file in \
        mediatek/BT_RAM_CODE_MT7922_1_1_hdr.bin \
        mediatek/WIFI_MT7922_patch_mcu_1_1_hdr.bin \
        mediatek/WIFI_RAM_CODE_MT7922_1.bin \
        rtl_nic/rtl8125b-2.fw
      do
        install -Dm444 "$file" "$out/lib/firmware/$file"
      done
    '')
  ];
  hardware.wirelessRegulatoryDatabase = true;
  hardware.cpu.amd.updateMicrocode = true;

  # Fan control for MSI X670E NCT6687D chip. The driver (module nct6687, package nct6687d) slept
  # a full second while it loaded, between two reads of the EC's address (`ssleep(1)` in
  # nct6687_find), where LibreHardwareMonitor, which it follows, waits 1 ms (`Thread.Sleep(1)`).
  # In boot.kernelModules that second was systemd-modules-load's, so sysinit.target's, and the
  # whole boot's. Only fancontrol reads it, so fancontrol loads it. The patch sleeps 1 ms, as
  # upstream does since Fred78290/nct6687d#227, which nixpkgs' version predates; it's from the
  # msleep-address-verify branch of the nct6687d h clone.
  boot.extraModulePackages = [
    (config.boot.kernelPackages.nct6687d.overrideAttrs (old: {
      patches = old.patches or [ ] ++ [
        ./nct6687d/0001-Sleep-1-ms-not-1-s-between-the-two-reads-of-the-EC-a.patch
      ];
    }))
  ];
  boot.kernelModules = [
    "kvm-amd"
    "i2c-dev"
  ];

  # Radiator fans live on the Phanteks Nexus+ 2 hub, plugged into the
  # SYS_FAN #1 header (pwm3 on the nct6687). Curve targets k10temp Tctl.
  # hwmonN indices follow probe order, which isn't stable across boots (the
  # spd5118 DIMM sensors race the nct6687), so the config uses absolute paths
  # through /run/fancontrol/<name> symlinks that preStart rebuilds by driver
  # name. With absolute paths fancontrol skips its DEVPATH/DEVNAME checks.
  hardware.fancontrol = {
    enable = true;
    config = ''
      INTERVAL=10
      FCTEMPS=/run/fancontrol/nct6687/pwm3=/run/fancontrol/k10temp/temp1_input
      FCFANS=/run/fancontrol/nct6687/pwm3=/run/fancontrol/nct6687/fan3_input
      MINTEMP=/run/fancontrol/nct6687/pwm3=45
      MAXTEMP=/run/fancontrol/nct6687/pwm3=75
      MINSTART=/run/fancontrol/nct6687/pwm3=100
      MINSTOP=/run/fancontrol/nct6687/pwm3=70
      MINPWM=/run/fancontrol/nct6687/pwm3=70
      MAXPWM=/run/fancontrol/nct6687/pwm3=200
    '';
  };
  systemd.services.fancontrol = {
    serviceConfig.RuntimeDirectory = "fancontrol";
    preStart = ''
      ${lib.getExe' pkgs.kmod "modprobe"} nct6687
      for hwmon in /sys/class/hwmon/hwmon*; do
        name=$(cat "$hwmon/name")
        case "$name" in
          k10temp | nct6687) ln -sfn "$hwmon" "/run/fancontrol/$name" ;;
        esac
      done
      test -e /run/fancontrol/k10temp && test -e /run/fancontrol/nct6687
    '';
  };

  # Sensor and I2C tools
  environment.systemPackages = [
    pkgs.lm_sensors
    pkgs.i2c-tools
  ];
  boot.blacklistedKernelModules = [ "nouveau" ];

  # Use the latest NVIDIA open drivers.
  # See https://www.nvidia.com/en-us/drivers/unix/linux-amd64-display-archive/
  # and https://github.com//NVIDIA/open-gpu-kernel-modules/
  hardware.nvidia.open = true;
  #
  # The open kernel module probes the GPU synchronously (nvidia/), so its 1.5 s probe doesn't hold
  # back every other module load at boot. nixpkgs takes the open module's patches only as an
  # argument outside `override`'s reach, so they go onto the open module's derivation itself.
  #
  # Its modules are installed uncompressed. The kernel's modules_install xz-compresses them, and
  # nvidia.ko is 28 MB: decompressing it took the kernel about 0.25 s of every boot, before the GPU
  # probe the greeter waits on could start, where reading the uncompressed file takes a few ms.
  hardware.nvidia.package =
    let
      package = config.boot.kernelPackages.nvidiaPackages.latest.override {
        disable32Bit = true;
      };
    in
    package
    // {
      open = package.open.overrideAttrs (old: {
        patches = old.patches ++ [ ./nvidia/0001-kernel-open-Probe-the-GPU-synchronously.patch ];
        postInstall = (old.postInstall or "") + ''
          find "$out/lib/modules" -name '*.ko.xz' -exec xz --decompress {} +
        '';
      });
    };

  # The zone of "Are we Wayland yet?" with the answer "mostly yes!".
  hardware.nvidia.modesetting.enable = true;

  # Enable power management so DPMS wake works correctly.
  # This sets NVreg_PreserveVideoMemoryAllocations=1 and enables the
  # nvidia-suspend/resume/hibernate systemd services.
  hardware.nvidia.powerManagement.enable = true;

  # Turn off the NVIDIA settings GUI. It's not for Wayland yet.
  hardware.nvidia.nvidiaSettings = false;

  # nixpkgs puts nvidia_uvm, CUDA's unified memory module, in boot.kernelModules for the open driver,
  # whose `softdep nvidia post: nvidia-uvm` doesn't take (nixpkgs#334180). systemd-modules-load runs
  # before sysinit.target, and loading nvidia_uvm loads nvidia and waits out its 1.5 s GPU probe,
  # so the whole boot after sysinit waited on a module nothing uses until CUDA runs. Leave it out
  # of modules-load.d and load it from a service that nothing waits for instead.
  #
  # Start that service as early as modules-load would have, though: loading nvidia_uvm loads nvidia,
  # and the GPU probe holds the console lock, so the greeter can't open its terminal until the probe
  # ends. Left to udev, nvidia loaded 1.2 s later and the greeter came 0.3 s later. A target orders
  # itself after the units it wants unless one side has DefaultDependencies=no, so with it here,
  # sysinit.target doesn't wait for this.
  environment.etc."modules-load.d/nixos.conf".source = lib.mkForce (
    pkgs.writeText "nixos.conf" (
      lib.concatStringsSep "\n" (lib.remove "nvidia_uvm" config.boot.kernelModules) + "\n"
    )
  );
  systemd.services.nvidia-uvm = {
    description = "Load NVIDIA's unified memory module, for CUDA";
    wantedBy = [ "sysinit.target" ];
    # Not after systemd-udevd, which starts 0.7 s into stage 2: udev makes the /dev/nvidia* nodes
    # when the modules appear, and coldplug replays the modules' add events for it if they load
    # before it's listening.
    unitConfig.DefaultDependencies = false;
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${lib.getExe' pkgs.kmod "modprobe"} nvidia_uvm";
    };
  };

  # Turn on the NVIDIA NixOS module which keys on this value.
  services.xserver.videoDrivers = [ "nvidia" ];

  # Enable Bluetooth, and work around a misconfiguration in the ConfigurationDirectoryMode.
  hardware.bluetooth.enable = true;
  systemd.services.bluetooth.serviceConfig.ConfigurationDirectoryMode = "0755";
  hardware.logitech.wireless.enable = true;
}

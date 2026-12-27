{
  config,
  lib,
  pkgs,
  ...
}:

let
  # The files of linux-firmware that zebul's devices load: the MediaTek MT7922's Wi-Fi and Bluetooth, and
  # the RTL8125B Ethernet.
  firmware = [
    "mediatek/BT_RAM_CODE_MT7922_1_1_hdr.bin"
    "mediatek/WIFI_MT7922_patch_mcu_1_1_hdr.bin"
    "mediatek/WIFI_RAM_CODE_MT7922_1.bin"
    "rtl_nic/rtl8125b-2.fw"
  ];
in
{
  # Only the firmware zebul's devices load, instead of all of linux-firmware (840 MiB) and the
  # rest of `hardware.enableRedistributableFirmware`. The NVIDIA driver brings its GSP firmware, and the
  # CPU's microcode and the wireless regulatory database are below. A device that wants more (the 7950X's
  # integrated GPU, if it's turned on in the firmware setup) logs "Direct firmware load for <file>
  # failed"; `modinfo -F firmware <module>` lists what a driver can ask for.
  hardware.firmware = [
    (pkgs.runCommand "zebul-firmware" { inherit firmware; } ''
      cd ${pkgs.linux-firmware}/lib/firmware
      for file in $firmware; do
        install -Dm444 "$file" "$out/lib/firmware/$file"
      done
    '')
  ];
  hardware.wirelessRegulatoryDatabase = true;
  hardware.cpu.amd.updateMicrocode = true;

  # Radiator fans live on the Phanteks Nexus+ 2 hub, plugged into the
  # SYS_FAN #1 header (pwm3 on the nct6687, whose driver the kernel is built with:
  # kernel/nct6687). Curve targets k10temp Tctl.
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

  # Use the latest NVIDIA open drivers.
  # See https://www.nvidia.com/en-us/drivers/unix/linux-amd64-display-archive/
  # and https://github.com//NVIDIA/open-gpu-kernel-modules/
  hardware.nvidia.open = true;
  #
  # The kernel has the open driver built in (kernel/nvidia), so nixpkgs' package of its modules is
  # left out here.
  hardware.nvidia.package =
    config.boot.kernelPackages.nvidiaPackages.latest.override { disable32Bit = true; }
    // {
      open = pkgs.emptyDirectory;
    };

  # The zone of "Are we Wayland yet?" with the answer "mostly yes!".
  hardware.nvidia.modesetting.enable = true;

  # Enable power management so DPMS wake works correctly.
  # This sets NVreg_PreserveVideoMemoryAllocations=1 and enables the
  # nvidia-suspend/resume/hibernate systemd services.
  hardware.nvidia.powerManagement.enable = true;

  # Turn off the NVIDIA settings GUI. It's not for Wayland yet.
  hardware.nvidia.nvidiaSettings = false;

  # Hide variable refresh from the driver. Otherwise it does a G-Sync handshake with the monitor at each
  # boot, 0.15 s of busy waiting, and nothing uses the result: Canoe has no adaptive sync. Take this out if
  # it gets that.
  boot.extraModprobeConfig = ''
    options nvidia_modeset conceal_vrr_caps=1
  '';

  # The drivers are built in, and start before the root filesystem is mounted: put their firmware in the
  # initrd. NVIDIA's is the 3090 Ti's half of what the driver comes with.
  boot.initrd.extraFirmwarePaths = [
    "nvidia/${config.hardware.nvidia.package.version}/gsp_ga10x.bin"
    "nvidia/${config.hardware.nvidia.package.version}/ucodes_ga10x.bin"
    "regulatory.db"
    "regulatory.db.p7s"
  ]
  ++ firmware;

  # NixOS makes the /dev/nvidia* files when the modules load, which udev sees at once as they're built in,
  # long before the driver has found the GPU. nvidia-drm starts last, so make them when its device
  # is there. nvidia-modprobe goes by a file that only a module that was loaded has.
  services.udev.extraRules =
    let
      nvidia-modprobe = lib.getExe' (pkgs.nvidia-modprobe.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          substituteInPlace modprobe-utils/nvidia-modprobe-utils.c \
            --replace-fail '"/sys/module/%s/initstate"' '"/sys/module/%s"'
        '';
      })) "nvidia-modprobe";
      makeDevices = pkgs.writeShellScript "make-nvidia-devices" ''
        ${nvidia-modprobe} -c 255 -m
        ${nvidia-modprobe} -u -c 0
        while IFS=: read -r name value; do
          if [ "$name" = "Device Minor" ]; then
            ${nvidia-modprobe} -c $value
          fi
        done < <(${lib.getExe' pkgs.coreutils "cat"} /proc/driver/nvidia/gpus/*/information)
      '';
    in
    ''
      ACTION=="add", SUBSYSTEM=="drm", ENV{DEVTYPE}=="drm_minor", KERNEL=="card[0-9]*", DRIVERS=="nvidia", RUN+="${makeDevices}"
    '';

  # Turn on the NVIDIA NixOS module which keys on this value.
  services.xserver.videoDrivers = [ "nvidia" ];

  # Enable Bluetooth, and work around a misconfiguration in the ConfigurationDirectoryMode.
  hardware.bluetooth.enable = true;
  systemd.services.bluetooth.serviceConfig.ConfigurationDirectoryMode = "0755";
  hardware.logitech.wireless.enable = true;
}

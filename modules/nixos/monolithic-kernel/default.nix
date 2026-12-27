# A kernel with every driver built in and no support for modules (CONFIG_MODULES=n), so that nothing can
# be added to it while it runs.
#
# The kernel's package has an index of what's built in where its modules would be: modules.builtin and
# modules.builtin.modinfo, with depmod's files. By that, NixOS and kmod take a module that's built in as
# there and already loaded, and the build fails when the initrd wants one that isn't. The checks here
# do the same for everything else that names a module. ./kernel.nix builds the kernel.
#
# Its config is nixpkgs' own with a few hundred drivers and features, where nixpkgs' has about 7,300. Every
# kernel here is built from source, for its patches, so what isn't built is time saved at each update.
# ./config.nix makes the config from lists of modules and of options, and it's checked in beside the
# machine's configuration.
#
# When something is missing, add its module to the machine's list, or to ./modules-wanted.txt, for all.
# After changing any of them, or when the check below fails, make the config again from the top of the
# repository, and read its diff:
#
#   cat $(nix build --no-link --print-out-paths .#nixosConfigurations.<machine>.config.system.build.kernelConfig) > hosts/<machine>/kernel/config
#
# A driver that's built in starts before the root filesystem is mounted, so the firmware it asks for has
# to be in the initrd: boot.initrd.extraFirmwarePaths.
#
# A driver's settings have to be in boot.extraModprobeConfig to reach it (boot.monolithicKernel.commandLine).
# systemd's own modprobe.d file, which keeps dummy, ifb and bonding from making a network interface when
# they're loaded, doesn't: say the same here for those that are built.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.boot.monolithicKernel;
  inherit (config.boot.kernelPackages) kernel;
  inherit (config.networking) hostName;

  underscores = lib.replaceStrings [ "-" ] [ "_" ];

  # The `options <module> <setting>...` lines of modprobe's configuration
  options = lib.concatMap (
    line:
    let
      words = lib.filter (word: word != "") (lib.splitString " " line);
    in
    lib.optional (lib.length words > 2 && lib.head words == "options") {
      module = underscores (lib.elemAt words 1);
      settings = lib.drop 2 words;
    }
  ) (lib.splitString "\n" config.boot.extraModprobeConfig);
in
{
  options.boot.monolithicKernel = {
    enable = lib.mkEnableOption "the requirements of a kernel with no support for modules";

    stock = lib.mkOption {
      type = lib.types.package;
      example = lib.literalExpression "pkgs.linuxKernel.kernels.linux_7_3";
      description = "nixpkgs' kernel, whose version, source and config this one is made from.";
    };

    configfile = lib.mkOption {
      type = lib.types.path;
      description = "The kernel's whole config, as `system.build.kernelConfig` makes it.";
    };

    modules = lib.mkOption {
      type = lib.types.listOf lib.types.path;
      description = "Files that list the modules to build in, one on each line.";
    };

    force = lib.mkOption {
      type = lib.types.listOf lib.types.path;
      description = "Files with options to set over what the modules need, as in a .config.";
    };

    makeFlags = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "More arguments for the kernel's make.";
    };

    commandLine = lib.mkOption {
      type = lib.types.str;
      readOnly = true;
      default = lib.concatStringsSep " " (
        lib.concatMap ({ module, settings }: map (setting: "${module}.${setting}") settings) options
      );
      defaultText = lib.literalMD "the `options` lines of {option}`boot.extraModprobeConfig`";
      description = ''
        The settings of the drivers that are built in, for the kernel's CONFIG_CMDLINE. modprobe's
        configuration doesn't reach them.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    boot.monolithicKernel = {
      modules = [ ./modules-wanted.txt ];
      force = [ ./force.config ];
    };

    boot.kernelPatches = [
      # The boot waits 0.1 s for the timer of the CPU's interrupt controller to be compared with the TSC. A
      # fifth of that does as well: in a virtual machine the results are within 3 ppm.
      {
        name = "x86/apic: calibrate the timer for 20 ms, not 100";
        patch = ./0001-x86-apic-Calibrate-the-timer-for-20-ms-not-100.patch;
      }

      # zebul's GPU driver starts before the initrd is unpacked, and waited 36 ms for its firmware from there.
      # Start unpacking it earlier, on another core.
      {
        name = "initramfs: start unpacking before ACPI and PCI";
        patch = ./0001-initramfs-Start-unpacking-before-ACPI-and-PCI.patch;
      }

      # Build Terminus 8x16 into the kernel, and draw the console in it from the kernel's first line
      # on. setfont can't do that: the console starts in a built-in font until systemd-vconsole-setup
      # runs, and fbcon goes back to a built-in font whenever it moves to a new framebuffer, as when
      # nvidia-drm takes over from simpledrm. With the font built in, the console, and bootvine on it,
      # is in one font throughout. The patch is generated: see terminus-8x16/default.nix. force.config
      # turns the font on.
      {
        name = "lib/fonts: add Terminus 8x16 font";
        patch = pkgs.callPackage ./terminus-8x16 { };
      }
    ]
    # ZFS, with its driver built from the same source as its commands, pkgs.zfs_master. force.config turns
    # it on.
    ++ pkgs.zfs_master.builtinPatches {
      kernel = cfg.stock;
      inherit (cfg) configfile;
    };

    boot.kernelParams = [ "fbcon=font:TER8x16" ];

    # NixOS's module for systemd-boot goes by this, which only nixpkgs' own kernels say about themselves.
    boot.kernel.features.efiBootStub = true;
    system.requiredKernelConfig = [ (config.lib.kernelConfig.isYes "EFI_STUB") ];

    # dummy and ifb would each make a network interface when they start
    boot.extraModprobeConfig = ''
      options dummy numdummies=0
      options ifb numifbs=0
    '';

    boot.kernelPackages = pkgs.linuxKernel.packagesFor (
      (import ./kernel.nix {
        inherit lib pkgs;
        inherit (cfg.stock)
          version
          modDirVersion
          src
          kernelPatches
          ;
        inherit (cfg) configfile commandLine;
      }).overrideAttrs
        (old: {
          makeFlags = old.makeFlags ++ cfg.makeFlags;
        })
    );

    assertions = [
      {
        assertion = !kernel.config.isEnabled "MODULES";
        message = "boot.monolithicKernel needs a kernel with CONFIG_MODULES=n.";
      }
      {
        # The NVIDIA driver's NixOS module always adds a package, an empty one if its modules are built
        # in.
        assertion = lib.remove pkgs.emptyDirectory config.boot.extraModulePackages == [ ];
        message = "This kernel can't load the modules in boot.extraModulePackages. Build them into it.";
      }
    ]
    # NixOS checks a kernel's config for the options its modules require only when the kernel has no
    # `features`, and boot.kernelPackages gives every kernel some. Check this one's.
    ++ map (required: {
      assertion = required.assertion kernel.config;
      inherit (required) message;
    }) config.system.requiredKernelConfig;

    # The initrd carries no modules. NixOS asks for a few itself, and the build fails if one of those isn't
    # built in. Its default list has SATA and USB drivers that a machine may not have.
    boot.initrd.includeDefaultModules = false;

    # The drivers of the USB controllers are there from the start, and have the hubs busy enumerating by
    # the time udev is asked about every device. Its worker waits on each hub until the slowest device on
    # it has answered, and the initrd can't finish before the workers do. Nothing there needs USB.
    boot.initrd.systemd.services.systemd-udev-trigger = {
      overrideStrategy = "asDropin";
      serviceConfig.ExecStart = [
        ""
        "-udevadm trigger --type=all --action=add --subsystem-nomatch=usb --prioritized-subsystem=module,block,tpmrm,net,tty,input"
      ];
    };

    system.build.kernelConfig = pkgs.callPackage ./config.nix {
      kernel = cfg.stock;
      name = hostName;
      inherit (config.boot) kernelPatches;
      inherit (cfg) modules force;
    };

    system.checks = [
      (pkgs.runCommand "${hostName}-kernel-config-is-current" { } ''
        diff -u ${cfg.configfile} ${config.system.build.kernelConfig} || {
          echo "hosts/${hostName}/kernel/config is out of date; modules/nixos/monolithic-kernel/default.nix says how to make it again"
          exit 1
        }
        touch $out
      '')

      # localmodconfig leaves a module out without failing when it doesn't find the option that builds
      # it, or when the option's own dependencies are gone.
      (pkgs.runCommand "${hostName}-kernel-has-its-modules" { } ''
        cd ${config.system.modulesTree}/lib/modules/*
        sed 's|.*/||; s|\.ko$||; s|-|_|g' modules.builtin | sort -u > $TMPDIR/built
        cat ${lib.concatMapStringsSep " " (file: "${file}") cfg.modules} |
          sed '/^#/d; /^$/d; s|-|_|g' | sort -u > $TMPDIR/wanted
        missing=$(comm -13 $TMPDIR/built $TMPDIR/wanted)
        if [ -n "$missing" ]; then
          echo "hosts/${hostName}/kernel/config doesn't build these in:" $missing
          exit 1
        fi
        touch $out
      '')

      (pkgs.runCommand "monolithic-kernel-has-its-modules"
        {
          nativeBuildInputs = [ pkgs.kmod ];
          wanted = map underscores config.boot.kernelModules;
          unwanted = map underscores config.boot.blacklistedKernelModules;
          settings = lib.concatMap (
            { module, settings }: map (setting: "${module}.${lib.head (lib.splitString "=" setting)}") settings
          ) options;
        }
        ''
          tree=${config.system.modulesTree}
          version=$(ls $tree/lib/modules)
          builtin() { modprobe -d $tree -S $version --config /dev/null --show-depends "$1" 2>/dev/null | grep -q '^builtin'; }
          tr '\0' '\n' < $tree/lib/modules/$version/modules.builtin.modinfo > $TMPDIR/modinfo

          if find -L $tree/lib/modules -name '*.ko*' | grep .; then
            echo "this kernel can't load these modules"
            touch $TMPDIR/failed
          fi
          for module in $wanted; do
            builtin $module || { echo "boot.kernelModules has $module, which isn't built in"; touch $TMPDIR/failed; }
          done
          for module in $unwanted; do
            ! builtin $module || { echo "boot.blacklistedKernelModules has $module, which is built in"; touch $TMPDIR/failed; }
          done
          for setting in $settings; do
            grep -qE "^''${setting%%.*}\.parm(type)?=''${setting#*.}:" $TMPDIR/modinfo ||
              { echo "boot.extraModprobeConfig sets $setting, which nothing built in has"; touch $TMPDIR/failed; }
          done
          [ ! -e $TMPDIR/failed ]
          touch $out
        ''
      )
    ];
  };
}

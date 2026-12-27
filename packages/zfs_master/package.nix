# OpenZFS from a pinned commit on master, for kernels newer than any release supports.
#
# Releases trail new kernels by months, but master gains support during the kernel's release
# candidates and declares it in META within days of the release. This builds nixpkgs' own recipe
# (generic.nix) at a master commit, so the result drops into `boot.zfs.package`. Its driver comes from
# the same commit, either way: `passthru.kernelModule kernelPackages` builds the matching
# `boot.zfs.modulePackage`, and `passthru.builtinPatches` gives the patches that build it into a kernel.
#
# Create pools with `-o compatibility=openzfs-2.4` and never run a bare `zpool upgrade`. Then any
# 2.4 release can import them, and this package can go once a release supports the kernel.
#
# To move the pin, update `rev`, `date`, and `hash` (`nix flake prefetch github:openzfs/zfs/<rev>`),
# and `kernelMax` to META's Linux-Maximum (the build checks it), then run the ZTS shards:
#
#   nix build .#zfs_master.zts.sanity.zts-sanity-{1,2,3,4}-of-4
#
# nixpkgs' `zfs` is poisoned in this flake's overlay, so this is opted into by name.
{ lib, pkgs }:

let
  rev = "6afc5ec4ffbeb3361799fd0d9beebfaf781c0397";
  date = "2026-12-21";
  hash = "sha256-Ui09ovTYkV4ET05Ij1XNfJVf8HVRnA10cMU2qgKLD6o=";
  kernelMax = "7.3";

  generic = "${pkgs.path}/pkgs/os-specific/linux/zfs/generic.nix";

  innerArgs = {
    version = "2.4.99-unstable-${date}";
    inherit rev hash;
    kernelModuleAttribute = "zfs_unstable";
    kernelMinSupportedMajorMinor = "4.18";
    kernelMaxSupportedMajorMinor = kernelMax;
    extraLongDescription = ''
      This is built from OpenZFS master at ${rev}.
    '';
    tests = { };
  };

  # Master moves files that generic.nix's postPatch edits, so point those edits at the new paths.
  # openzfs/zfs@0d44b58 folded libshare into libzfs.
  moved = {
    "./lib/libshare/os/linux/nfs.c" = "./lib/libzfs/os/linux/libzfs_share_nfs.c";
    "./lib/libshare/smb.h" = "./lib/libzfs/libzfs_share.h";
  };
  userspaceWith =
    args:
    (pkgs.callPackage generic ({ configFile = "user"; } // args) innerArgs).overrideAttrs (old: {
      # Without libudev, ZED's disk agent is compiled out: a mirror disk that comes back stays
      # REMOVED, and autoexpand never sees a disk grow. ZTS's zpool_expand tests caught this; it's
      # also NixOS/nixpkgs#570873.
      buildInputs = old.buildInputs ++ [ pkgs.systemdLibs ];

      postPatch =
        assert lib.all (path: lib.hasInfix path old.postPatch) (lib.attrNames moved);
        lib.replaceStrings (lib.attrNames moved) (lib.attrValues moved) old.postPatch;
    });
  userspace = userspaceWith { };

  # openzfs/zfs@e8e3076 rewrote snapshot automounting so the module no longer runs mount(8) and
  # umount(8), so generic.nix's edit pointing those at util-linux has nothing to match. Drop it.
  ctldirEdit = [
    "The arrays must remain the same length"
    "already part of the command and therefore has no effect"
    "zfs_ctldir.c"
    ''"/usr/bin/env", "umount"''
    ''"/usr/bin/env", "mount"''
  ];
  kernelModule =
    kernelPackages:
    (kernelPackages.callPackage generic {
      configFile = "kernel";
      inherit pkgs;
      inherit (kernelPackages) kernel;
    } innerArgs).overrideAttrs
      (old: {
        postPatch =
          let
            lines = lib.splitString "\n" old.postPatch;
            kept = lib.filter (line: !lib.any (part: lib.hasInfix part line) ctldirEdit) lines;
          in
          assert lib.length lines - lib.length kept == lib.length ctldirEdit;
          lib.concatStringsSep "\n" kept;
      });

  # The boot.kernelPatches that add ZFS to a kernel's source, to build it in with CONFIG_ZFS=y. `kernel`
  # is nixpkgs' kernel of the version to patch and `configfile` the config it will be built with:
  # ./builtin.nix says why it needs them. The other patches are from commits in the `h` clone of
  # torvalds/linux.
  builtinPatches =
    { kernel, configfile }:
    [
      {
        name = "fs: import OpenZFS";
        patch = pkgs.callPackage ./builtin.nix {
          zfs = userspace;
          inherit kernel configfile;
        };
      }
      {
        name = "fs: zfs: Don't emit .eh_frame";
        patch = ./builtin-no-eh_frame.patch;
      }
      # Only for a kernel with KASAN: with zstd 1.5.7, it doesn't link otherwise
      {
        name = "fs: zfs: Build with KASAN again";
        patch = ./builtin-kasan.patch;
      }
      # It benchmarks its checksum and RAID-Z code for 0.13 s. Let the other drivers start meanwhile.
      {
        name = "fs: zfs: Initialize in the background";
        patch = ./builtin-initialize-in-the-background.patch;
      }
    ];

  # nixpkgs deletes the installed test suite because it adds a runtime dependency on gcc. Keep it
  # in a separate build so the userspace that systems install stays as nixpkgs makes it.
  removeTests = "rm -rf $out/share/zfs/zfs-tests";
  # With pyzfs, which pyzfs_unittest tests; systems don't need it.
  suite = (userspaceWith { enablePyzfs = true; }).overrideAttrs (old: {
    name = "zfs-tests-${old.version}";
    # The suite builds its mmap_libaio helper only when libaio is found.
    buildInputs = old.buildInputs ++ [ pkgs.libaio ];
    # Patches for the suite only, from commits in the `h` clone of openzfs/zfs.
    # overlays/default.nix says how to change them.
    patches = old.patches ++ [
      # nixpkgs points zarcsummary at modinfo on PATH, rather than /sbin/modinfo.
      ./zts-constrained-path-modinfo.patch
      # zts-report.py's expectations come from OpenZFS CI, which builds with --enable-debug.
      ./zts-report-non-debug-skips.patch
      # Removing a file that misses object 128 lets the next try revisit the same slot.
      ./zts-encrypted-freeobjects-fillers.patch
      # pyzfs_unittest's interpreter otherwise sees neither pyzfs nor cffi.
      ./zts-pyzfs-pythonpath.patch
    ];
    postPatch = old.postPatch + ''
      substituteInPlace tests/zfs-tests/tests/functional/pyzfs/pyzfs_unittest.ksh.in \
        --subst-var-by pyzfsPythonPath "$out/${pkgs.python3Packages.python.sitePackages}:${
          pkgs.python3Packages.makePythonPath [ pkgs.python3Packages.cffi ]
        }"
    '';
    postInstall =
      assert lib.hasInfix removeTests old.postInstall;
      lib.replaceStrings [ removeTests ] [ "" ] old.postInstall;
  });

  zts = import ./zts.nix {
    inherit pkgs zfs suite;
    # The newest kernel the pin supports, from the binary cache.
    kernelPackages = pkgs.linuxKernel.packages."linux_${lib.replaceStrings [ "." ] [ "_" ] kernelMax}";
  };

  zfs = userspace.overrideAttrs (old: {
    passthru = old.passthru // {
      inherit
        builtinPatches
        kernelModule
        suite
        zts
        ;
      tests = zts.areas;
    };
  });
in
zfs

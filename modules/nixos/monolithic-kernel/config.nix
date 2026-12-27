# A machine's kernel config: nixpkgs' own, cut down to the modules that `modules` lists by the kernel's
# `make localmodconfig`, with all of them built in and the files in `force` on top. The result is checked in,
# like a lockfile, since evaluation reads it; ./default.nix checks that it's current.
{
  lib,
  stdenv,
  # nixpkgs' kernel of the version to configure, for its config and source
  kernel,
  # The boot.kernelPatches, since they can add options
  kernelPatches,
  # The machine's name
  name,
  # Files that list modules, one on each line
  modules,
  # Files with options to set, as in a .config
  force,
}:

let
  # Not toString, which leaves the files out of the build
  files = lib.concatMapStringsSep " " (file: "${file}");
in
stdenv.mkDerivation {
  pname = "${name}-kernel-config";
  inherit (kernel)
    version
    src
    nativeBuildInputs
    depsBuildBuild
    ;
  patches = lib.filter (patch: patch != null) (
    map (p: p.patch) (kernel.kernelPatches ++ kernelPatches)
  );

  postPatch = "patchShebangs scripts";

  buildPhase = ''
    runHook preBuild

    cat ${files modules} | sed '/^#/d; /^$/d' | sort -u > lsmod
    cp ${kernel.configfile} .config
    chmod +w .config

    # It asks about options whose defaults changed; take the defaults.
    (yes "" || true) | make LSMOD=lsmod localmodconfig > localmodconfig.log 2>&1 || {
      cat localmodconfig.log
      exit 1
    }
    scripts/kconfig/merge_config.sh -m .config ${files force}
    make olddefconfig

    # Build in what's a module still. The command line is filled in when the kernel is built
    # (boot.monolithicKernel.commandLine).
    {
      sed -n 's/=m$/=y/p' .config
      echo "# CONFIG_MODULES is not set"
      echo "CONFIG_CMDLINE_BOOL=y"
    } > monolith.config
    scripts/kconfig/merge_config.sh -m .config monolith.config
    make olddefconfig

    # Kconfig drops an option whose dependencies aren't met without a word.
    sed -n '/^CONFIG_/p; /is not set$/p' monolith.config ${files force} | while read -r line; do
      case "$line" in
        "# CONFIG_"*) ! grep -q "^''${line:2:-11}=" .config ;;
        *) grep -qxF "$line" .config ;;
      esac || {
        echo "'$line' didn't take"
        exit 1
      }
    done

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    # Leave out the versions of the kernel and the toolchain, which the kernel's build fills in, so
    # that a new version only changes this file if it changes an option.
    sed -E '/^# Linux\/.* Kernel Configuration$/d
      /^CONFIG_(CC_VERSION_TEXT|(GCC|CLANG|AS|LD|LLD|RUSTC|RUSTC_LLVM|RUSTC_LLVM_MAJOR|PAHOLE)_VERSION)=/d
      ' .config > $out
    runHook postInstall
  '';

  dontFixup = true;
}

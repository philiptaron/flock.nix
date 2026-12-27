# A kernel patch that adds OpenZFS to the kernel's source, so that it can be built in with CONFIG_ZFS=y.
#
# ZFS's configure asks a kernel what it's like, and the answers go in the patch (zfs_config.h), so they're
# only right for the version and config it's given. The config needn't mention ZFS.
#
# ZFS is under the CDDL, which doesn't go with the kernel's GPL. A kernel with this built in is for one's
# own machines, and mustn't be distributed, as in a public binary cache.
{
  lib,
  stdenv,
  autoreconfHook269,
  zfs,
  # nixpkgs' kernel of the version to patch, for its source and what it takes to build
  kernel,
  configfile,
}:

stdenv.mkDerivation {
  name = "linux-fs-zfs-${zfs.version}.patch";
  inherit (kernel) src;
  zfs = zfs.src;

  nativeBuildInputs =
    kernel.nativeBuildInputs
    ++ autoreconfHook269.propagatedNativeBuildInputs or [ ]
    ++ autoreconfHook269.propagatedBuildInputs or [ ];
  inherit (kernel) depsBuildBuild;

  postPatch = "patchShebangs scripts";

  configurePhase = ''
    runHook preConfigure
    linux=$PWD
    cp ${configfile} .config
    chmod +w .config
    make olddefconfig
    make -j"$NIX_BUILD_CORES" prepare

    cp -r --no-preserve=mode $zfs ../zfs
    cd ../zfs
    find . \( -name '*.sh' -o -name '*.pl' -o -name copy-builtin \) -exec chmod +x {} +
    patchShebangs .
    ./autogen.sh
    TEST_JOBS=$NIX_BUILD_CORES ./configure --with-config=kernel --enable-linux-builtin \
      --with-linux="$linux" --with-linux-obj="$linux"
    runHook postConfigure
  '';

  buildPhase = ''
    runHook preBuild
    mkdir -p ../a/fs ../b
    cp "$linux"/fs/{Kconfig,Makefile} ../a/fs/
    ./copy-builtin "$linux"
    cd ..
    (cd "$linux" && cp -r --parents fs/{Kconfig,Makefile,zfs} include/zfs "$OLDPWD/b/")

    # It takes automake's files along, with the paths of this build in them. The kernel reads only
    # Kbuild and Kconfig.
    find b -name .deps -prune -exec rm -r {} +
    find b/fs/zfs b/include/zfs -type f \
      \( -name 'Makefile*' -o -name '*.in' -o -name '*.am' -o -name .gitignore \) -delete
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    # diff exits 1 when the files differ, which they always do here.
    diff -Nur a b > $out || [ $? -eq 1 ]
    grep -q '^+++ b/include/zfs/zfs_config.h' $out
    runHook postInstall
  '';

  dontFixup = true;

  meta.license = lib.licenses.cddl;
}

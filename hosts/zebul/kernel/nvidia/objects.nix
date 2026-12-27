# nv-kernel.o and nv-modeset-kernel.o, the most of NVIDIA's open kernel modules: about 1,400 C files
# that don't depend on the kernel they're for, so they're only built once per driver release.
{
  stdenv,
  version,
  src,
}:

stdenv.mkDerivation {
  pname = "nvidia-open-objects";
  inherit version src;

  # nvidia-modeset has an xz decoder of its own, which clashes with the kernel's when it's built in.
  patches = [ ./objects-use-the-kernel-s-xz-decoder.patch ];

  enableParallelBuilding = true;
  hardeningDisable = [ "all" ];
  makeFlags = [ "DATE=" ];

  buildPhase = ''
    runHook preBuild
    make "''${makeFlagsArray[@]}" $makeFlags -j"$NIX_BUILD_CORES" -C src/nvidia
    make "''${makeFlagsArray[@]}" $makeFlags -j"$NIX_BUILD_CORES" -C src/nvidia-modeset
    # nv-kernel.o has this function too
    $OBJCOPY --localize-symbol=nvstatusToString src/nvidia-modeset/_out/*/nv-modeset-kernel.o
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm444 -t $out src/nvidia/_out/*/nv-kernel.o src/nvidia-modeset/_out/*/nv-modeset-kernel.o
    runHook postInstall
  '';

  dontStrip = true;
  dontPatchELF = true;
}

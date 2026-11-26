# btop with its NVIDIA GPU panel. nixpkgs' btop-cuda is the same override, but of this package, so
# it can't be the starting point here.
{ prev }:

(prev.btop.override { cudaSupport = true; }).overrideAttrs (prevAttrs: {
  # Remove the .desktop icon; no need to launch btop from Gnome.
  postInstall = (prevAttrs.postInstall or "") + ''
    rm -rf $out/share/{applications,icons}
  '';
})

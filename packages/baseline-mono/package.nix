# Baseline Mono, my terminal font: our own cut of Iosevka, without the characters that are emoji by
# default, which belong to the emoji font, and with the symbols of Noto Sans Symbols and Noto Sans
# Symbols 2 that Iosevka lacks. This follows the package.nix in its own repository.
#
# The merge is a build of its own, on top of Iosevka's.
{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  iosevka,
  nodejs,
  noto-fonts,
  python3,
  unicode-character-database,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "baseline-mono";
  version = "1.0.0";

  src = fetchFromGitHub {
    owner = "philiptaron";
    repo = "baseline-mono";
    tag = "v${finalAttrs.version}";
    hash = "sha256-CzhB2x67LKlYfCrf3b8FHBg/Nt8P2kIfTVsxa2BmH88=";
  };

  # The fonts as Iosevka builds them.
  cut =
    (iosevka.override {
      # nixpkgs builds Iosevka with the newest Node, now an alpha of 27, whose npm refuses the build's
      # `--targets`. Node only runs the build; the fonts don't refer to it.
      nodejs_latest = nodejs;
      set = "Baseline";
      privateBuildPlan = "${finalAttrs.src}/private-build-plans.toml";
    }).overrideAttrs
      (old: {
        # Commits on top of Iosevka's release. The repository's package.nix says how to change them.
        postPatch = old.postPatch or "" + ''
          for patch in ${finalAttrs.src}/patches/*.patch; do
            patch -p1 < "$patch"
          done
        '';

        # The same dependencies as nixpkgs' build, which would otherwise be fetched again under this
        # package's name.
        inherit (iosevka) npmDeps;
      });

  # The fonts to take symbols from. They stay as wide as Noto drew them, which a terminal copes with.
  # Elsewhere they would run into the next letter.
  symbols = map (name: "${noto-fonts}/share/fonts/noto/${name}") [
    "NotoSansSymbols2-Regular.otf"
    "NotoSansSymbols.ttf"
  ];

  nativeBuildInputs = [ (python3.withPackages (ps: [ ps.fonttools ])) ];

  strictDeps = true;
  __structuredAttrs = true;

  buildPhase = ''
    runHook preBuild
    mkdir merged
    for font in $cut/share/fonts/truetype/*.ttf; do
      python3 -P merge.py ${unicode-character-database}/share/unicode \
        "$font" "merged/''${font##*/}" "''${symbols[@]}"
    done
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm444 -t $out/share/fonts/truetype merged/*.ttf
    install -Dm444 LICENSE.md $out/share/licenses/${finalAttrs.pname}/LICENSE.md
    runHook postInstall
  '';

  meta = {
    description = "Narrow monospace font for terminals, cut from Iosevka";
    homepage = "https://github.com/philiptaron/baseline-mono";
    license = lib.licenses.ofl;
    platforms = lib.platforms.all;
  };
})

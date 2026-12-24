# Baseline Mono, my terminal font: Iosevka built with the plan below, which is where to tune it.
# https://typeof.net/Iosevka/customizer shows what each variant looks like.
#
# The variants and most of the metrics started as Ioskeley Mono's
# (https://github.com/ahatem/IoskeleyMono, OFL-1.1), made narrower, with a line height of 1.2 em.
#
# The patches make the vulgar fractions as tall as the line and add the @, a small letter in a square
# frame.
{ iosevka, nodejs }:

(iosevka.override {
  # nixpkgs builds Iosevka with the newest Node, now an alpha of 27, whose npm refuses the build's
  # `--targets`. Node only runs the build; the fonts don't refer to it.
  nodejs_latest = nodejs;

  set = "Baseline";

  privateBuildPlan = {
    family = "Baseline Mono";
    # Every glyph in one cell, arrows and symbols too.
    spacing = "term";
    serifs = "sans";
    noCvSs = true;
    exportGlyphNames = true;

    weights = {
      Regular = {
        shape = 400;
        menu = 400;
        css = 400;
      };
      Bold = {
        shape = 700;
        menu = 700;
        css = 700;
      };
    };

    widths.Normal = {
      shape = 525;
      menu = 5;
      css = "normal";
    };

    slopes = {
      Upright = {
        angle = 0;
        shape = "upright";
        menu = "upright";
        css = "normal";
      };
      Oblique = {
        # The most Iosevka allows.
        angle = 15;
        shape = "oblique";
        menu = "oblique";
        css = "oblique";
      };
    };

    variants.design = {
      a = "double-storey-serifless";
      ampersand = "closed";
      ascii-grave = "straight";
      ascii-single-quote = "straight";
      asterisk = "penta-mid";
      at = "framed";
      b = "toothed-serifless";
      bar = "natural-slope";
      brace = "curly-flat-boundary";
      braille-dot = "square";
      c = "bilateral-inward-serifed";
      capital-a = "straight-serifless";
      capital-b = "standard-serifless";
      capital-c = "bilateral-inward-serifed";
      capital-d = "standard-serifless";
      capital-e = "serifless";
      capital-f = "serifless";
      capital-g = "toothless-corner-inward-serifed-hooked";
      capital-h = "serifless";
      capital-i = "serifed";
      capital-j = "serifless";
      capital-k = "symmetric-touching-serifless";
      capital-l = "serifless";
      capital-m = "hanging-serifless";
      capital-n = "standard-serifless";
      capital-p = "closed-serifless";
      capital-q = "crossing";
      capital-r = "standing-serifless";
      capital-s = "serifless";
      capital-t = "serifless";
      capital-u = "toothless-rounded-serifless";
      capital-v = "straight-serifless";
      capital-w = "straight-flat-top-serifless";
      capital-x = "straight-serifless";
      capital-y = "straight-serifless";
      capital-z = "straight-serifless";
      caret = "medium";
      cent = "through-cap";
      d = "toothed-serifless";
      decorative-angle-brackets = "middle";
      diacritic-dot = "square";
      dollar = "through";
      e = "flat-crossbar";
      eight = "two-circles";
      f = "flat-hook-serifless-crossbar-at-x-height";
      five = "oblique-flat-serifless";
      four = "semi-open-serifless";
      g = "single-storey-serifless";
      guillemet = "straight";
      h = "straight-serifless";
      i = "serifed";
      j = "flat-hook-serifed";
      k = "symmetric-touching-serifless";
      l = "serifed";
      lig-double-arrow-bar = "without-notch";
      lig-equal-chain = "without-notch";
      lig-hyphen-chain = "without-notch";
      lig-ltgteq = "slanted";
      lig-neq = "slightly-slanted";
      lig-plus-chain = "without-notch";
      lig-single-arrow-bar = "without-notch";
      lower-theta = "oval";
      m = "serifless";
      micro-sign = "toothed-serifless";
      n = "straight-serifless";
      nine = "open-contour";
      number-sign = "slanted";
      one = "no-base";
      p = "eared-serifless";
      paren = "flat-arc";
      percent = "rings-continuous-slash";
      pilcrow = "high";
      punctuation-dot = "square";
      q = "straight-serifless";
      question = "corner";
      r = "hookless-serifless";
      s = "serifless";
      seven = "straight-serifless";
      six = "open-contour";
      t = "flat-hook-short-neck2";
      three = "flat-top-serifless";
      tilde = "low";
      tittle = "square";
      two = "straight-neck-serifless";
      u = "toothed-serifless";
      underscore = "high";
      v = "straight-serifless";
      w = "straight-flat-top-serifless";
      x = "straight-serifless";
      y = "straight-serifless";
      z = "straight-serifless";
      zero = "dotted";
    };

    metricOverride = {
      accentClearance = 76;
      accentHeight = 162;
      accentStackOffset = 208;
      accentWidth = 182;
      archDepth = 152;
      ascender = 730;
      cap = 680;
      dotSize = "blend(weight, [100, 110], [400, 125], [900, 150])";
      essRatio = 1.03;
      essRatioLower = 1.03;
      essRatioQuestion = 1.03;
      essRatioUpper = 1.03;
      leading = 1200;
      parenSize = 860;
      periodSize = 140;
      sb = 79;
      smallArchDepth = 157;
      xHeight = 518;
    };
  };
}).overrideAttrs
  (old: {
    # Patches we carry, from commits in the `h` clone of be5invis/Iosevka.
    # overlays/default.nix says how to change it.
    patches = old.patches or [ ] ++ [
      ./0001-Make-the-vulgar-fractions-as-tall-as-the-line.patch
      ./0002-Add-an-that-is-a-small-letter-in-a-square-frame.patch
    ];

    # The same dependencies as nixpkgs' build, which would otherwise be fetched again under this
    # package's name.
    inherit (iosevka) npmDeps;
  })

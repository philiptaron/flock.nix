# Baseline Mono for everywhere but the terminal: as wide as most monospace fonts, with taller letters.
# Web pages set code at 11 or 12 pixels with such fonts in mind, and there Baseline Mono's lowercase
# rounds down to a pixel shorter than theirs.
{ baseline-mono }:

baseline-mono.override (old: {
  set = "BaselineText";

  privateBuildPlan = old.privateBuildPlan // {
    family = "Baseline Mono Text";

    widths.Normal = old.privateBuildPlan.widths.Normal // {
      shape = 600;
    };

    metricOverride = old.privateBuildPlan.metricOverride // {
      xHeight = 550;
      cap = 710;
      ascender = 755;
      sb = 85;
      leading = 1300;
    };
  };
})

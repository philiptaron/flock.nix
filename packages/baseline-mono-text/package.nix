# Baseline Mono Text: Baseline Mono for everywhere but the terminal, wider and with taller letters.
{ baseline-mono }:

baseline-mono.overrideAttrs (prev: {
  pname = "baseline-mono-text";
  cut = prev.cut.override { set = "BaselineText"; };
  symbols = [ ];

  meta = prev.meta // {
    description = "Monospace font for web pages and editors, cut from Iosevka";
  };
})

# Apostrophe with the system's Python and a small TeX Live.
#
# nixpkgs pins it to Python 3.12, with no reason given, which brings a second Python. And it puts
# texliveMedium on its PATH, 2 GiB with what only it needs (OpenJDK, Asymptote and Qt among
# them), where Apostrophe uses TeX for two things: the inline math preview runs `latex` and
# `dvipng` on a document using amsmath, amsthm, amssymb and bm (apostrophe/latex_to_PNG.py), and
# the PDF export runs pandoc, whose LaTeX template wants the packages below. The export can also
# use Typst, which needs no TeX at all.
{
  prev,
  python3Packages,
  texliveSmall,
}:

prev.apostrophe.override {
  python312Packages = python3Packages;
  texliveMedium = texliveSmall.withPackages (
    ps: with ps; [
      # The inline math preview.
      amscls
      dvipng
      # pandoc's LaTeX template, for pdflatex, xelatex and lualatex.
      bookmark
      booktabs
      fancyvrb
      footnotehyper
      lm
      lm-math
      lualatex-math
      microtype
      parskip
      selnolig
      soul
      unicode-math
      upquote
      xurl
    ]
  );
}

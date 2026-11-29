# A kernel patch that builds Terminus 8x16 into the kernel as the font TER8x16.
#
# Two parts, in one patch file:
# - lib-fonts-add-Terminus-8x16-font.patch wires the font in: its Kconfig option (FONT_TER8x16),
#   Makefile line, index and place in the font list. It's exported from the terminus-8x16 branch
#   of the `h` clone of torvalds/linux, leaving out the generated font itself:
#     git -c format.signoff=false format-patch v7.3.6 --no-numbered --zero-commit --no-signature \
#       --stdout -- . ':(exclude)lib/fonts/font_ter8x16.c'
# - lib/fonts/font_ter8x16.c, the font, generated here from nixpkgs' Terminus by psf2kernelfont.py,
#   so it follows the Terminus that nixpkgs ships.
#
# The font is ter-i16n, the code page 437 set: 256 glyphs in the order the kernel's default Unicode
# map assumes, so the kernel draws it as setfont would.
{
  runCommand,
  python3,
  terminus_font,
}:

runCommand "linux-lib-fonts-terminus-8x16.patch" { nativeBuildInputs = [ python3 ]; } ''
  python3 -P ${./psf2kernelfont.py} ${terminus_font}/share/consolefonts/ter-i16n.psf.gz \
    TER8x16 ter8x16 font_ter_8x16 > font_ter8x16.c

  {
    cat ${./lib-fonts-add-Terminus-8x16-font.patch}
    # diff exits 1 when the files differ, which they always do here.
    diff -Nu --label /dev/null --label b/lib/fonts/font_ter8x16.c /dev/null font_ter8x16.c \
      || [ $? -eq 1 ]
  } > $out
  grep -q '^+++ b/lib/fonts/font_ter8x16.c$' $out
''

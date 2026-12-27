# Limine with Terminus 8x16 as its built-in font, the same font the kernel draws the console in
# (modules/nixos/monolithic-kernel/terminus-8x16), so the boot menu, the kernel's console and bootvine share one font.
#
# The font is built in rather than loaded with `term_font`: a font file would have to live on the
# ESP, where files have been unreliable. builtin-font.py rewrites Limine's `builtin_font` array from
# nixpkgs' ter-i16n, the code page 437 set, which is the order Limine's font is in.
{
  lib,
  limine,
  python3,
  terminus_font,
}:

limine.overrideAttrs (old: {
  postPatch = (old.postPatch or "") + ''
    ${lib.getExe python3} -P ${./builtin-font.py} common/lib/gterm.c \
      ${terminus_font}/share/consolefonts/ter-i16n.psf.gz \
      "Terminus ${terminus_font.version}, 8x16, code page 437 (ter-i16n)"
  '';
})

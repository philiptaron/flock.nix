"""Write a Linux built-in console font, a lib/fonts/font_*.c file, from a PSF1 font.

The font must have 256 glyphs, 8 pixels wide, in code page 437 order: the order the kernel's
default Unicode map assumes for its built-in fonts. The output follows the kernel's own fonts:
each glyph is commented with its number, code and character, and each row with its bits.

Usage: psf2kernelfont.py FONT.psf[.gz] NAME DATA DESC > font_DATA.c
  NAME  the font's name for fbcon=font:NAME, and NAME_IDX for its index (e.g. TER8x16)
  DATA  the suffix of the font_data array (e.g. ter8x16)
  DESC  the name of the font_desc (e.g. font_ter_8x16)
"""

import gzip
import sys

path, name, data, desc = sys.argv[1:]
with open(path, "rb") as f:
    raw = f.read()
if raw[:2] == b"\x1f\x8b":
    raw = gzip.decompress(raw)

if raw[:2] != b"\x36\x04":
    sys.exit(f"{path}: not a PSF1 font")
mode, height = raw[2], raw[3]
if mode & 0x01:
    sys.exit(f"{path}: has 512 glyphs; a built-in font has 256")
glyphs = [raw[4 + i * height : 4 + (i + 1) * height] for i in range(256)]


def label(code):
    """The character in the kernel's comment style, or None above 0x7f."""
    if code < 0x20:
        return "'^%s'" % chr(code + 0x40)
    if code == 0x7F:
        return "'^?'"
    if code > 0x7F:
        return None
    return {0x27: r"'\''", 0x5C: r"'\\'"}.get(code, "'%s'" % chr(code))


out = [
    "// SPDX-License-Identifier: OFL-1.1",
    "",
    "#include <linux/module.h>",
    "",
    '#include "font.h"',
    "",
    f"#define FONTDATAMAX {256 * height}",
    "",
    f"static const struct font_data fontdata_{data} = {{",
    "\t{ 0, 0, FONTDATAMAX, 0 }, {",
]
for code, glyph in enumerate(glyphs):
    character = label(code)
    out.append(f"\t/* {code} 0x{code:02x}{' ' + character if character else ''} */")
    out += [f"\t0x{row:02x}, /* {row:08b} */" for row in glyph]
    if code != 255:
        out.append("")
out += [
    "} };",
    "",
    f"const struct font_desc {desc} = {{",
    f"\t.idx\t= {name}_IDX,",
    f'\t.name\t= "{name}",',
    "\t.width\t= 8,",
    f"\t.height = {height},",
    "\t.charcount = 256,",
    f"\t.data\t= fontdata_{data}.data,",
    "\t.pref\t= -1,",
    "};",
]
print("\n".join(out))

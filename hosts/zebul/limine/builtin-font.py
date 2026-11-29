"""Replace Limine's built-in font in common/lib/gterm.c with the glyphs of a PSF1 font.

Limine's `builtin_font` is 4096 bytes: 256 glyphs of 8x16, one byte per row, in code page 437
order. A PSF1 font of 256 8x16 glyphs in code page 437 order holds exactly that after its 4-byte
header, so its glyphs go in as they are. The array is rewritten in Limine's own layout, 16 bytes,
one glyph, to a line.

Usage: builtin-font.py common/lib/gterm.c FONT.psf[.gz] DESCRIPTION
"""

import gzip
import re
import sys

gterm, font, description = sys.argv[1:]

with open(font, "rb") as f:
    raw = f.read()
if raw[:2] == b"\x1f\x8b":
    raw = gzip.decompress(raw)
if raw[:2] != b"\x36\x04" or raw[2] & 0x01 or raw[3] != 16:
    sys.exit(f"{font}: not a PSF1 font of 256 8x16 glyphs")
glyphs = raw[4 : 4 + 4096]

with open(gterm) as f:
    source = f.read()

array = re.compile(
    r"// Builtin font originally taken from:\n(?://.*\n)*"
    r"static const uint8_t builtin_font\[\] = \{\n(?P<bytes>.*?)\n\};",
    re.S,
)
match = array.search(source)
if not match:
    sys.exit(f"{gterm}: no builtin_font array where it's expected")
if len(re.findall(r"0x[0-9a-fA-F]{2}", match.group("bytes"))) != 4096:
    sys.exit(f"{gterm}: builtin_font isn't 4096 bytes")

lines = [", ".join(f"0x{b:02x}" for b in glyphs[i : i + 16]) for i in range(0, 4096, 16)]
replacement = (
    f"// Builtin font: {description}\n"
    "static const uint8_t builtin_font[] = {\n  " + ",\n  ".join(lines) + "\n};"
)
with open(gterm, "w") as f:
    f.write(source[: match.start()] + replacement + source[match.end() :])

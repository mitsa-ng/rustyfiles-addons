"""Writes mangrove-wordmark.svg beside this script: the Mangrove logo (mangrove.svg) beside the name, "man" in ink and
"grove" in green, letters as outlines from rustyfiles' Bricolage Grotesque 96pt SemiBold (SIL OFL 1.1), the way
rustyfiles' tools/make_wordmark.py draws its own. No harfbuzz here: advances from the font, no kerning.

    python3 make_wordmark.py <rustyfiles checkout>
The ink colour stays #f2f0ec: the app swaps exactly that one for a dark ink on a light theme.
"""
import re
import sys
from pathlib import Path

from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont

HERE = Path(__file__).resolve().parent
FONT = Path(sys.argv[1]) / "crates" / "rf-app" / "assets" / "fonts" / "BricolageGrotesque96pt-SemiBold.otf"
INK, GREEN = "#f2f0ec", "#2bd47a"
LOGO_SIZE, TEXT_SIZE, GAP, TRACKING = 1000.0, 640.0, 120.0, -0.03

tt = TTFont(FONT)
scale = TEXT_SIZE / tt["head"].unitsPerEm
glyphs, cmap, hmtx = tt.getGlyphSet(), tt.getBestCmap(), tt["hmtx"]
baseline, x, parts = LOGO_SIZE * 0.80, LOGO_SIZE + GAP, []
for word, colour in (("man", INK), ("grove", GREEN)):
    pen = SVGPathPen(glyphs)
    for ch in word:
        name = cmap[ord(ch)]
        glyphs[name].draw(TransformPen(pen, (scale, 0, 0, -scale, x, baseline)))
        x += hmtx[name][0] * scale + TRACKING * TEXT_SIZE
    parts.append(f'<path fill="{colour}" d="{pen.getCommands()}"/>')
width = x - TRACKING * TEXT_SIZE
m = re.search(r'<svg[^>]*viewBox="([^"]+)"[^>]*>(.*)</svg>', (HERE / "mangrove.svg").read_text(), re.S)
(HERE / "mangrove-wordmark.svg").write_text(
    "<!-- Mangrove wordmark: the logo and the name, letters as outlines (Bricolage Grotesque, SIL OFL 1.1). Made by make_wordmark.py. -->\n"
    f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {width:.1f} {LOGO_SIZE:.0f}">\n'
    f'<svg x="0" y="0" width="{LOGO_SIZE:.0f}" height="{LOGO_SIZE:.0f}" viewBox="{m.group(1)}">\n{m.group(2).strip()}\n</svg>\n'
    + "\n".join(parts) + "\n</svg>\n")

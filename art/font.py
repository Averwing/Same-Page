# Makes Fonts/MapText.ttf from IM Fell English: the old-style numbers are raised to one full height so 0 does not look like o.
# Usage: python3 font.py IMFellEnglish_400Regular.ttf
import sys
from fontTools.ttLib import TTFont
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.boundsPen import BoundsPen
f = TTFont(sys.argv[1]); gs, cmap = f.getGlyphSet(), f.getBestCmap()
def bounds(n):
    b = BoundsPen(gs); gs[n].draw(b); return b.bounds
six = bounds(cmap[ord('6')]); top = six[3]; new = {}
for c in '0123456789':
    n = cmap[ord(c)]; x0, y0, x1, y1 = bounds(n)
    k = top / (y1 - y0); kx = 1 + (k - 1) * .45  # taller, but only a little wider
    p = TTGlyphPen(None); gs[n].draw(TransformPen(p, (kx, 0, 0, k, 0, -y0 * k)))
    new[n] = (p.glyph(), round(f['hmtx'][n][0] * kx))
for n, (g, w) in new.items():
    f['glyf'][n] = g; g.recalcBounds(f['glyf']); f['hmtx'][n] = (w, g.xMin)
for t in ('fpgm', 'prep', 'cvt ', 'GSUB', 'hdmx', 'LTSH', 'VDMX'):
    if t in f and t != 'GSUB': del f[t]
for r in f['name'].names:
    if r.nameID in (1, 3, 4, 6, 16): r.string = 'MapText'
f.save('../Fonts/MapText.ttf')

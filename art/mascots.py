# Packs the mascots from beasts.py, and the scrap of paper they speak on, into Textures/Mascots.tga.
# Needs: pip install playwright pillow numpy, and Chrome. Run it from the art folder.
import asyncio, io, math, random, struct, sys, numpy as np
from PIL import Image
from playwright.async_api import async_playwright
import beasts
CELL, ROW = 146, 7  # must match Mascots.lua, and so must the order in beasts.py
r = random.Random(11)
DEFS='''<defs><pattern id="hatch" width="7" height="7" patternUnits="userSpaceOnUse" patternTransform="rotate(38)"><path d="M0 0V7" stroke="#2B1608" stroke-width="3" opacity=".5"/></pattern>
<filter id="paper" x="-8%" y="-8%" width="116%" height="116%" color-interpolation-filters="sRGB"><feTurbulence type="fractalNoise" baseFrequency=".035" numOctaves="2" seed="7" result="w"/><feDisplacementMap in="SourceGraphic" in2="w" scale="4" xChannelSelector="R" yChannelSelector="G" result="g"/>
<feTurbulence type="fractalNoise" baseFrequency=".03 .05" numOctaves="4" seed="12"/><feColorMatrix values="0 0 0 0 .30 0 0 0 0 .17 0 0 0 0 .05 0 0 0 1.1 -.55"/><feComposite in2="g" operator="in" result="stain"/>
<feMorphology in="g" operator="dilate" radius="4.500" result="d"/><feGaussianBlur in="d" stdDeviation="1.200"/><feColorMatrix values="0 0 0 0 .96 0 0 0 0 .89 0 0 0 0 .71 0 0 0 6 -2" result="cut"/>
<feMorphology in="d" operator="dilate" radius="1.200"/><feGaussianBlur stdDeviation="1"/><feColorMatrix values="0 0 0 0 .13 0 0 0 0 .06 0 0 0 0 .02 0 0 0 1 0" result="rim"/>
<feMerge><feMergeNode in="rim"/><feMergeNode in="cut"/><feMergeNode in="g"/><feMergeNode in="stain"/></feMerge></filter></defs>'''
def sheet(x0, y0, x1, y1):  # an old sheet: wavy, nibbled edges with a few bites missing
    pts = []
    def side(ax, ay, bx, by, nx, ny):
        L = max(abs(bx - ax), abs(by - ay)); n = int(L / 5); ph = [r.uniform(0, 6.3) for _ in range(3)]
        bites = [(r.uniform(.12, .88), r.uniform(1, 2.5), r.uniform(6, 13) / L) for _ in range(3)]
        for i in range(n):
            t = i / n; d = 2.2 * math.sin(t * L / 37 + ph[0]) + 1.6 * math.sin(t * L / 15 + ph[1]) + r.uniform(-1.3, 1.3)
            for c, deep, wide in bites: d += deep * max(0, 1 - abs(t - c) / wide)
            d = max(d, -1.5) * min(1, min(t, 1 - t) * 14 + .2)
            pts.append((ax + (bx - ax) * t + nx * d, ay + (by - ay) * t + ny * d))
    side(x0, y0, x1, y0, 0, 1); side(x1, y0, x1, y1, -1, 0); side(x1, y1, x0, y1, 0, -1); side(x0, y1, x0, y0, 1, 0)
    return 'M' + ' '.join(f'{x:.1f} {y:.1f}' for x, y in pts) + 'z'
def tga(im, path):
    a = np.array(im)[::-1]; h, w = a.shape[:2]
    open(path, 'wb').write(struct.pack('<BBBHHBHHHHBB', 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 8) + a[:, :, [2, 1, 0, 3]].tobytes())
def bleed(im):  # clear pixels take the colour next to them, so edges do not go dark in the game
    a = np.array(im).astype(np.float32); m = a[..., 3] > 0; rgb = a[..., :3].copy()
    for _ in range(4):
        s = np.zeros_like(rgb); c = np.zeros(m.shape, np.float32)
        for d in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            s += np.roll(rgb * m[..., None], d, (0, 1)); c += np.roll(m, d, (0, 1))
        n = (~m) & (c > 0); rgb[n] = s[n] / c[n][:, None]; m = m | n
    a[..., :3] = rgb; return Image.fromarray(a.astype(np.uint8))
def scrap(w, h):
    d = sheet(3, 3, w - 3, h - 3)
    return (f'<clipPath id="c"><path d="{d}"/></clipPath><filter id="b"><feGaussianBlur stdDeviation="5"/></filter><path d="{d}" fill="#EAD4A6"/>'
            f'<g clip-path="url(#c)"><path d="{d}" fill="none" stroke="#6B3A12" stroke-width="10" filter="url(#b)" opacity=".7"/></g><path d="{d}" fill="none" stroke="#2A1305" stroke-width="1.6" stroke-linejoin="round"/>')
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(channel='chrome')
        async def shot(w, h, box, body, k):
            pg = await b.new_page(viewport={'width': w, 'height': h}, device_scale_factor=k)
            await pg.set_content(f'<style>body{{margin:0;background:transparent}}</style><svg width="{w}" height="{h}" viewBox="{box}" style="display:block">{DEFS}{body}</svg>')
            d = await pg.screenshot(omit_background=True); await pg.close()
            return Image.open(io.BytesIO(d)).convert('RGBA')
        A = Image.new('RGBA', (1024, 1024))
        for i, (k, f) in enumerate(beasts.M.items()):
            im = await shot(216, 216, '-8 -8 216 216', f'<g filter="url(#paper)">{f()}</g>', 2)
            A.paste(im.convert('RGBa').resize((CELL - 4, CELL - 4), Image.LANCZOS).convert('RGBA'), (i % ROW * CELL + 2, i // ROW * CELL + 2))
        A.paste(await shot(218, 64, '0 0 218 64', scrap(218, 64), 2), (586, 736))
        tga(bleed(A), '../Textures/Mascots.tga'); A.save('/tmp/mascots.png')
        print(' '.join(beasts.M))
asyncio.run(main())

# Draws Textures/Page.tga (the two sheets of paper and every pen mark) and prints the table for Skin.lua.
# Needs: pip install playwright pillow numpy, and Chrome. Run it from the art folder.
import asyncio, base64, io, random, struct, numpy as np
from PIL import Image
from playwright.async_api import async_playwright
W, H = 800, 560
BLUE, RED, GREEN, INK = '#1F3F78', '#A8261C', '#1E6B3E', '#2A2520'
FONT = base64.b64encode(open('../Fonts/Kalam.ttf', 'rb').read()).decode()
r = random.Random(5)
DEFS = '''<defs>
<filter id="pen" x="-10%" y="-10%" width="120%" height="120%"><feTurbulence type="fractalNoise" baseFrequency=".045" numOctaves="2" seed="4"/><feDisplacementMap in="SourceGraphic" scale="2.6" xChannelSelector="R" yChannelSelector="G"/></filter>
<filter id="fib" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency=".012 .02" numOctaves="5" seed="8"/><feColorMatrix values="0 0 0 0 .45  0 0 0 0 .32  0 0 0 0 .14  0 0 0 .55 -.2"/><feComposite in2="SourceGraphic" operator="in"/></filter>
<filter id="spk" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency=".7" numOctaves="2" seed="2"/><feColorMatrix values="0 0 0 0 .3  0 0 0 0 .2  0 0 0 0 .1  0 0 0 .9 -.5"/><feComposite in2="SourceGraphic" operator="in"/></filter>
<filter id="sh" x="-10%" y="-10%" width="120%" height="125%"><feGaussianBlur stdDeviation="5"/></filter>
<filter id="worn"><feTurbulence type="fractalNoise" baseFrequency=".25" numOctaves="3" seed="9" result="n"/><feColorMatrix in="n" values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0 0 0 -5 3.75" result="m"/><feComposite in="SourceGraphic" in2="m" operator="in"/></filter>
<linearGradient id="clip" x1="0" x2="1"><stop offset="0" stop-color="#59636E"/><stop offset=".45" stop-color="#E9EEF2"/><stop offset="1" stop-color="#6E7883"/></linearGradient>
</defs>'''
def sheet(x0, y0, x1, y1, torn=''):  # paper with slightly uneven edges; sides named in torn are ripped
    pts = []
    def side(ax, ay, bx, by, nx, ny, rip):
        n = int(max(abs(bx - ax), abs(by - ay)) / (6 if rip else 26))
        for i in range(n):
            t = i / n; j = r.uniform(-3.4, 3.4) if rip else r.uniform(-.8, .8)
            pts.append((ax + (bx - ax) * t + nx * j, ay + (by - ay) * t + ny * j))
    side(x0, y0, x1, y0, 0, 1, 't' in torn); side(x1, y0, x1, y1, 1, 0, 'r' in torn)
    side(x1, y1, x0, y1, 0, 1, 'b' in torn); side(x0, y1, x0, y0, 1, 0, 'l' in torn)
    return 'M' + ' '.join(f'{x:.1f} {y:.1f}' for x, y in pts) + 'z'
def paper(d, fill, edge):
    return (f'<path d="{d}" fill="#000" opacity=".55" transform="translate(2 5)" filter="url(#sh)"/><path d="{d}" fill="{fill}" stroke="{edge}" stroke-width="1.2" stroke-linejoin="round"/>'
            f'<path d="{d}" fill="#000" filter="url(#fib)"/><path d="{d}" fill="#000" filter="url(#spk)" opacity=".5"/>')
def pages():
    s = DEFS + f'<g transform="rotate(1.3 555 280)">{paper(sheet(322, 12, 788, 546), "#D9CBA6", "#8A774E")}</g>'
    s += paper(sheet(318, 10, 790, 548, 'b'), '#F3EAD3', '#A08D63')
    # a mug ring, because parties plan in taverns
    s += '<g fill="none" stroke="#8A5A24" filter="url(#pen)"><circle cx="716" cy="424" r="43" stroke-width="5" opacity=".13"/><circle cx="716" cy="424" r="46" stroke-width="1.6" opacity=".22"/><path d="M690 389a43 43 0 0 1 60 8" stroke-width="7" opacity=".1"/></g>'
    for k in range(20): s += f'<path d="M332 {121.5 + 18 * k}H780" stroke="#7E9CC0" stroke-width="1" opacity=".42"/>'
    s += '<path d="M372.500 98V466" stroke="#C8564A" stroke-width="1.3" opacity=".6"/>'
    s += f'<path d="M380 60c40 -5 90 3 150 -2" fill="none" stroke="{BLUE}" stroke-width="2.6" stroke-linecap="round" filter="url(#pen)"/>'
    s += f'<path d="M452 92H760" fill="none" stroke="{INK}" stroke-width="1.5" stroke-dasharray="1.5 4" stroke-linecap="round" opacity=".7"/>'
    # your note, torn from a notebook and clipped on
    s += f'<g transform="rotate(-.5 168 264)">{paper(sheet(12, 48, 334, 484, "t"), "#FBF6E6", "#B3A47E")}</g>'
    s += f'<path d="M36 88c60 -4 80 3 112 -1" fill="none" stroke="{RED}" stroke-width="2.2" stroke-linecap="round" filter="url(#pen)"/>'
    s += '<g fill="none" stroke-linecap="round" transform="rotate(8 312 66)"><path d="M304 92V44a9.500 9.500 0 0 1 19 0v44a6 6 0 0 1-12 0V52" stroke="#2A2F35" stroke-width="5"/><path d="M304 92V44a9.500 9.500 0 0 1 19 0v44a6 6 0 0 1-12 0V52" stroke="url(#clip)" stroke-width="3"/></g>'
    return s
svg = lambda w, h, b: f'<svg width="{w}" height="{h}" viewBox="0 0 {w} {h}" style="display:block">{DEFS}{b}</svg>'
pen = lambda d, c, w: f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round" filter="url(#pen)"/>'
P = {}
def slab(fill, edge): return svg(100, 48, f'<path d="M6 5L95 4L96 43L4 44z" fill="{fill}" stroke="{edge}" stroke-width="2.2" stroke-linejoin="round" filter="url(#pen)"/>')
P['ink'] = (100, 48, slab(BLUE, '#14294F'))
P['plain'] = (100, 48, slab('#FBF6E6', INK))
P['off'] = (100, 48, svg(100, 48, '<path d="M6 5L95 4L96 43L4 44z" fill="none" stroke="#6E675B" stroke-width="1.8" stroke-dasharray="5 4" filter="url(#pen)"/>'))
P['loop'] = (120, 48, svg(120, 48, pen('M98 9C70 2 22 3 9 17c-10 13 10 25 50 26 36 1 56 -9 54 -22C111 9 84 5 52 7', RED, 2.8)))
box = pen('M5 6L25 5L26 25L5 26z', INK, 2)
P['box'] = (30, 30, svg(30, 30, box))
P['tick'] = (30, 30, svg(30, 30, box + pen('M8 14l6 8L27 3', RED, 3.8)))
P['yes'] = (30, 30, svg(30, 30, pen('M5 16l7 9L25 5', GREEN, 4)))
P['dots'] = (30, 30, svg(30, 30, ''.join(f'<circle cx="{x}" cy="18" r="2.4" fill="#7A7264"/>' for x in (6, 15, 24))))
P['x'] = (30, 30, svg(30, 30, pen('M6 6L24 25M25 5L6 25', INK, 3.4)))
def stamp(a, c): return svg(170, 60, f'<g filter="url(#worn)"><g transform="rotate(-4 85 30)"><rect x="8" y="8" width="154" height="44" rx="6" fill="none" stroke="{c}" stroke-width="4"/><rect x="13.500" y="13.500" width="143" height="33" rx="3" fill="none" stroke="{c}" stroke-width="1.4"/><text x="85" y="39.500" text-anchor="middle" font-family="K" font-size="25" fill="{c}" textLength="128">{a}</text></g></g>')
P['st_ok'] = (170, 60, stamp('ALL AGREED', GREEN))
P['st_clash'] = (170, 60, stamp('TALK FIRST', RED))
# minimap button: the shared page itself, one line of ink per player and a pin
lines = ''.join(f'<path d="M{19 + i % 2} {24 + i * 6.6}h{w}" stroke="{c}" stroke-width="3.3" stroke-linecap="round"/>' for i, (w, c) in enumerate(((25, BLUE), (19, RED), (24, GREEN), (16, '#B06A10'), (22, '#6A2E8C'))))
P['mini'] = (64, 64, svg(64, 64, f'<g transform="rotate(-8 32 34)"><path d="M12 11H53V50L43 60H12z" fill="#000" opacity=".5" transform="translate(1.500 2.500)"/><path d="M12 11H53V50L43 60H12z" fill="#F8F0DA" stroke="#1C1712" stroke-width="3" stroke-linejoin="round"/><path d="M53 50H43V60z" fill="#CDBB8C" stroke="#1C1712" stroke-width="2.4" stroke-linejoin="round"/>{lines}</g><circle cx="30" cy="11" r="7.5" fill="#C9302A" stroke="#1C1712" stroke-width="2.6"/><circle cx="27.500" cy="8.500" r="2.2" fill="#FFB9B0"/>'))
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
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(channel='chrome')
        async def shot(html, w, h, k):
            pg = await b.new_page(viewport={'width': w, 'height': h}, device_scale_factor=k)
            await pg.set_content(f'<!doctype html><style>@font-face{{font-family:K;src:url(data:font/ttf;base64,{FONT})}}body{{margin:0;background:transparent}}</style>' + html)
            await pg.evaluate('document.fonts.load("20px K")')
            d = await pg.screenshot(omit_background=True); await pg.close()
            return Image.open(io.BytesIO(d)).convert('RGBA')
        A = Image.new('RGBA', (1024, 1024)); bh = round(H * 1024 / W)
        A.paste((await shot(f'<svg width="{W}" height="{H}" viewBox="0 0 {W} {H}" style="display:block">{pages()}</svg>', W, H, 2)).resize((1024, bh), Image.LANCZOS), (0, 0))
        R = {'pages': (0, 0, 1024, bh, W, H)}; x, y, rh = 2, bh + 4, 0
        for k, (w, h, html) in sorted(P.items(), key=lambda i: -i[1][1]):
            im = await shot(html, w, h, 2)
            if x + im.width + 2 > 1024: x, y, rh = 2, y + rh + 4, 0
            assert y + im.height <= 1022, k
            A.paste(im, (x, y)); R[k] = (x, y, im.width, im.height, w, h); x += im.width + 4; rh = max(rh, im.height)
        await b.close()
    A = bleed(A); tga(A, '../Textures/Page.tga'); A.save('/tmp/page.png')
    for k, v in sorted(R.items()): print(f'  {k} = {{ {", ".join(map(str, v))} }},')
asyncio.run(main())

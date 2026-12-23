# Draws Textures/Page.tga (the old map, your scrap of it and every pen mark) and prints the table for Skin.lua.
# Needs: pip install playwright pillow numpy, and Chrome. Run it from the art folder.
import asyncio, base64, io, math, random, struct, numpy as np
from PIL import Image
from playwright.async_api import async_playwright
W, H = 800, 560
RED, GREEN, INK = '#A3200F', '#2C5A2A', '#33200F'
FONT = base64.b64encode(open('../Fonts/PirataOne.ttf', 'rb').read()).decode()
r = random.Random(5)
DEFS = '''<defs>
<filter id="pen" x="-10%" y="-10%" width="120%" height="120%"><feTurbulence type="fractalNoise" baseFrequency=".05" numOctaves="2" seed="4"/><feDisplacementMap in="SourceGraphic" scale="2.4" xChannelSelector="R" yChannelSelector="G"/></filter>
<filter id="stain" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency=".009 .012" numOctaves="5" seed="31"/><feColorMatrix values="0 0 0 0 .36  0 0 0 0 .19  0 0 0 0 .05  0 0 0 1.5 -.6"/><feComposite in2="SourceGraphic" operator="in"/></filter>
<filter id="fib" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency=".09 .35" numOctaves="3" seed="8"/><feColorMatrix values="0 0 0 0 .3  0 0 0 0 .17  0 0 0 0 .05  0 0 0 .8 -.36"/><feComposite in2="SourceGraphic" operator="in"/></filter>
<filter id="spk" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency=".16" numOctaves="2" seed="2"/><feColorMatrix values="0 0 0 0 .22  0 0 0 0 .11  0 0 0 0 .03  0 0 0 6 -4.3"/><feComposite in2="SourceGraphic" operator="in"/></filter>
<filter id="sh" x="-10%" y="-10%" width="120%" height="125%"><feGaussianBlur stdDeviation="5"/></filter>
<filter id="b3"><feGaussianBlur stdDeviation="3"/></filter><filter id="b12"><feGaussianBlur stdDeviation="13"/></filter>
<filter id="worn"><feTurbulence type="fractalNoise" baseFrequency=".25" numOctaves="3" seed="9" result="n"/><feColorMatrix in="n" values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0 0 0 -5 3.9" result="m"/><feComposite in="SourceGraphic" in2="m" operator="in"/></filter>
<linearGradient id="blade" x1="0" x2="1"><stop offset="0" stop-color="#F0F3F4"/><stop offset=".48" stop-color="#C3CACE"/><stop offset=".52" stop-color="#7F898F"/><stop offset="1" stop-color="#5A646A"/></linearGradient>
<linearGradient id="brass" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#D9B25C"/><stop offset="1" stop-color="#7A5520"/></linearGradient>
</defs>'''
def sheet(x0, y0, x1, y1):  # an old sheet: wavy, nibbled edges with a few bites missing
    pts = []
    def side(ax, ay, bx, by, nx, ny):
        L = max(abs(bx - ax), abs(by - ay)); n = int(L / 5); ph = [r.uniform(0, 6.3) for _ in range(3)]
        bites = [(r.uniform(.12, .88), r.uniform(5, 9), r.uniform(6, 13) / L) for _ in range(3)]
        for i in range(n):
            t = i / n; d = 2.2 * math.sin(t * L / 37 + ph[0]) + 1.6 * math.sin(t * L / 15 + ph[1]) + r.uniform(-1.3, 1.3)
            for c, deep, wide in bites: d += deep * max(0, 1 - abs(t - c) / wide)
            d = max(d, -1.5) * min(1, min(t, 1 - t) * 14 + .2)
            pts.append((ax + (bx - ax) * t + nx * d, ay + (by - ay) * t + ny * d))
    side(x0, y0, x1, y0, 0, 1); side(x1, y0, x1, y1, -1, 0); side(x1, y1, x0, y1, 0, -1); side(x0, y1, x0, y0, 1, 0)
    return 'M' + ' '.join(f'{x:.1f} {y:.1f}' for x, y in pts) + 'z'
def paper(i, d, light, dark):
    return (f'<clipPath id="c{i}"><path d="{d}"/></clipPath><radialGradient id="p{i}" cx="50%" cy="46%" r="72%"><stop offset="0" stop-color="{light}"/><stop offset=".72" stop-color="{light}"/><stop offset="1" stop-color="{dark}"/></radialGradient>'
            f'<path d="{d}" fill="#000" opacity=".6" transform="translate(2 5)" filter="url(#sh)"/><path d="{d}" fill="url(#p{i})"/>'
            f'<path d="{d}" fill="#000" filter="url(#stain)" opacity=".55"/><path d="{d}" fill="#000" filter="url(#fib)" opacity=".7"/><path d="{d}" fill="#000" filter="url(#spk)" opacity=".5"/>'
            f'<g clip-path="url(#c{i})"><path d="{d}" fill="none" stroke="#6B3A12" stroke-width="26" filter="url(#b12)" opacity=".8"/><path d="{d}" fill="none" stroke="#3A1B07" stroke-width="7" filter="url(#b3)" opacity=".85"/></g><path d="{d}" fill="none" stroke="#2A1305" stroke-width="1.6" stroke-linejoin="round"/>')
def crease(x0, y0, x1, y1):
    dx, dy = (1.2, 0) if x0 == x1 else (0, 1.2)
    return f'<path d="M{x0} {y0}L{x1} {y1}" stroke="#5A3412" stroke-width="1.3" opacity=".38"/><path d="M{x0+dx} {y0+dy}L{x1+dx} {y1+dy}" stroke="#FFF0C8" stroke-width="1.3" opacity=".45"/>'
def compass(x, y, k):
    s = f'<g transform="translate({x} {y}) scale({k})" fill="none" stroke="#4A2A10" stroke-width="1.4"><circle r="40"/><circle r="36" stroke-width=".8"/><circle r="15" stroke-width=".8"/>'
    for a in range(0, 360, 45):
        L = 52 if a % 90 == 0 else 32
        s += f'<g transform="rotate({a})"><path d="M0 {-L}L6 -8 0 0z" fill="#4A2A10"/><path d="M0 {-L}L-6 -8 0 0z" fill="#E8CE9A"/></g>'
    return s + '<path d="M-5 -58v-12l10 12v-12" stroke-width="2.4"/></g>'
def hills(pts):
    return ''.join(f'<path d="M{x-11} {y+9}l11 -18 12 18M{x} {y-9}l3 8 -3 6 4 5" fill="none" stroke="#4A2A10" stroke-width="1.5" stroke-linejoin="round"/>' for x, y in pts)
def trees(pts):
    return ''.join(f'<path d="M{x} {y+7}v-5M{x-5} {y+2}a5.500 6.500 0 1 1 10 0z" fill="none" stroke="#4A2A10" stroke-width="1.4"/>' for x, y in pts)
def waves(pts):
    return ''.join(f'<path d="M{x} {y}q5 -6 10 0t10 0 10 0" fill="none" stroke="#4A2A10" stroke-width="1.4"/>' for x, y in pts)
CROSS = 'M-10 -9L10 10M10 -10L-10 9'
def pages():
    s = DEFS + paper(1, sheet(312, 8, 794, 552), '#E4CA97', '#B98A4C')
    s += '<g clip-path="url(#c1)">' + crease(474, 0, 474, 560) + crease(634, 0, 634, 560) + crease(312, 190, 800, 190) + crease(312, 372, 800, 372)
    # faded drawing: a coast, its hills and woods, and the sea
    coast = 'M640 100c22 14 8 34 30 44s46 0 52 24 -22 30 -14 52 40 20 38 48 -34 26 -36 52 22 34 10 58 -48 18 -58 44 14 34 -4 52'
    s += f'<g opacity=".25" filter="url(#pen)"><path d="{coast}" fill="none" stroke="#4A2A10" stroke-width="2.2"/><path d="{coast}" fill="none" stroke="#4A2A10" stroke-width="1" transform="translate(7 2)"/><path d="{coast}" fill="none" stroke="#4A2A10" stroke-width=".7" transform="translate(13 4)"/>'
    s += hills([(596, 150), (622, 162), (606, 178), (680, 232), (700, 246), (650, 318), (672, 330)]) + trees([(560, 232), (574, 240), (588, 230), (640, 262), (610, 392), (626, 402), (640, 390)])
    s += waves([(740, 128), (752, 196), (748, 316), (736, 352)]) + '</g><g opacity=".34" filter="url(#pen)">' + compass(716, 414, .82) + '</g></g>'
    # the trail: past every player to the X
    s += '<path d="M357 104c-9 16 9 26 0 40s9 24 0 38 -9 22 0 36 9 24 0 36 -5 14 -1 22" fill="none" stroke="#6E2A12" stroke-width="2.6" stroke-dasharray="5 6" stroke-linecap="round" opacity=".85"/>'
    s += f'<path d="{CROSS}" transform="translate(357 296)" fill="none" stroke="#A3200F" stroke-width="5" stroke-linecap="round" filter="url(#pen)"/>'
    s += '<path d="M380 60c44 -7 96 5 158 -3" fill="none" stroke="#4A2A10" stroke-width="2" stroke-linecap="round" filter="url(#pen)"/><path d="M456 93q75 -2 150 0t150 0" fill="none" stroke="#4A2A10" stroke-width="1.5" opacity=".8"/>'
    # your scrap of the map, held down by a dagger
    s += '<g transform="rotate(-.7 170 264)">' + paper(2, sheet(6, 44, 338, 488), '#EAD4A6', '#C2965A') + '<g clip-path="url(#c2)">' + crease(172, 40, 172, 490) + crease(0, 262, 340, 262) + '</g></g>'
    s += '<path d="M34 87c50 -6 78 4 120 -2" fill="none" stroke="#4A2A10" stroke-width="1.8" stroke-linecap="round" filter="url(#pen)"/>'
    s += '<path d="M306 100l8 -6 5 7z" fill="#2A1305" opacity=".8"/><g transform="translate(311 98) rotate(24)"><path d="M4 2L10 -52l9 3L8 6z" fill="#000" opacity=".3" filter="url(#b3)"/><path d="M0 0L-6.500 -20V-52H6.500V-20z" fill="url(#blade)" stroke="#23292D" stroke-width="1.6" stroke-linejoin="round"/><path d="M-17 -59q17 6 34 0l1 7q-18 5 -36 0z" fill="url(#brass)" stroke="#2A1807" stroke-width="1.6"/><path d="M-4.500 -58V-84H4.500V-58z" fill="#5A2A16" stroke="#1E0D05" stroke-width="1.6"/><path d="M-4.500 -78l9 4M-4.500 -71l9 4M-4.500 -64l9 4" stroke="#B98A4C" stroke-width="1.5"/><circle cy="-88" r="6" fill="url(#brass)" stroke="#2A1807" stroke-width="1.6"/></g>'
    return s
svg = lambda w, h, b: f'<svg width="{w}" height="{h}" viewBox="0 0 {w} {h}" style="display:block">{DEFS}{b}</svg>'
pen = lambda d, c, w: f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round" filter="url(#pen)"/>'
P = {}
def slab(fill, edge): return svg(100, 48, f'<path d="M6 6C30 3 70 6 95 5C93 18 96 30 95 43C70 45 30 42 5 44C7 30 4 18 6 6z" fill="{fill}" stroke="{edge}" stroke-width="2" stroke-linejoin="round" filter="url(#pen)"/>')
P['ink'] = (100, 48, slab('#4B2B14', '#1F0F05'))
P['plain'] = (100, 48, slab('#EBD6A8', '#4A2A10'))
P['off'] = (100, 48, svg(100, 48, '<path d="M6 5L95 4L96 43L4 44z" fill="none" stroke="#5E4327" stroke-width="1.8" stroke-dasharray="5 4" filter="url(#pen)"/>'))
P['loop'] = (120, 48, svg(120, 48, pen('M98 9C70 2 22 3 9 17c-10 13 10 25 50 26 36 1 56 -9 54 -22C111 9 84 5 52 7', RED, 2.6)))
box = pen('M5 6L25 5L26 25L5 26z', INK, 2)
P['box'] = (30, 30, svg(30, 30, box))
P['tick'] = (30, 30, svg(30, 30, box + pen('M8 8L23 23M23 7L8 24', RED, 3.8)))
spot = lambda fill, edge: f'<circle cx="15" cy="15" r="11.5" fill="{fill}" stroke="{edge}" stroke-width="2.2"/>'
P['yes'] = (30, 30, svg(30, 30, f'<g filter="url(#pen)">{spot("#F0DDB0", INK)}</g>' + pen('M9 15.500l4.500 5.500L22 9', GREEN, 3.8)))
P['dots'] = (30, 30, svg(30, 30, f'<g filter="url(#pen)">{spot("#DDBF88", "#7A5A35")}</g>' + ''.join(f'<circle cx="{x}" cy="15" r="1.7" fill="#7A5A35"/>' for x in (9.5, 15, 20.5))))
P['x'] = (30, 30, svg(30, 30, pen('M6 6L24 25M25 5L6 25', INK, 3.2)))
# a ribbon like the ones that carry names on old maps
def ribbon(a, c, d): return svg(170, 60, f'<g transform="rotate(-3 85 30)"><g stroke="#2A1305" stroke-width="1.8" stroke-linejoin="round" filter="url(#pen)"><path d="M24 18L4 22l8 13-8 14 28-3z M146 18l20 4-8 13 8 14-28-3z" fill="{d}"/><path d="M20 12q65 -9 130 0v32q-65 -9 -130 0z" fill="{c}"/></g><path d="M24 16q61 -8 122 0M24 39q61 -8 122 0" fill="none" stroke="#F2DFB2" stroke-width="1" opacity=".6"/><text x="85" y="34" text-anchor="middle" font-family="K" font-size="25" fill="#F7E8C2">{a}</text></g>')
P['st_ok'] = (170, 60, ribbon('All agreed', '#3C6B35', '#254A22'))
P['st_clash'] = (170, 60, ribbon('Talk first', '#9A2A18', '#651709'))
# minimap button: a scrap of treasure map with a trail to the X, in a round gold frame
SCRAP = 'M9 13l8 2 7 -4 9 3 9 -4 6 4 8 -2 -1 9 3 8 -4 8 2 9 -3 7 -9 -2 -7 4 -8 -3 -9 3 -6 -4 -7 1 2 -9 -4 -8 4 -8z'
P['mini'] = (64, 64, svg(64, 64, f'''<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFE9A8"/><stop offset=".4" stop-color="#C9953C"/><stop offset=".75" stop-color="#7C5118"/><stop offset="1" stop-color="#E0B45C"/></linearGradient><radialGradient id="bg"><stop offset="0" stop-color="#2F6673"/><stop offset="1" stop-color="#0B2129"/></radialGradient><clipPath id="in"><circle cx="32" cy="32" r="26.500"/></clipPath></defs>
<circle cx="32" cy="32" r="31" fill="#140A04"/><circle cx="32" cy="32" r="28" fill="url(#bg)"/>
<g clip-path="url(#in)"><g transform="translate(32 32) rotate(-7) scale(.86) translate(-32.500 -33.500)"><path d="{SCRAP}" fill="#000" opacity=".5" transform="translate(1.500 3)"/><path d="{SCRAP}" fill="#EACD93" stroke="#231005" stroke-width="3" stroke-linejoin="round"/>
<path d="M17 44c3 -9 9 -2 12 -9s-3 -11 5 -13" fill="none" stroke="#4B2B14" stroke-width="4.200" stroke-dasharray="4.500 5.500" stroke-linecap="round"/><path d="M37 23l12 14M49 22l-12 15" stroke="#FBEBC2" stroke-width="9.500" stroke-linecap="round"/><path d="M37 23l12 14M49 22l-12 15" stroke="#B01E10" stroke-width="6" stroke-linecap="round"/></g></g>
<circle cx="32" cy="32" r="28" fill="none" stroke="url(#g)" stroke-width="4.500"/>'''))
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

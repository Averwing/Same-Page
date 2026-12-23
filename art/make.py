# Draws Textures/Journal.tga (the window and every button and icon) and prints the table for Skin.lua.
# Needs: pip install playwright pillow numpy, and Chrome. Run it from the art folder.
import asyncio, io, struct, numpy as np
from PIL import Image
from playwright.async_api import async_playwright
W, H = 820, 560
DEFS = '''<defs>
<linearGradient id="gold" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFE9A8"/><stop offset=".35" stop-color="#C9953C"/><stop offset=".65" stop-color="#7C5118"/><stop offset="1" stop-color="#E0B45C"/></linearGradient>
<radialGradient id="paper" cx="50%" cy="45%" r="78%"><stop offset="0" stop-color="#F0E2BC"/><stop offset=".7" stop-color="#DFC896"/><stop offset="1" stop-color="#AC8850"/></radialGradient>
<linearGradient id="fold" x1="0" x2="1" y1="0" y2="0"><stop offset="0" stop-color="#2B1707" stop-opacity="0"/><stop offset=".5" stop-color="#2B1707" stop-opacity=".72"/><stop offset="1" stop-color="#2B1707" stop-opacity="0"/></linearGradient>
<linearGradient id="plate" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2F6A4C"/><stop offset="1" stop-color="#12301F"/></linearGradient>
<linearGradient id="rib" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#7A1610"/><stop offset=".5" stop-color="#B82C20"/><stop offset="1" stop-color="#6A110C"/></linearGradient>
<filter id="grain" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency=".03 .045" numOctaves="4" seed="21"/><feColorMatrix values="0 0 0 0 .25  0 0 0 0 .14  0 0 0 0 .04  0 0 0 .6 -.26"/><feComposite in2="SourceGraphic" operator="in"/></filter>
<filter id="hide" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency=".11" numOctaves="3" seed="12"/><feColorMatrix values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0 0 0 1.3 -.5"/><feComposite in2="SourceGraphic" operator="in"/></filter>
</defs>'''
def corner(x, y, fx, fy):
    return f'<g transform="translate({x} {y}) scale({fx} {fy})"><path d="M-6 -6H62l-10 12H28c-12 0-22 10-22 22v24L-6 62z" fill="url(#gold)" stroke="#1A0F06" stroke-width="2"/><path d="M3 3h44M3 3v44" stroke="#5B3A10" stroke-width="1.5" opacity=".7"/><circle cx="11" cy="11" r="4.2" fill="#2F6A4C" stroke="#3A230B" stroke-width="1.5"/><circle cx="9.8" cy="9.8" r="1.5" fill="#BFF0D2"/></g>'
def journal():
    s = DEFS + f'<rect x="8" y="20" width="{W-16}" height="{H-26}" rx="14" fill="#07100B"/>'
    s += f'<rect x="11" y="23" width="{W-22}" height="{H-32}" rx="12" fill="#2A5A41"/><rect x="11" y="23" width="{W-22}" height="{H-32}" rx="12" fill="#000" filter="url(#hide)"/>'
    s += f'<rect x="17" y="29" width="{W-34}" height="{H-44}" rx="8" fill="none" stroke="#D9AF5E" stroke-width="1.6" stroke-dasharray="6 4" opacity=".85"/>'
    # page edges, then the two pages
    p = '<path d="M30 42q88 -11 184 -9 134 2 195 13 61 -11 195 -13 98 -2 186 9V530q-88 -8 -186 -7 -134 1 -195 11 -61 -10 -195 -11 -96 -1 -184 7z"'
    for i, col in ((3, '#8B6A38'), (2, '#C5A768'), (1, '#9A7A44')):
        s += f'<g transform="translate(410 {286 + i * 1.6}) scale({1 + i * .0042} 1) translate(-410 -286)">' + p + f' fill="{col}" stroke="#4A3010" stroke-width=".8"/></g>'
    s += p + ' fill="url(#paper)" stroke="#5A3A18" stroke-width="1.5"/>' + p + ' fill="#000" filter="url(#grain)"/>'
    s += f'<rect x="374" y="44" width="72" height="489" fill="url(#fold)"/>'
    s += '<path d="M35 50h357v472H35z M428 50h357v472H428z" fill="none" stroke="#7A5426" stroke-width="1" opacity=".55"/>'
    for x in (214, 606):
        s += f'<path d="M{x-158} 92h316" stroke="#6B4520" stroke-width="1.5"/><path d="M{x} 85.500l6.500 6.500-6.500 6.500-6.500-6.500z" fill="#8E1B13" stroke="#3E2510" stroke-width="1.2"/>'
    s += '<path d="M402 500h16v56l-8 -8 -8 8z" fill="url(#rib)" stroke="#3A0906" stroke-width="1.2"/>'
    s += corner(14, 26, 1, 1) + corner(W-14, 26, -1, 1) + corner(14, H-12, 1, -1) + corner(W-14, H-12, -1, -1)
    s += '<path d="M282 3h256l20 20-20 20H282l-20-20z" fill="url(#plate)" stroke="#0D1A12" stroke-width="6" stroke-linejoin="round"/><path d="M282 3h256l20 20-20 20H282l-20-20z" fill="url(#plate)" stroke="url(#gold)" stroke-width="3.5" stroke-linejoin="round"/><path d="M286 9h248l14 14-14 14H286l-14-14z" fill="none" stroke="#D9AF5E" stroke-width="1" opacity=".8"/>'
    return s
svg = lambda w, h, b: f'<svg width="{w}" height="{h}" viewBox="0 0 {w} {h}" style="display:block">{b}</svg>'
pad = lambda w, h, p, st: f'<div style="width:{w}px;height:{h}px;box-sizing:border-box;padding:{p}px"><div style="width:100%;height:100%;box-sizing:border-box;{st}"></div></div>'
P = {}
def btn(a, b, c): return pad(100, 48, 2, f'border:2px solid #C79A45;border-radius:6px;background:linear-gradient({a},{b});box-shadow:inset 0 1px 0 {c},0 0 0 2px #1A0C06')
P['btn'] = (100, 48, btn('#A3241B', '#5E0E0A', '#E0705F'))
P['green'] = (100, 48, btn('#2F7A54', '#123A25', '#7FCFA2'))
P['lite'] = (100, 48, pad(100, 48, 0, 'border:2px solid #7A5426;border-radius:6px;background:#E3CB95'))
P['lite_on'] = (100, 48, pad(100, 48, 0, 'border:3px solid #1F6B45;border-radius:6px;background:#FBF1D2'))
P['input'] = (60, 44, pad(60, 44, 0, 'border:2px solid #7A5426;border-radius:5px;background:#F9EECB'))
box = '<rect x="3" y="3" width="24" height="24" rx="4" fill="#F9EECB" stroke="#7A5426" stroke-width="2.6"/>'
P['check_off'] = (30, 30, svg(30, 30, box))
P['check_on'] = (30, 30, svg(30, 30, box + '<path d="M8 15.500l5 6L24 6" fill="none" stroke="#1F6B45" stroke-width="4.4" stroke-linecap="round" stroke-linejoin="round"/>'))
def seal(a, b, g): return svg(30, 30, f'<defs><radialGradient id="s" cx="40%" cy="35%"><stop offset="0" stop-color="{a}"/><stop offset="1" stop-color="{b}"/></radialGradient></defs><circle cx="15" cy="15" r="12.5" fill="url(#s)" stroke="#3A230B" stroke-width="2"/>{g}')
ln = lambda d, w=3.2: f'<path d="{d}" fill="none" stroke="#FFF6DA" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>'
P['ok'] = (30, 30, seal('#4FAE78', '#1A5636', ln('M9 15.500l4.500 4.500L21.500 10.500')))
P['wait'] = (30, 30, seal('#C9A35A', '#7A5426', '<path d="M10 8h10M10 22h10M11 8c0 5 8 9 8 14M19 8c0 5-8 9-8 14" fill="none" stroke="#FFF6DA" stroke-width="2.2" stroke-linecap="round"/>'))
P['clash'] = (30, 30, seal('#D4503F', '#7A1610', ln('M15 8.500v8') + '<circle cx="15" cy="21" r="2" fill="#FFF6DA"/>'))
# minimap button: a page with a tick on it, in a gold ring
P['mini'] = (64, 64, svg(64, 64, '''<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFE9A8"/><stop offset=".4" stop-color="#C9953C"/><stop offset=".75" stop-color="#7C5118"/><stop offset="1" stop-color="#E0B45C"/></linearGradient><radialGradient id="b"><stop offset="0" stop-color="#3F9468"/><stop offset="1" stop-color="#0C2417"/></radialGradient></defs>
<circle cx="32" cy="32" r="31" fill="#0D0804"/><circle cx="32" cy="32" r="28" fill="url(#b)" stroke="url(#g)" stroke-width="4.5"/>
<g transform="rotate(-7 32 32)"><path d="M18.500 13.500h21l8 8V50h-29z" fill="#F6E7BF" stroke="#1A0C06" stroke-width="2.4" stroke-linejoin="round"/><path d="M39.500 13.500v8h8z" fill="#C9A867" stroke="#1A0C06" stroke-width="2" stroke-linejoin="round"/><path d="M23.500 20.500h11M23.500 26h9" stroke="#8A6A3A" stroke-width="2.4" stroke-linecap="round"/></g>
<path d="M22.500 36.500l8 8.500L48.500 25" fill="none" stroke="#1A0C06" stroke-width="10" stroke-linecap="round" stroke-linejoin="round"/><path d="M22.500 36.500l8 8.500L48.500 25" fill="none" stroke="#FFD23F" stroke-width="5.4" stroke-linecap="round" stroke-linejoin="round"/>'''))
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
            await pg.set_content('<!doctype html><style>body{margin:0;background:transparent}</style>' + html)
            d = await pg.screenshot(omit_background=True); await pg.close()
            return Image.open(io.BytesIO(d)).convert('RGBA')
        A = Image.new('RGBA', (1024, 1024)); bh = round(H * 1024 / W)
        A.paste((await shot(svg(W, H, journal()), W, H, 2)).resize((1024, bh), Image.LANCZOS), (0, 0))
        R = {'Book': (0, 0, 1024, bh, W, H)}; x, y, rh = 2, bh + 4, 0
        for k, (w, h, html) in sorted(P.items(), key=lambda i: -i[1][1]):
            im = await shot(html, w, h, 2)
            if x + im.width + 2 > 1024: x, y, rh = 2, y + rh + 4, 0
            assert y + im.height <= 1022, k
            A.paste(im, (x, y)); R[k] = (x, y, im.width, im.height, w, h); x += im.width + 4; rh = max(rh, im.height)
        await b.close()
    A = bleed(A); tga(A, '../Textures/Journal.tga'); A.save('/tmp/journal.png')
    for k, v in sorted(R.items()): print(f'  {k} = {{ {", ".join(map(str, v))} }},')
asyncio.run(main())

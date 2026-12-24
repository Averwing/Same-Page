# Draws the Halftime card and its hourglass into Textures/Halftime.tga (1024 x 512, twice its size on screen).
# Run it from the art folder, like mascots.py.
import asyncio, io, re
src = open('mascots.py').read(); exec(src[:src.index('async def main')])
import beasts as b
def glass():  # an hourglass that needs a rest too
    w = '#8A5A2B'
    return (b.B('M58 34h84c2 34 -20 50 -34 64c14 14 36 32 34 66H58c-2 -34 20 -52 34 -66C78 84 56 68 58 34z', '#D6E6DF') + b.F('M74 68c18 -6 34 -4 52 0c-6 12 -16 20 -23 28h-6c-7 -8 -17 -16 -23 -28z', '#E3B04A', 3) + b.L('M100 96v44', 4, '#E3B04A')
        + b.F('M66 160c2 -12 18 -22 34 -26c16 4 32 14 34 26z', '#E3B04A', 3) + b.B('M44 14h112v22H44z', w) + b.B('M44 162h112v24H44z', w) + b.L('M54 36v126M146 36v126', 11) + b.L('M54 36v126M146 36v126', 4.5, '#B98A4C')
        + b.shut(86, 54, 6) + b.shut(114, 54, 6) + b.L('M95 63q5 4 10 0', 3.5) + b.blush(76, 62, 5) + b.blush(124, 62, 5) + b.L('M164 40h14l-14 16h14M180 14h11l-11 13h11', 4.5))
async def go():
    async with async_playwright() as p:
        br = await p.chromium.launch(channel='chrome')
        async def shot(w, h, box, body, k):
            pg = await br.new_page(viewport={'width': w, 'height': h}, device_scale_factor=k)
            await pg.set_content(f'<style>body{{margin:0;background:transparent}}</style><svg width="{w}" height="{h}" viewBox="{box}" style="display:block">{DEFS}{body}</svg>')
            d = await pg.screenshot(omit_background=True); await pg.close(); return Image.open(io.BytesIO(d)).convert('RGBA')
        A = Image.new('RGBA', (1024, 512))
        fold = '<g clip-path="url(#c)" fill="none"><path d="M113 0V216M227 0V216M0 100H340" stroke="#8A5A2B" stroke-width="1" opacity=".35"/><path d="M114.200 0V216M228.200 0V216M0 101.200H340" stroke="#FFF3CF" stroke-width="1" opacity=".6"/></g>'
        A.paste(await shot(340, 216, '0 0 340 216', scrap(340, 216) + fold, 2), (0, 0))
        g = await shot(228, 270, '-14 -27 228 270', f'<g filter="url(#paper)">{glass()}</g>', 2)
        A.paste(g.convert('RGBa').resize((152, 180), Image.LANCZOS).convert('RGBA'), (700, 0))
        tga(bleed(A), '../Textures/Halftime.tga'); A.save('/tmp/half.png')
asyncio.run(go())

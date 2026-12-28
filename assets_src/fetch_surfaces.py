"""Photographed surfaces (Poly Haven, CC0) turned into our own inked and painted picture sets, plus the free fonts for the signs.
Everything is rebuilt from nothing; downloads are cached in /tmp/ext. Same names and channels as make_textures.py:
  <set>_a.png = colour + ink amount;  <set>_n.png = slope x, slope y, roughness, height.
The pictures are stored upside down, because the shader reads them with the vertical axis pointing up.
Usage: fetch_surfaces.py [set ...]   (nothing = all, 'fonts' = only the fonts)"""
import os, sys, json, io, tarfile, urllib.request
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as gf, uniform_filter as uf
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, '..', 'game', 'assets', 'tex'); CACHE = '/tmp/ext/surfaces'; FONTS = '/tmp/ext/fonts'
N = 2048; F = np.float32; Image.MAX_IMAGE_PIXELS = 1 << 28
sm = lambda a, b, x: (lambda t: t*t*(3-2*t))(np.clip((x-a)/(b-a), 0, 1))
def get(url, path):
    if not os.path.exists(path):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent': 'game-build/1.0'}), timeout=90) as r: b = r.read()
        with open(path+'.part', 'wb') as f: f.write(b)
        os.replace(path+'.part', path)
    return path
def haven(i):
    """Colour (linear), slopes to the right and downward, roughness, height (0..1), corner shade; all N x N, picture the right way up."""
    j = json.load(open(get(f'https://api.polyhaven.com/files/{i}', f'{CACHE}/{i}/files.json')))
    def pic(names, mode):
        k = next((x for n in names for x in j if x.lower() == n), None)
        if k is None: return None
        r = j[k]['2k']; e = r.get('jpg') or r.get('png'); p = get(e['url'], f'{CACHE}/{i}/{os.path.basename(e["url"])}'); im = Image.open(p)
        if mode == 'L' and im.mode.startswith('I'): a = np.asarray(im, F)/65535; return a if a.shape == (N, N) else np.asarray(Image.fromarray(a).resize((N, N)), F)
        im = im.convert(mode); im = im if im.size == (N, N) else im.resize((N, N), Image.LANCZOS); return np.asarray(im, F)/255
    c = pic(['diffuse', 'diff', 'col_01', 'col_1', 'col1', 'coast_sand_rocks_02_diff'], 'RGB'); n = pic(['nor_gl'], 'RGB'); r = pic(['rough'], 'L'); h = pic(['displacement'], 'L'); ao = pic(['ao'], 'L')
    n = n*2-1; z = np.maximum(n[..., 2], .25); lo, hi = np.percentile(h[::8, ::8], [.5, 99.5]); h = np.clip((h-lo)/max(hi-lo, 1e-4), 0, 1)
    return dict(c=np.where(c <= .04045, c/12.92, ((c+.055)/1.055)**2.4).astype(F), sx=(-n[..., 0]/z).astype(F), sy=(n[..., 1]/z).astype(F), r=r, h=h, ao=ao if ao is not None else np.ones((N, N), F))
def mixed(a, b, m): return {k: a[k]+(b[k]-a[k])*(m[..., None] if k == 'c' else m) for k in a}
def brushed(c, r=3):
    """Kuwahara: every point takes the calmest of four neighbourhoods. Flat dabs of paint with hard borders."""
    g = c.mean(-1); s = 2*r+1; best = np.full(g.shape, 9., F); out = c.copy(); m = np.dstack([uf(c[..., k], s, mode='wrap') for k in range(3)]); g1 = uf(g, s, mode='wrap'); v = uf(g*g, s, mode='wrap')-g1*g1
    for dy in (-r, r):
        for dx in (-r, r):
            q = np.roll(v, (dy, dx), (0, 1)); k = q < best; best[k] = q[k]; out[k] = np.roll(m, (dy, dx), (0, 1))[k]
    return out
def save(name, d, key=.40, sat=1., contrast=1.15, relief=1., ink=1., paint=.6, flat=.35, tint=None, rmul=1.):
    """key: mean brightness (the tint in mats.gd is laid over it). flat: how much of the large light and dark spots goes, so the repeat does not show."""
    c = d['c']; L = c@np.array([.2126, .7152, .0722], F); c = L[..., None]+(c-L[..., None])*sat
    big = gf(L, 150, mode='wrap'); c = c*((L.mean()/np.maximum(big, 1e-3))**flat)[..., None]; L = np.maximum(c.mean(-1), 1e-4); k = L.mean()
    c = c*(np.clip(L/k, .02, 4)**(contrast-1))[..., None]; c = np.clip(c*(key/c.mean()), 0, 1)
    if tint is not None: c = c*np.array(tint, F)
    s = c**(1/2.2); p = brushed(brushed(s, 2), 4); fine = s-gf(s, (1.2, 1.2, 0), mode='wrap'); s = s+(p-s)*paint+fine*.7
    L = s.mean(-1); h = d['h']; hs = h.std()+1e-3
    deep = np.clip((gf(h, 14, mode='wrap')-h)/hs, 0, 3); crack = np.clip((gf(L, 3.5, mode='wrap')-L)*7, 0, 1); ao = 1-d['ao']; ao = ao/max(np.percentile(ao[::8, ::8], 99.5), .08)
    steep = np.hypot(d['sx'], d['sy']); i = np.clip(sm(.55, 1.5, deep)*.8+sm(.45, 1., ao)*.45+sm(.30, .85, crack)*.8*sm(.0, .5, deep+ao+steep*.8), 0, 1)*ink
    i = np.clip(i, 0, 1)
    sx, sy = d['sx']*relief, d['sy']*relief
    A = np.dstack([s, i]); B = np.dstack([.5-sx*.25, .5+sy*.25, np.clip(d['r']*rmul, 0, 1), h]); A = A[::-1]; B = B[::-1].copy(); B[..., 1] = 1-B[..., 1]
    os.makedirs(OUT, exist_ok=True)
    for q, e in ((A, 'a'), (B, 'n')): Image.fromarray((np.clip(q, 0, 1)*255+.5).astype('u1')).save(f'{OUT}/{name}_{e}.png', compress_level=3)
    print(name, 'ink %.2f  slope %.2f  rough %.2f' % (i.mean(), steep.mean(), d['r'].mean()), flush=True)
def blots(seed, size, lo, hi):
    r = np.random.default_rng(seed); a = sum(gf(r.standard_normal((N//4, N//4)).astype(F), size/4/2**k, mode='wrap')*size/2**k*.6**k for k in range(5)); a = np.repeat(np.repeat(a, 4, 0), 4, 1); a = gf(a, 2, mode='wrap'); a = (a-a.mean())/a.std(); return sm(lo, hi, a)
def tile2(d):
    """The same picture four times in one, half as big: room for one large story per tile."""
    return {k: np.tile(np.asarray(gf(v, (.7, .7, 0) if v.ndim == 3 else .7, mode='wrap'))[::2, ::2], (2, 2, 1) if v.ndim == 3 else (2, 2)) for k, v in d.items()}
# ---- the sets; the real size in metres is in mats.gd SET
def s_brick(): save('brick', haven('red_bricks_04'), .36, .62, 1.05, 1.25, 1., flat=.2)
def s_brick_b(): save('brick_b', haven('worn_brick_wall'), .32, .6, 1.3, 1.4, 1.2, flat=.5)
def s_brick_c(): save('brick_c', haven('medieval_red_brick'), .38, .8, 1.25, 1.2, 1., flat=.5)
def s_plaster():
    a = tile2(haven('worn_mossy_plasterwall')); b = tile2(haven('damaged_plaster')); g = a['c'].mean(-1, keepdims=True); a['c'] = g+(a['c']-g)*.35
    b['c'] = b['c']*(a['c'].mean()/b['c'].mean()); save('plaster', mixed(a, b, blots(5, 170, .35, .55)), .44, .75, 1.15, 1.2, 1., flat=.15)
def s_stone(): save('stone', haven('rough_plasterbrick_05'), .38, .4, 1.5, 1.4, .9, paint=.5)
def s_wood(): save('wood', haven('distressed_painted_planks'), .44, .9, 1.2, 1.3, 1.2, flat=.5)
def s_panel(): save('panel', haven('blue_metal_plate'), .42, .12, 1.9, 2., 1.2, paint=.4, flat=.1)
def s_metal():
    a = haven('green_metal_rust'); b = haven('rusty_metal_sheet'); g = a['c'].mean(-1, keepdims=True); a['c'] = g+(a['c']-g)*.12; b['c'] = b['c']*(a['c'].mean()*.75/b['c'].mean())
    save('metal', mixed(a, b, blots(8, 60, .55, 1.0)*.85), .44, .95, 1.6, 1.4, 1., paint=.45, flat=.3, rmul=.9)
def s_shutter(): save('shutter', haven('rusty_metal_shutter'), .42, .75, 1.35, 1.3, 1., flat=.3)
def s_sett(): save('sett', haven('cobblestone_floor_03'), .32, .45, 1.5, 1.5, 1.7, flat=.6)
def s_slab():
    # laid flagstones, with the stains and pits of an old rendered wall over them, and every stone its own shade
    a = haven('concrete_pavement'); b = haven('rough_plaster_brick_04'); m = b['c'].mean(-1, keepdims=True); a['c'] = a['c']*np.clip(m/np.maximum(gf(m, (200, 200, 0), mode='wrap'), .01), .25, 2.2)**1.1
    joint = np.clip((gf(a['h'], 9, mode='wrap')-a['h'])*6, 0, 1); a['c'] = a['c']*(1-.8*joint)[..., None]; a['h'] = np.clip(a['h']*.75+b['h']*.25-joint*.3, 0, 1); a['sx'] = a['sx']*1.5+b['sx']*.6; a['sy'] = a['sy']*1.5+b['sy']*.6
    save('slab', a, .32, .4, 1.25, 1.2, 1.8, paint=.5, flat=.2)
FONT = {'PAWN': 'alfa-slab-one', 'FISH': 'league-gothic', 'TEA ROOM': 'limelight', 'BAIT & ROPE': 'staatliches', 'TAILOR': 'playfair-display-sc', 'NOODLES': 'lilita-one', 'RADIO': 'righteous', 'CHEMIST': 'abril-fatface', 'LOANS': 'bowlby-one-sc', 'OILSKINS': 'stardos-stencil', 'NOONDAY': 'oswald'}
MORE = ['rubik-wet-paint', 'permanent-marker', 'special-elite']
def font(pkg):
    """A free font (OFL; permanent-marker and special-elite are Apache 2.0) out of its fontsource npm package, as .woff2."""
    p = f'{FONTS}/{pkg}.woff2'
    if not os.path.exists(p):
        d = json.load(open(get(f'https://registry.npmjs.org/@fontsource/{pkg}/latest', f'{FONTS}/{pkg}.json'))); t = tarfile.open(get(d['dist']['tarball'], f'{FONTS}/{pkg}.tgz'))
        n = sorted(x for x in t.getnames() if x.endswith('normal.woff2') and '-latin-' in x and 'ext' not in x); b = next((x for w in ('900', '700', '400') for x in n if f'-{w}-' in x), n[0]); open(p, 'wb').write(t.extractfile(b).read())
    return p
# ---- posters, stencils, chalk and paint on the walls: our own texts, one picture for all of them
# name: (x, y, w, h in the 2048 picture, width in metres)
ATLAS = {'nodark': (0,0,420,600,.62), 'zenith': (430,0,420,600,.62), 'window': (860,0,420,600,.62), 'notice': (1290,0,360,500,.42), 'missing': (1660,0,360,480,.36), 'dance': (0,610,360,520,.52), 'stout': (370,610,480,330,.95), 'sleep': (860,610,1180,230,2.6), 'night': (860,850,1180,240,2.8), 'quiet': (370,950,480,170,1.1),
    'property': (1290,510,360,90,.8), 'live': (1660,490,360,110,.7), 'candles': (0,1140,1280,520,5.6), 'patch': (1290,1100,360,360,1.5), 'patch2': (1660,1100,380,300,1.9), 'run': (1290,1470,200,380,.7), 'run2': (1500,1470,240,380,.9), 'soot': (1750,1410,290,440,1.5), 'climbed': (0,1670,1000,170,2.2),
    'sub_pawn': (0,1850,1000,60,1.9), 'sub_fish': (0,1910,1000,60,1.9), 'sub_tea': (0,1970,1000,60,1.9), 'sub_noodles': (1010,1850,1000,60,1.9), 'sub_chem': (1010,1910,1000,60,1.9), 'sub_radio': (1010,1970,1000,60,1.9)}
def decals():
    from PIL import ImageDraw, ImageFont
    r = np.random.default_rng(3); W = np.zeros((N, N, 4), F); big = blots(21, 60, -1.2, 1.2); fine = blots(22, 9, -.6, 1.); grit = blots(23, 4, -1., 1.6); run = gf(r.standard_normal((N, N)).astype(F), (60, 2.5), mode='wrap'); run = sm(-.4, 1.6, run/run.std())
    ft = lambda n, z: ImageFont.truetype(font(n), z)
    def fit(d, t, n, w, zmax, y, fill, x=None, W0=0):
        z = zmax
        while z > 8 and d.textlength(t, ft(n, z)) > w: z -= 2
        f = ft(n, z); b = d.textbbox((0, 0), t, f); d.text(((W0-(b[2]-b[0]))/2-b[0] if x is None else x, y-b[1]), t, fill=fill, font=f); return y+b[3]-b[1]
    def put(n, im, a):
        x, y, w, h, _ = ATLAS[n]; W[y:y+h, x:x+w, :3] = np.asarray(im.convert('RGB'), F)/255; W[y:y+h, x:x+w, 3] = a
    def paper(n, bg, draw, torn=1.):
        x, y, w, h, _ = ATLAS[n]; im = Image.new('RGB', (w, h), bg); draw(ImageDraw.Draw(im), w, h); c = np.asarray(im, F)/255; b, f, g = big[y:y+h, x:x+w], fine[y:y+h, x:x+w], grit[y:y+h, x:x+w]
        Y, X = np.mgrid[0:h, 0:w]; edge = np.minimum(np.minimum(X, w-1-X), np.minimum(Y, h-1-Y)).astype(F); a = sm(3, 7, edge-f*9*torn)*(1-sm(.93, .96, b*.75+f*.35-edge/700)*torn)
        fold = np.minimum(np.abs(X-w*.5), np.abs(Y-h*.5)); c = c*(1-.35*np.exp(-fold/2.)[..., None])*(.74+.34*b[..., None])*(.86+.2*g[..., None]); c = c*(1-.45*(run[y:y+h, x:x+w]*np.linspace(.2, 1, h)[:, None])[..., None]); worn = sm(.72, .95, f*.6+g*.5); c = c+(np.array([.72, .69, .60], F)-c)*(worn*.35)[..., None]
        put(n, Image.fromarray((np.clip(c, 0, 1)*255).astype('u1')), a)
    AM, NV, CR, RD = (222, 150, 34), (24, 32, 58), (222, 210, 180), (150, 40, 30)
    def sun(d, cx, cy, q, c, rays=20):
        for k in range(rays):
            t = k/rays*2*np.pi; d.polygon([(cx+np.cos(t-.06)*q*1.2, cy+np.sin(t-.06)*q*1.2), (cx+np.cos(t+.06)*q*1.2, cy+np.sin(t+.06)*q*1.2), (cx+np.cos(t+.09)*q*2.6, cy+np.sin(t+.09)*q*2.6), (cx+np.cos(t-.09)*q*2.6, cy+np.sin(t-.09)*q*2.6)], fill=c)
        d.ellipse((cx-q, cy-q, cx+q, cy+q), fill=c)
    def p1(d, w, h): sun(d, w/2, 210, 92, NV); d.ellipse((w/2-62, 148, w/2+62, 272), fill=AM); d.line((w/2, 210, w/2, 165), fill=NV, width=9); d.line((w/2, 210, w/2+34, 226), fill=NV, width=9); d.rectangle((0, 405, w, h), fill=NV); fit(d, 'NO DARK', 'oswald', w-60, 90, 428, CR, W0=w); fit(d, 'NO DOUBT', 'oswald', w-60, 80, 498, AM, W0=w); fit(d, 'NOONDAY LIGHT & POWER', 'oswald', w-90, 26, 572, CR, W0=w)
    def p2(d, w, h):
        d.polygon([(w/2, 120), (-60, 420), (w+60, 420)], fill=(236, 196, 96)); d.polygon([(w/2-14, 120), (w/2+14, 120), (w/2+44, 420), (w/2-44, 420)], fill=NV); d.ellipse((w/2-34, 70, w/2+34, 138), fill=CR)
        for k, q in enumerate((60, 110, 80, 140, 70, 120, 90)): d.rectangle((k*60, 420-q*.6, k*60+58, 430), fill=NV)
        d.rectangle((0, 425, w, h), fill=CR); fit(d, 'THE ZENITH', 'limelight', w-40, 80, 445, RD, W0=w); fit(d, 'NIGHT ENDS THIS WINTER', 'oswald', w-50, 44, 520, NV, W0=w); fit(d, 'Noonday Light & Power', 'limelight', w-150, 24, 570, NV, W0=w)
    def p3(d, w, h):
        d.rectangle((90, 60, w-90, 330), fill=NV); d.rectangle((w/2-5, 60, w/2+5, 330), fill=AM); d.rectangle((90, 190, w-90, 200), fill=AM); d.ellipse((130, 100, 165, 118), fill=CR); d.ellipse((130, 100, 165, 118), outline=AM); d.ellipse((142, 102, 154, 116), fill=NV)
        fit(d, 'A DARK WINDOW', 'alfa-slab-one', w-40, 70, 355, NV, W0=w); fit(d, 'HIDES SOMEBODY', 'alfa-slab-one', w-40, 70, 410, NV, W0=w); d.rectangle((30, 474, w-30, 536), fill=RD); fit(d, 'TELL YOUR CLOCKMAN', 'oswald', w-90, 44, 487, CR, W0=w); fit(d, 'NOONDAY LIGHT & POWER', 'oswald', w-120, 24, 556, NV, W0=w)
    def p4(d, w, h):
        d.rectangle((12, 12, w-13, h-13), outline=(30, 30, 40), width=3); y = fit(d, 'NOTICE', 'alfa-slab-one', w-80, 70, 34, (30, 30, 40), W0=w)+16
        for t in ('To all of Tinsel Row.', '', 'Lamps burn dusk to dusk.', 'Curtains stay open.', 'Candles by permit only.', '', 'Persons found sitting', 'in the dark on purpose', 'will be helped.', '', 'Noonday Light & Power', 'Ward Office, 3rd floor'): d.text((32, y), t, fill=(34, 32, 44), font=ft('special-elite', 22)); y += 27 if t else 14
    def p5(d, w, h): fit(d, 'MISSING', 'alfa-slab-one', w-50, 80, 26, RD, W0=w); d.rectangle((95, 100, w-95, 300), fill=(120, 112, 100)); d.ellipse((140, 125, 220, 225), fill=(52, 46, 46)); d.polygon([(110, 300), (135, 240), (225, 240), (250, 300)], fill=(44, 40, 44)); [d.text((30, 318+k*27), t, fill=(40, 36, 44), font=ft('special-elite', 21)) for k, t in enumerate(('Tom Arkwright, 34.', 'Went to bed early.', 'Lamp off. Not seen since.', 'Ask at the tea room.'))]
    def p6(d, w, h): sun(d, w/2, 160, 48, (196, 72, 60), 14); fit(d, 'LAMP NIGHT', 'limelight', w-30, 80, 300, CR, W0=w); fit(d, 'DANCE', 'limelight', w-90, 110, 355, AM, W0=w); fit(d, 'HOTEL ADEQUATE', 'oswald', w-70, 40, 440, CR, W0=w); fit(d, 'NOBODY GOES HOME', 'oswald', w-110, 28, 483, CR, W0=w)
    def p7(d, w, h): d.rectangle((14, 14, w-15, h-15), outline=CR, width=6); fit(d, "GRIMBLE'S", 'abril-fatface', w-90, 100, 50, CR, W0=w); fit(d, 'EEL STOUT', 'abril-fatface', w-90, 100, 135, AM, W0=w); fit(d, 'dark, while it is still allowed', 'special-elite', w-70, 30, 262, CR, W0=w)
    paper('nodark', AM, p1); paper('zenith', NV, p2); paper('window', CR, p3, .8); paper('notice', (214, 206, 182), p4, .7); paper('missing', (216, 208, 190), p5, .8); paper('dance', (46, 30, 44), p6); paper('stout', (74, 28, 26), p7, .25)
    def paint(n, t, f, col, op=.9, worn=.6, z=400, two=None, drip=0):
        x, y, w, h, _ = ATLAS[n]; im = Image.new('L', (w, h), 0); d = ImageDraw.Draw(im)
        if two: fit(d, t, f, w-30, int(h*.50), int(h*.06), 255, W0=w); fit(d, two, f, w-30, int(h*.34), int(h*.62), 255, W0=w)
        else:
            q = int(h*(.62 if drip else .8)); fit(d, t, f, w-20, q, int(h*(.08 if drip else .12)), 255, W0=w)
        if drip:
            a0 = np.asarray(im); base = [(i, np.nonzero(a0[:, i])[0].max()) for i in range(0, w, 7) if a0[:, i].any()]
            for i, b in base:
                if r.random() < .22: L = r.integers(12, int(h*.3)); d.line((i, b-4, i, b+L), fill=230, width=int(r.integers(2, 5)))
        a = np.asarray(im, F)/255; g = fine[y:y+h, x:x+w]*.55+grit[y:y+h, x:x+w]*.45; a = a*(1-sm(1-worn, 1-worn+.22, g)*.85)*op; W[y:y+h, x:x+w, :3] = np.array(col, F)/255*(.8+.3*big[y:y+h, x:x+w][..., None]); W[y:y+h, x:x+w, 3] = a
    BL = (112, 150, 232); CH = (206, 202, 190)
    paint('sleep', 'SLEEP IS NOT A CRIME', 'permanent-marker', CH, .92, .42, drip=1); paint('night', 'LET IT BE NIGHT', 'permanent-marker', BL, .95, .40, drip=1); paint('quiet', 'quiet is kind', 'permanent-marker', BL, .9, .5); paint('climbed', 'she climbed. they switched it on.', 'permanent-marker', CH, .85, .5)
    paint('property', 'NOONDAY PROPERTY', 'stardos-stencil', AM, .85, .5); paint('live', 'LIVE. ALWAYS.', 'stardos-stencil', RD, .95, .45); paint('candles', "WHITLOCK'S", 'abril-fatface', (214, 200, 168), .62, .55, two='SLOW CANDLES')
    G = (206, 176, 104)
    for n, t, f in (('sub_pawn', 'MONEY LENT ON ANYTHING BUT TIME', 'playfair-display-sc'), ('sub_fish', 'WET FISH  ·  DRY FISH  ·  EELS', 'league-gothic'), ('sub_tea', 'Served by lamplight since 1881', 'playfair-display-sc'), ('sub_noodles', 'HOT UNTIL THREE', 'lilita-one'), ('sub_chem', 'POWDERS  ·  SPECTACLES  ·  SLEEPING DRAUGHTS', 'playfair-display-sc'), ('sub_radio', 'VALVES AND SETS REPAIRED WHILE YOU WAIT', 'league-gothic')): paint(n, t, f, G, .95, .4)
    # cement patches, rust runs, soot
    Y, X = np.mgrid[0:N, 0:N].astype(F)
    for n, c in (('patch', (.46, .46, .47)), ('patch2', (.40, .385, .37))):
        x, y, w, h, _ = ATLAS[n]; b, f, g = big[y:y+h, x:x+w], fine[y:y+h, x:x+w], grit[y:y+h, x:x+w]; e = np.minimum(np.minimum(X[:h, :w], w-X[:h, :w])/w, np.minimum(Y[:h, :w], h-Y[:h, :w])/h); a = sm(.10, .13, e+(b-.5)*.10+(f-.5)*.05); rim = sm(.10, .125, e+(b-.5)*.10+(f-.5)*.05)*(1-sm(.125, .16, e+(b-.5)*.10+(f-.5)*.05))
        sw = .5+.5*np.sin((Y[:h, :w]*.8+X[:h, :w]*.35)/5+b*9+f*4); W[y:y+h, x:x+w, :3] = np.array(c, F)*((.78+.3*b+.16*g+.10*sw)*(1-.5*rim))[..., None]; W[y:y+h, x:x+w, 3] = a*.93
    for n, c, op in (('run', (.26, .13, .065), .85), ('run2', (.05, .05, .055), .75), ('soot', (.03, .03, .035), .8)):
        x, y, w, h, _ = ATLAS[n]; b, k = big[y:y+h, x:x+w], run[y:y+h, x:x+w]; u = np.linspace(-1, 1, w)[None]; v = np.linspace(0, 1, h)[:, None]; side = 1-sm(.45, 1, np.abs(u)+(b-.5)*.3); a = side*sm(0, .03, v)*(1-sm(.15, 1, v+(.5-k)*.9))*(.35+.9*k if n != 'soot' else .5+.6*b)
        W[y:y+h, x:x+w, :3] = np.array(c, F); W[y:y+h, x:x+w, 3] = np.clip(a, 0, 1)*op
    Image.fromarray((np.clip(W, 0, 1)*255+.5).astype('u1')).save(f'{OUT}/decals_a.png', compress_level=3); print('decals')
def s_decals(): decals()
def main(want):
    from concurrent.futures import ProcessPoolExecutor
    for q in list(FONT.values())+MORE: font(q)
    f = [v for k, v in list(globals().items()) if k.startswith('s_') and (not want or k[2:] in want)]
    with ProcessPoolExecutor(3) as ex: [r.result() for r in [ex.submit(q) for q in f]]
if __name__ == '__main__': main(sys.argv[1:])

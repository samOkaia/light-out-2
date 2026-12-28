"""Tinsel Row. Street runs along +Y (forward in the game). Facades at x = -6 and +6. Also writes layout.json."""
import sys, os, math, json, random; sys.path.insert(0, os.path.join(os.path.dirname(__file__), 'lib'))
import kit, bpy, bmesh
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from fetch_surfaces import ATLAS, FONT, font
from mathutils import Matrix, Vector
kit.reset(); R = random.Random(11); Q = random.Random(5); pi = math.pi
solids = []   # colliders: centre and size in game axes
def solid(x0, x1, y0, y1, z0, z1): solids.append([(x0+x1)/2, (z0+z1)/2, -(y0+y1)/2, x1-x0, z1-z0, y1-y0])

LEDGES = {}   # part name -> [(y0, y1, z)] world: rain washes soot down below these
QUADS = []    # flat pictures on the walls: (corners, uv)
def decal(frame, name, x, z, y=-.006, k=1., rot=0., flip=False):
    """A poster, stencil, stain or patch from the atlas, centred on x, z of the wall."""
    ax, ay, aw, ah, w = ATLAS[name]; w = w*k/2; h = w*ah/aw; M = Matrix.Translation((x,y,z)) @ Matrix.Rotation(rot, 4, 'Y'); u0, u1, v0, v1 = (ax+1)/2048, (ax+aw-1)/2048, 1-(ay+ah-1)/2048, 1-(ay+1)/2048
    if flip: u0, u1 = u1, u0
    QUADS.append(([frame @ M @ Vector(c) for c in ((-w,0,-h),(w,0,-h),(w,0,h),(-w,0,h))], ((u0,v0),(u1,v0),(u1,v1),(u0,v1))))
def letters(p, m, txt, h, at, maxw, deep=.035):
    """Raised letters cut from a real (free) typeface."""
    c = bpy.data.curves.new('sign', 'FONT'); c.font = bpy.data.fonts.load(font(FONT[txt]), check_existing=True); c.body = txt; c.align_x = 'LEFT'; c.resolution_u = 2; c.extrude = deep/2; c.bevel_depth = .02; c.bevel_resolution = 0; c.space_character = 1.06
    o = bpy.data.objects.new('sign', c); bm = bmesh.new(); bm.from_mesh(o.to_mesh()); xs = [v.co.x for v in bm.verts]; ys = [v.co.y for v in bm.verts]; k = min(h/(max(ys)-min(ys)), maxw/(max(xs)-min(xs))); ky = min(h/(max(ys)-min(ys)), k*1.25); cx = (max(xs)+min(xs))/2; y0 = min(ys)
    for v in bm.verts: v.co = Vector(((v.co.x-cx)*k, (v.co.y-y0)*ky, v.co.z*(1 if abs(v.co.z) < 1 else 1)))
    p._add(bm, m, kit.xf(at, (pi/2,0,0)), fix=False); bpy.data.objects.remove(o)
SIGN = {'PAWN': ('sign_gold','sub_pawn'), 'FISH': ('sign_paint','sub_fish'), 'TEA ROOM': ('sign_gold','sub_tea'), 'NOODLES': ('sign_red','sub_noodles'), 'CHEMIST': ('sign_gold','sub_chem'), 'RADIO': ('sign_teal','sub_radio'), 'LOANS': ('sign_gold',None), 'TAILOR': ('sign_paint',None), 'BAIT & ROPE': ('sign_paint',None), 'OILSKINS': ('sign_paint',None)}
def window(p, x, z, w, h, style, lit):
    """Opening already in the wall; fills it. Local frame: outward is -Y."""
    d = .16; t = .06
    p.quad('glow_win' if lit == 1 else ('glow_winblue' if lit == 2 else 'glow_pane'), x-w/2, x+w/2, z, z+h, d+.05)
    if lit:   # curtain cut-outs give every lit window its own shape
        c = R.random()
        if c < .4: p.poly('curtain', [(x-w/2,z),(x-w/2+w*.16,z),(x-w/2+w*.34,z+h),(x-w/2,z+h)], .02, (0,d+.03,0)); p.poly('curtain', [(x+w/2,z),(x+w/2-w*.12,z),(x+w/2-w*.30,z+h),(x+w/2,z+h)], .02, (0,d+.03,0))
        elif c < .75: p.box('curtain', (w,.02,h*.45), (x,d+.03,z+h*.775), bevel=0)
        else:
            for i in range(9): p.box('curtain', (w,.02,h*.035), (x,d+.03,z+h*(.35+i*.075)), bevel=0)
    f = 'trim'
    for sx in (-1,1): p.box(f, (t,.08,h), (x+sx*(w/2-t/2), d, z+h/2), bevel=0)
    for zz in (z+t/2, z+h-t/2, z+h*.52): p.box(f, (w,.09,t), (x, d-.005, zz), bevel=0)
    if style != 'plain': p.box(f, (t*.7,.07,h), (x, d, z+h/2), bevel=0)
    p.box('stone', (w+.30,.26,.10), (x,-.04,z-.05), bevel=.015)
    if style == 'arch':
        p.poly('stone', [(x-w/2-.14,z+h),(x-w/2-.10,z+h+.24),(x-.12,z+h+.32),(x-.14,z+h+.42),(x+.14,z+h+.42),(x+.12,z+h+.32),(x+w/2+.10,z+h+.24),(x+w/2+.14,z+h)], .16, (0,-.05,0), bevel=.012)
    else: p.box('stone', (w+.24,.16,.20), (x,-.05,z+h+.10), bevel=.012)

def shop(p, W, name, kind, sign, awn):
    """Ground floor, 3.6 m high: pilasters, door, display window, fascia with its name."""
    H = 3.55; door = -W/2+1.55 if kind != 'shutter' else W/2-1.4; dw = 1.05
    wx0, wx1 = (door+dw/2+.35, W/2-.65) if door < 0 else (-W/2+.65, door-dw/2-.35)
    p.wall('shop_'+sign, W, 0, H, [(door-dw/2,door+dw/2,.0,2.35),(door-dw/2,door+dw/2,2.45,2.9),(wx0,wx1,.75,2.9)], .36)
    n = max(2, round((wx1-wx0)/1.1)); cw = (wx1-wx0)/n
    if kind == 'shutter':
        p.quad('shutter', wx0, wx1, .75, 2.9, .085)   # the slats are in the picture
        p.box('iron_dark', (wx1-wx0,.12,.10), ((wx0+wx1)/2,.08,.80))
        for q in (wx0+.05,wx1-.05): p.box('iron_dark', (.09,.12,2.15), (q,.09,1.825), bevel=.01)
        p.box('iron', (.22,.05,.10), ((wx0+wx1)/2,.03,.92))
    else:
        p.quad('glow_shop' if kind == 'lit' else 'glow_dusk', wx0, wx1, .75, 2.9, .34)
        for i in range(n+1): p.box('trim', (.07,.10,2.15), (wx0+i*cw+(.03 if i==0 else -.03 if i==n else 0),.14,1.825), bevel=.01)
        for z in (.79,2.35,2.86): p.box('trim', (wx1-wx0,.11,.07), ((wx0+wx1)/2,.14,z), bevel=0)
        for i in range(n*2):   # goods as dark shapes in the window
            x = wx0+.3+(wx1-wx0-.6)*i/(n*2-1); h = R.uniform(.25,.9)
            if R.random() < .5: p.lathe('goods', [(.10,0),(.14,h*.4),(.05,h*.7),(.06,h)], 8, (x,.27,.78))
            else: p.box('goods', (R.uniform(.2,.4),.1,h), (x,.27,.78+h/2), (0,R.uniform(-.05,.05),0))
    p.box('stone', (wx1-wx0+.2,.20,.12), ((wx0+wx1)/2,-.04,.70), bevel=.015)
    for i in range(n): p.box('shop_'+sign, (cw-.14,.05,.42), (wx0+(i+.5)*cw,-.02,.36), bevel=.015)
    # door
    p.box('door', (dw,.07,2.33), (door,.20,1.17), bevel=.01); p.quad('glow_pane', door-.32, door+.32, 1.15, 2.1, .155)
    for z in (1.12,2.13): p.box('trim', (.72,.05,.06), (door,.155,z), bevel=0)
    for x in (-.35,.35): p.box('trim', (.06,.05,1.0), (door+x,.155,1.62), bevel=0)
    p.box('trim', (.7,.04,.55), (door,.165,.55), bevel=.012); p.cyl('brass', .035, .10, (door+.42,.12,1.05), (pi/2,0,0), 8)
    p.quad('glow_pane', door-dw/2, door+dw/2, 2.45, 2.9, .2); p.box('trim', (dw,.14,.10), (door,.12,2.4), bevel=0)
    p.box('stone', (dw+.4,.5,.12), (door,-.05,.05), bevel=.02)
    for x in (-W/2+.20, W/2-.20):
        p.box('stone', (.40,.16,.45), (x,-.07,.22), bevel=.02); p.box('stone_dark', (.32,.12,2.75), (x,-.05,1.8), bevel=.015); p.box('stone', (.42,.22,.30), (x,-.09,3.2), bevel=.03)
    # fascia
    p.box('fascia_'+sign, (W-.6,.16,.62), (0,-.10,3.25), bevel=.02); p.box('stone', (W+.02,.38,.13), (0,-.16,3.62), bevel=.025)
    m, sub = SIGN[name]; letters(p, m, name, .36 if sub else .42, (0,-.20,3.105 if sub else 3.04), W-2.2)
    if sub: decal(p.frame, sub, 0, 3.022, -.184, .95)
    if awn:
        n = int((wx1-wx0+.5)/.36); x0 = wx0-.25; sw = (wx1-wx0+.5)/n
        for i in range(n):
            m = 'awning_a' if i%2 else 'awning_'+sign
            p.poly(m, [(-.02,0),(-1.35,-.55),(-1.35,-.80),(-1.32,-.80),(-1.32,-.57),(0,-.05)], sw, (x0+sw*(i+.5), 0, 2.92), (0,0,pi/2))
        for x in (wx0,wx1): p.path('iron', [(x,.0,2.0),(x,-1.28,2.36)], .018, 6)

def building(name, side, y0, y1, floors, wallm, shopname, kind, sign, awn, wstyle='flat', fh=3.1, extras=()):
    W = y1-y0; yc = (y0+y1)/2; p = kit.Part(name)
    p.frame = Matrix.Translation((side*6, yc, .14)) @ Matrix.Rotation(-side*pi/2, 4, 'Z')
    shop(p, W, shopname, kind, sign, awn)
    side_y = lambda x: yc-side*x
    n = max(2, int(W/2.5)); ww = 1.15; wh = 1.75; top = 3.7+floors*fh+.5; holes = []; wins = []
    for f in range(floors):
        for i in range(n):
            x = -W/2+W*(i+.5)/n; z = 3.7+f*fh+.85; holes.append((x-ww/2,x+ww/2,z,z+wh)); wins.append((x,z,f,i))
    p.wall(wallm, W, 3.55, top, holes)
    for x, z, f, i in wins: window(p, x, z, ww, wh, wstyle, R.choice([0,0,0,0,1,0,2]))
    LEDGES[name] = [(min(side_y(x-.75),side_y(x+.75)), max(side_y(x-.75),side_y(x+.75)), z+.14) for x, z, f, i in wins]+[(y0,y1,top+.1)]
    for f in range(floors):   # repairs and runs between the windows
        for i in range(1, n):
            q = Q.random(); x = -W/2+W*i/n; z = 3.7+f*fh; k = min(1.2, (W/n-1.5)/1.5)
            if q < .28: decal(p.frame, Q.choice(('patch','patch2')), x+Q.uniform(-.1,.1), z+Q.uniform(1.0,2.3), k=k*Q.uniform(.7,1.05), rot=Q.uniform(-.05,.05), flip=Q.random()<.5)
            elif q < .50: decal(p.frame, 'run2', x, z+fh-.75, k=Q.uniform(.8,1.3), flip=Q.random()<.5)
            elif q < .58: decal(p.frame, 'stout', x, z+1.7, k=min(1.25,(W/n-1.4)/.95))
    for f in range(1, floors): p.box('stone', (W,.12,.14), (0,-.05,3.7+f*fh+.18), bevel=.015)
    # cornice with brackets, parapet, roof
    p.box('stone', (W+.06,.55,.20), (0,-.22,top), bevel=.03); p.box('stone_dark', (W,.36,.16), (0,-.13,top-.17), bevel=.02)
    for i in range(int(W/.75)): p.box('stone', (.16,.34,.30), (-W/2+.4+i*.75,-.16,top-.34), bevel=.02)
    p.box(wallm, (W,.3,.8), (0,.18,top+.45), bevel=0); p.box('stone', (W+.04,.42,.10), (0,.16,top+.88), bevel=.015)
    p.box(wallm, (W-.02,6.6,top+.2), (0,4.0,(top+.2)/2), bevel=0)
    # quoins on both ends, drain pipe
    for k in range(int((top-3.7)/.5)):
        for s in (-1,1): p.box('stone_dark', (.42 if k%2 else .28,.06,.42), (s*(W/2-(.21 if k%2 else .14)),-.03,3.98+k*.5), bevel=.012)
    px = W/2-.62 if side < 0 else -W/2+.62
    p.path('iron', [(px,-.12,top-.3),(px,-.12,.35),(px+.12,-.22,.12)], .055, 8)
    for z in range(1, int(top), 2): p.box('iron_dark', (.2,.1,.06), (px,-.08,z+.3), bevel=0)
    # chimneys
    for k in range(2):
        cx = R.uniform(-W/3,W/3); p.box('brick_red', (1.1,.6,1.8), (cx,2.4+k,top+1.0), bevel=.02); p.box('stone', (1.25,.75,.14), (cx,2.4+k,top+1.95))
        for q in (-.3,0,.3): p.cyl('pot', .12, .5, (cx+q,2.4+k,top+2.2), n=8, r2=.09)
    if 'escape' in extras:
        for f in range(floors):
            z = 3.7+f*fh+.72; x0, x1 = -W/2+.7, W/2-1.0
            for q in range(6): p.box('iron_dark', (x1-x0,.06,.04), ((x0+x1)/2,-.18-q*.16,z), bevel=0)
            for x in (x0,x1,(x0+x1)/2): p.box('iron', (.05,1.0,.06), (x,-.5,z-.05), bevel=0); p.path('iron', [(x,0,z-.75),(x,-.95,z-.05)], .02, 5); decal(p.frame, 'run', x, z-1.12, k=.6)
            for zz in (.5,.95): p.path('iron', [(x0,0,z+zz),(x0,-1.0,z+zz),(x1,-1.0,z+zz),(x1,0,z+zz)], .02, 5)
            for q in range(int((x1-x0)/.28)+1): p.tube('iron', (x0+q*.28,-1.0,z), (x0+q*.28,-1.0,z+.95), .010, 4)
            if f < floors-1:
                a, b = (x0+.4,-.3,z), (x0+2.3,-.3,z+fh)
                for yy in (-.25,-.72): p.path('iron', [(a[0],yy,z),(b[0],yy,z+fh)], .025, 5)
                for q in range(1,12): t=q/12; p.box('iron_dark', (.18,.47,.025), (a[0]+(b[0]-a[0])*t,-.485,z+fh*t), bevel=0)
    if 'ac' in extras:
        for x, z, f, i in wins[1::3]: p.box('metal', (.75,.45,.5), (x,-.2,z+.22), bevel=.03); p.cyl('iron_dark', .19, .03, (x-.12,-.44,z+.22), (pi/2,0,0), 12); decal(p.frame, 'run', x+.1, z-.80, k=1.0)
    if 'blade' in extras:   # sticking-out neon sign
        x = -W/2+.5 if side < 0 else W/2-.5
        p.box('iron_dark', (.12,1.1,1.5), (x,-.85,5.0), bevel=.03); 
        for z in (4.5,5.5): p.tube('iron', (x,0,z), (x,-.4,z), .03, 6)
    fr = p.frame; door = W/2-1.4 if kind == 'shutter' else -W/2+1.55; jamb = door-.70 if kind == 'shutter' else door+.70; mid = (-W/2+.65+door-.875)/2
    if kind == 'shutter':
        for n_, dx, z, k, a in {'PAWN': (('property',-1.1,2.35,1.3,0), ('window',.9,1.75,1.,.03), ('nodark',1.62,1.72,1.,-.02), ('run2',-2.2,2.2,1.2,0)), 'FISH': (('night',-.2,1.75,1.1,.03),), 'CHEMIST': (('sleep',0,1.8,1.05,-.02), ('zenith',2.3,1.7,1.,.02))}.get(shopname, ()): decal(fr, n_, mid+dx, z, .076, k, a)
    decal(fr, Q.choice(('missing','notice')), jamb, 1.72, k=.78, rot=Q.uniform(-.04,.04))
    p.build()
    solid(*(sorted((side*6, side*13))), y0, y1, 0, top)
    return top

building('L1', -1, -2, 9, 2, 'brick_blue', 'OILSKINS', 'dark', 'green', True, 'flat', extras=('ac',))
building('L2', -1, 9, 18.5, 3, 'plaster', 'TEA ROOM', 'lit', 'red', True, 'arch')
building('L3', -1, 18.5, 28, 2, 'brick_red', 'PAWN', 'shutter', 'blue', False, 'flat', extras=('escape',))
building('L4', -1, 32, 42, 3, 'brick_blue', 'FISH', 'shutter', 'green', True, 'arch', extras=('ac',))
building('L5', -1, 42, 53, 2, 'plaster', 'BAIT & ROPE', 'dark', 'red', False)
building('R1', 1, -2, 8, 3, 'plaster', 'TAILOR', 'dark', 'blue', False, 'arch')
building('R2', 1, 8, 19, 2, 'brick_red', 'NOODLES', 'lit', 'red', True, 'flat', extras=('escape',))
building('R3', 1, 19, 30, 3, 'brick_blue', 'RADIO', 'dark', 'green', False, 'flat', extras=('ac',))
building('R4', 1, 30, 41, 2, 'plaster', 'CHEMIST', 'shutter', 'green', True, 'arch')
building('R5', 1, 41, 53, 3, 'brick_red', 'LOANS', 'dark', 'blue', False, 'flat', extras=('escape',))

# ---- Hotel Adequate closes the street
p = kit.Part('Hotel'); p.frame = Matrix.Translation((0,53,.14)); W = 14; fh = 3.2; holes=[]; wins=[]
p.wall('stone_dark', W, 0, 4.4, [(-1.6,1.6,0,3.1),(-5.4,-2.6,.9,3.1),(2.6,5.4,.9,3.1)], .42)
for f in range(4):
    for x in (-4.9,-3.1,0,3.1,4.9):
        w = 1.9 if x == 0 else 1.1; z = 4.5+f*fh+.8; holes.append((x-w/2,x+w/2,z,z+1.85)); wins.append((x,z,w,f))
p.wall('brick_hotel', W, 4.4, 18, holes)
for x, z, w, f in wins: window(p, x, z, w, 1.85, 'arch', {(0,0):1,(3.1,1):1,(-4.9,2):2,(0,3):1}.get((x,f),0))
for s in (-1,1):
    x = s*4.0; p.quad('glow_shop', x-1.4, x+1.4, .9, 3.1, .4)
    for k in range(4): p.box('trim', (.07,.12,2.2), (x-1.37+k*.913,.2,2.0), bevel=.01)
    for z in (.94,2.4,3.06): p.box('trim', (2.8,.12,.08), (x,.2,z), bevel=0)
    p.lathe('goods', [(.28,0),(.34,.3),(.30,.5)], 10, (x,.32,.92))
    for k in range(7): p.path('goods', [(x,.32,1.4),(x+.25*math.cos(k),.32,1.9),(x+.6*math.cos(k*.9),.32,2.0+.35*math.sin(k*2))], .02, 4)
    p.box('stone', (3.1,.3,.16), (x,-.06,.82), bevel=.02)
    p.box('stone', (.55,.4,.5), (s*1.95,-.18,.25), bevel=.03); p.cyl('stone', .19, 2.5, (s*1.95,-.2,1.75), n=12, r2=.16); p.box('stone', (.52,.5,.22), (s*1.95,-.2,3.1), bevel=.04)
    p.box('stone_dark', (.6,.14,18), (s*(W/2-.3),-.06,9), bevel=.02)
    # brass wall lamps
    p.box('brass', (.10,.16,.3), (s*2.45,-.05,2.2)); p.lathe('glow_warm', [(.06,2.25),(.13,2.4),(.13,2.62),(.05,2.72)], 8, (s*2.45,-.22,0))
p.box('stone', (3.8,.9,.14), (0,-.4,-.03), bevel=.03); p.box('carpet', (1.7,1.6,.03), (0,-.8,.05), bevel=0)
p.box('stone', (W+.1,.35,.24), (0,-.12,4.45), bevel=.04)
# canopy
p.box('canopy', (5.2,2.3,.34), (0,-1.25,3.62), bevel=.04); p.box('brass', (5.3,2.4,.05), (0,-1.25,3.44)); p.box('brass', (5.3,2.4,.05), (0,-1.25,3.80))
for i in range(12): p.lathe('glow_bulb', [(.02,3.33),(.05,3.36),(.05,3.42)], 6, (-2.4+i*4.8/11,-2.3,0))
for s in (-1,1): p.path('iron', [(s*2.3,-2.2,3.8),(s*2.3,0,5.2)], .03, 6)
p.text('glow_neonred', 'ADEQUATE', .30, (0,-2.45,3.50), r=.018, tube=True)
# roof
p.box('stone', (W+.5,.9,.3), (0,-.3,18), bevel=.05); p.box('stone_dark', (W,.5,.25), (0,-.16,17.7), bevel=.03)
for i in range(16): p.box('stone', (.24,.6,.5), (-W/2+.5+i*.867,-.25,17.4), bevel=.03)
p.poly('slate', [(-W/2,18.1),(-W/2+1.3,20.6),(W/2-1.3,20.6),(W/2,18.1)], 7, (0,3.6,0)); p.box('brick_hotel', (W-.02,6.6,18), (0,4.1,9), bevel=0)
for x in (-3.6,0,3.6): p.box('slate', (1.5,.8,1.7), (x,-.1,19.1), bevel=.02); p.quad('glow_win' if x == 3.6 else 'glow_pane', x-.4, x+.4, 18.6, 19.6, -.52); p.poly('stone', [(-.9,0),(0,.6),(.9,0)], .9, (x,-.12,19.95), bevel=.02)
# tall sign on the left corner of the hotel
sx = -2.05
p.box('sign_back', (.95,.22,9.6), (sx+.0,-.75,10.1), bevel=.05); p.box('brass', (1.05,.12,.10), (sx,-.75,14.95)); p.box('brass', (1.05,.12,.10), (sx,-.75,5.27))
for z in (6,10,14): p.tube('iron', (sx,0,z), (sx,-.65,z), .05, 6)
for i, c in enumerate('HOTEL'): p.text('glow_neonred', c, 1.25, (sx,-.92,13.15-i*1.85), r=.045, tube=True)
p.build(); solid(-7, -1.6, 53, 60, 0, 18); solid(1.6, 7, 53, 60, 0, 18); solid(-1.6,1.6,53.3,60,0,18)
d = kit.Part('HotelDoor'); d.frame = Matrix.Translation((0,53.2,.14))
for s in (-1,1):
    d.box('door', (1.55,.08,3.05), (s*.79,0,1.53), bevel=.015); d.quad('glow_door', s*.79-.5, s*.79+.5, 1.0, 2.75, -.045)
    for k in range(-1,2): d.box('brass', (.035,.05,1.75), (s*.79+k*.25,-.06,1.87), bevel=0)
    for z in (.98,2.77): d.box('brass', (1.08,.05,.05), (s*.79,-.06,z), bevel=0)
    d.box('trim', (1.1,.05,.6), (s*.79,-.045,.52), bevel=.02); d.tube('brass', (s*.12,-.12,.9), (s*.12,-.12,1.5), .025, 8)
d.build()

# ---- south end: Noonday barrier across the road and a dark warehouse
p = kit.Part('South'); p.frame = Matrix.Translation((0,-3,0)) @ Matrix.Rotation(pi, 4, 'Z')
p.wall('brick_blue', 14, 0, 9, [(-3,3,0,4.6)], .5); p.box('shutter', (6,.1,4.6), (0,.4,2.3), bevel=0); p.box('stone', (6.8,.4,.4), (0,-.1,4.8), bevel=.03); p.box('stone', (14.2,.6,.3), (0,-.2,9), bevel=.04)
p.box('brick_blue', (14,4,9), (0,2.52,4.5), bevel=0)
letters(p, 'sign_gold', 'NOONDAY', 1.1, (0,-.03,5.6), 6, .08); decal(p.frame,'live',4.3,2.2,k=2.2); decal(p.frame,'zenith',-4.2,1.6,k=1.2); decal(p.frame,'zenith',-5.0,1.62,k=1.2); decal(p.frame,'property',0,2.6,.345,2.4); p.build(); solid(-7,7,-8,-3,0,9)

# ---- alley between L3 and L4: x -6..-19, y 28..32
p = kit.Part('Alley')
p.frame = Matrix.Translation((-19,30,.14)) @ Matrix.Rotation(pi/2, 4, 'Z'); p.wall('brick_red', 4, 0, 8, []); p.box('stone', (4.1,.5,.2), (0,.1,8), bevel=.03); p.box('door', (1.1,.1,2.2), (-.6,-.02,1.1)); p.box('stone_dark', (1.5,.14,.2), (-.6,-.05,2.35))
p.box('glow_warm', (.3,.12,.2), (-.6,-.12,2.65))
for (yy, rot, m) in ((28,pi,'brick_red'),(32,0,'brick_blue')):
    p.frame = Matrix.Translation((-12.5,yy,.14)) @ Matrix.Rotation(rot, 4, 'Z')
    hs = [(-3.6,-2.6,4,5.4),(1.4,2.4,4,5.4)]; p.wall(m, 13, 0, 10, hs)
    for h in hs: window(p, (h[0]+h[1])/2, h[2], 1, 1.4, 'plain', 0)
    p.path('iron', [(-1,-.12,10),(-1,-.12,.2)], .06, 8); p.path('iron', [(-5.5,-.15,2.9),(.4,-.15,2.9),(.4,-.15,9)], .045, 6); p.box('metal', (.7,.3,.9), (3.4,-.15,1.5), bevel=.02)
    if rot == 0:
        decal(p.frame, 'candles', 4.75, 6.3, k=.56); decal(p.frame, 'nodark', 5.95, 1.55, k=1.05, rot=.02); decal(p.frame, 'zenith', 5.24, 1.6, k=1.05, rot=-.03); decal(p.frame, 'missing', 4.62, 1.5); decal(p.frame, 'quiet', 5.4, 2.35, k=1.2, rot=-.05); decal(p.frame, 'patch2', -1.8, 3.3); decal(p.frame, 'run2', 3.4, 3.3); decal(p.frame, 'soot', 5.6, 3.3)
    else: decal(p.frame, 'climbed', -3.4, 1.7, k=1.25, rot=.03); decal(p.frame, 'patch', 1.6, 2.0, k=1.1); decal(p.frame, 'dance', -5.6, 1.7); decal(p.frame, 'run', 2.5, 3.4)
p.build(); solid(-20,-19,28,32,0,9); solid(-19,-13,24,28,0,10); solid(-19,-13,32,36,0,10)

# ---- kerbs, drains, tram rail along the street
p = kit.Part('Kerbs')
for s in (-1,1):
    y = -3
    while y < 53:
        p.box('kerb', (.24,1.36,.17), (s*3.62,y+.7,.075), bevel=.02)
        y += 1.4
    for y in (6,24,44): p.box('iron_dark', (.42,.7,.02), (s*3.2,y,.008), bevel=0); [p.box('ink_flat', (.34,.05,.012), (s*3.2,y-.27+k*.09,.016), bevel=0) for k in range(7)]
p.cyl('iron_dark', .42, .02, (.6,15,.008), n=20); p.cyl('iron', .30, .02, (.6,15,.014), n=20); p.cyl('iron_dark', .42, .02, (-.8,38,.008), n=20); p.cyl('iron', .30, .02, (-.8,38,.014), n=20)
p.build()

# ---- the tinsel: strings of foil strips and dead bulbs across the street
p = kit.Part('Tinsel')
for y, za, zb in ((5,6.6,7.0),(12.5,7.2,6.2),(21,6.2,7.0),(27,7.0,6.3),(36,6.4,7.1),(45,7.0,6.5)):
    N = 26; pts = []
    for i in range(N+1):
        t = i/N; pts.append((-6+12*t, y+(.8*t-.4), za+(zb-za)*t-1.25*4*t*(1-t)*.6))
    p.path('ink_flat', pts, .012, 4)
    for i in range(1, N):
        x, yy, z = pts[i]
        if i%4 == 0: p.lathe('bulb_dead', [(.015,-.05),(.05,-.12),(.055,-.17),(.02,-.23)], 6, (x,yy,z))
        else: L = R.uniform(.22,.5); a = R.uniform(-.5,.5); p.box('foil' if i%2 else 'foil_b', (.10,.008,L), (x,yy,z-L/2), (R.uniform(-.2,.2),R.uniform(-.12,.12),a), 0)
p.build(outline=False)
# cables and a utility trunk along the roofs
p = kit.Part('Cables')
for a, b in (((-6,3,8.6),(6,10,9.4)),((-6,24,8.6),(6,17,8.2)),((6,33,8.4),(-6,40,10)),((-6,50,8.8),(6,44,11))):
    pts = [tuple(Vector(a).lerp(Vector(b), i/12) - Vector((0,0,1.1*4*(i/12)*(1-i/12)))) for i in range(13)]; p.path('ink_flat', pts, .018, 4)
p.build(outline=False)

# ---- skyline behind: flat silhouettes, and St. Elmo's with the Zenith lamp under construction
p = kit.Part('Skyline')
for lay, (y, m, h0, h1) in enumerate(((75,'sky_a',16,27),(105,'sky_b',22,40))):
    x = -80
    while x < 80:
        w = R.uniform(5,11); h = R.uniform(h0,h1); p.box(m, (w,2,h), (x+w/2,y,h/2), bevel=0)
        if R.random() < .5: p.box(m, (1,2,3), (x+w*.3,y,h+1.5), bevel=0)
        if R.random() < .4: p.poly(m, [(x,h),(x+w/2,h+w*.45),(x+w,h)], 2, (0,y,0))
        x += w+R.uniform(-1,.6)
for s in (-1,1):
    y = -10
    while y < 75:
        w = R.uniform(6,11); h = R.uniform(15,22); p.box('sky_a', (2,w,h), (s*24,y+w/2,h/2), bevel=0); y += w-.3
p.poly('sky_c', [(8,0),(9,34),(11,44),(12,58),(13,44),(15,34),(16,0)], 3, (0,98,0)); p.box('sky_c', (9,3,1), (12,98,36)); p.cyl('glow_zenith', 1.5, 2.6, (12,96,47), n=10)
p.build(outline=False)
me = bpy.data.meshes.new('Decals'); me.from_pydata([c for q, _ in QUADS for c in q], [], [tuple(range(i*4, i*4+4)) for i in range(len(QUADS))]); uv = me.uv_layers.new(name='UVMap').data
for i, (_, t) in enumerate(QUADS):
    for k in range(4): uv[i*4+k].uv = t[k]
me.materials.append(kit.mat('decal')); bpy.context.scene.collection.objects.link(bpy.data.objects.new('Decals', me))
_bake = kit.bake_ao
def bake():
    """Corner darkness in red; green = clean (1) or washed with soot from a ledge above (0)."""
    _bake()
    for n, ls in LEDGES.items():
        me = bpy.data.objects[n].data; at = me.color_attributes['ao'].data; wall = [m.name.startswith(('brick','plaster')) for m in me.materials]
        for f in me.polygons:
            on = wall[f.material_index]
            for li in f.loop_indices:
                co = me.vertices[me.loops[li].vertex_index].co; g = 0.
                if on:
                    for a, b, z in ls:
                        if a <= co.y <= b and -.12 < z-co.z < 1.3: g = max(g, 1-max(0, z-co.z)/1.3)
                c = at[li].color; at[li].color = (c[0], 1-g*.85, c[2], 1)
    for o in bpy.data.objects:
        if o.type == 'MESH' and o.name not in LEDGES and 'ao' in o.data.color_attributes:
            for c in o.data.color_attributes['ao'].data: q = c.color; c.color = (q[0], 1, q[2], 1)
kit.bake_ao = bake
kit.export('street')
json.dump(solids, open(os.path.join(kit.OUT, 'layout.json'), 'w'))

"""Loose and standing things of the street, built the way they are really made: boards and nails, pressed and dented sheet, cast iron, sagging cloth.
Origins and outer sizes as in prop.gd and game.gd (_dress)."""
import math, random, numpy as np
from mathutils import Matrix, Vector, Euler
from gearkit import *
import gearkit as gk
WEAR.update({'wood_new': 'wood_edge', 'wood_dark': 'wood_new', 'skip_paint': 'skip_edge', 'cab_paint': 'cab_edge', 'cast': 'cast_edge', 'steel_dull': 'steel_edge'})
Y = (-pi/2, 0, 0); XR = (0, pi/2, 0)
def nail(g, at, n, r=.0042): q = Vector(n).to_track_quat('Z', 'Y').to_matrix().to_4x4(); q.translation = Vector(at)+Vector(n)*.0008; a0 = g.R.random(); V = [(r*math.cos(2*pi*k/5+a0), r*math.sin(2*pi*k/5+a0), 0) for k in range(5)]; g.put(V, [list(range(5))], 'nail', [[(v[0], v[1]) for v in V]], q, False)
def board(g, m, L, W, T, at, rot=(0,0,0), chips=1, bevel=.003, line=None, sag=0., nails=(), both=False):
    """Sawn board: length along X, width along Z, faces +-Y. Ends split and chipped. nails: places (x, z) on the -Y face."""
    R = g.R; e = lambda s: [(s*(L/2-R.random()*.004), -W/2), (s*(L/2-R.uniform(.002, .010+.020*chips)), R.uniform(-.3, .3)*W), (s*(L/2-R.random()*.005), W/2)] if chips else [(s*L/2, -W/2), (s*L/2, W/2)]
    a = e(-1); b = e(1); P = a+b[::-1]; bm = bmesh.new(); f = bm.faces.new([bm.verts.new((x, -T/2, z)) for x, z in P]); r = bmesh.ops.extrude_face_region(bm, geom=[f])
    for v in r['geom']:
        if isinstance(v, bmesh.types.BMVert): v.co.y += T
    for v in bm.verts: v.co.z += sag*(1-(2*v.co.x/L)**2)+R.uniform(-1, 1)*.0012; v.co.y += R.uniform(-1, 1)*.0010
    M = kit.xf(at, rot); g.bm(bm, m, M, bevel, 1, line, .9)
    for x, z in nails:
        nail(g, M @ Vector((x, -T/2-.0012, z)), M.to_3x3() @ Vector((0,-1,0)))
        if both: nail(g, M @ Vector((x, T/2+.0012, z)), M.to_3x3() @ Vector((0,1,0)))
def words(g, m, txt, h, M, wrap=None, r=None):
    """Stencil letters; wrap: radius of the tin they lie on (axis = Y of M)."""
    n = len(g.V); M = g.frame @ M; keep = g.frame; g.frame = Matrix(); g.strokes(m, txt, h, Matrix(), r); g.frame = keep
    for i in range(n, len(g.V)):
        v = g.V[i]
        if wrap: a = v.x/wrap; v = Vector((wrap*math.sin(a), v.y, wrap*math.cos(a)))
        g.V[i] = M @ v
FRONT = lambda x, y, z: Matrix.Translation((x, y, z)) @ Matrix.Rotation(pi/2, 4, 'X')        # writing on a wall that faces -Y
def dent(P, spots):
    for c, r, d in spots:
        c = Vector(c); q = (P-c).length/r
        if q < 1: P = P+Vector(d)*(1-q*q)**2
    return P
def small():
    e = G('Ember'); e.sm = .3; import limbs; limbs.folded(e, 'glow_ember', [(-.095,.010), (-.045,.043), (.005,.052), (.050,.036), (.105,.007)], 5)
    for i in range(len(e.V)): v = e.V[i]; e.V[i] = Vector((v.x, -v.z, v.y))
    R = e.R
    for f in [q for q in e.F if len(q) == 3][::3]:                      # flakes of black crust still clinging to the coal
        c = sum((e.V[i] for i in f), Vector((0,0,0)))/3; o = Vector((c.x, c.y, 0)).normalized(); V = [c+(e.V[i]-c)*.86+o*.003 for i in f]; V += [c+(v-c)*.8+o*.009 for v in V]; e.put(V, [(0,1,2),(3,4,5)] and [(3,4,5),(0,1,4,3),(1,2,5,4),(2,0,3,5)], 'crust', [[(0,0),(.03,0),(.03,.03),(0,.03)][:k] for k in (3,4,4,4)])
    e.sm = .9
    for k in range(4): a = k*pi/2+.4; c, s = math.cos(a), math.sin(a); e.pipe('brass', [(c*.020,s*.020,-.105), (c*.062,s*.062,-.055), (c*.072,s*.072,.010), (c*.050,s*.050,.085), (c*.010,s*.010,.130)], .0030, 5, 2, (c,s,.1))
    e.lathe('brass', [(.024,-.125),(.030,-.118),(.030,-.104),(.022,-.098)], 12); e.lathe('brass', [(.016,.122),(.018,.128),(.012,.140),(.005,.146)], 10); e.lathe('brass', [(.070,.002),(.075,.006),(.075,.012),(.070,.016)], 16, caps=False)
    t = G('Tracer'); t.box('glow_lens', (.02,1,.02), bevel=0, line=False)
    def tin(n, r, h, body, band, txt, spots, n_=22, open_=False):
        p = G(n); prof = [(r*.90,-h/2+.003),(r*.95,-h/2),(r*1.0,-h/2+.002),(r*1.0,-h/2+.006),(r*.965,-h/2+.009)]; k = 5; zs = [-h/2+.009+(h-.018)*i/k for i in range(1, k)]; prof += [(r*.965*(1+(.010 if i % 2 else 0)), z) for i, z in enumerate(zs)]; prof += [(r*.965,h/2-.009),(r*1.0,h/2-.006),(r*1.0,h/2-.002),(r*.95,h/2)]
        if open_: prof += [(r*.91,h/2-.003),(r*.91,-h*.12),(r*.6,-h*.12)]
        else: prof += [(r*.90,h/2-.004),(r*.62,h/2-.0035),(r*.60,h/2-.0015),(r*.25,h/2-.0015)]
        rg = [[dent(Vector((q*math.cos(2*pi*i/n_), q*math.sin(2*pi*i/n_), z)), spots) for i in range(n_)] for q, z in prof]; p.grid(body, rg, own=False)
        L = [[dent(Vector((q*r*math.cos(2*pi*i/n_), q*r*math.sin(2*pi*i/n_), z)), spots) for i in range(n_)] for q, z in ((.975,-h*.36),(.985,-h*.355),(.988,-h*.20),(.988,h*.20),(.985,h*.355),(.975,h*.36))]; p.grid(band[0], L, caps=False, tags=[band[0], band[1], band[0], band[1], band[0]], line=False)
        words(p, 'ink_flat', txt, h*.17, FRONT(0,0,0), r*.995); words(p, 'label_red', txt, h*.10, FRONT(0,0,-h*.115), r*.995) if False else None
        p.box('steel_dull', (.004,.0016,h-.02), (0,r*.975,0), bevel=0, line=False); return p
    p = tin('TinA', .052, .13, 'tin', ('tin_red', 'label'), 'SOUP', [((.05,.02,.03), .035, (-.010,-.004,-.002))])
    p = tin('TinB', .060, .10, 'tin', ('tin_teal', 'label'), 'EELS', [((-.05,.03,.04), .04, (.010,-.006,-.004))], open_=True)
    p.lathe('tin', [(.0005,0),(.050,0),(.052,.0012),(.050,.0022)], 16, (.012,.052,.078), (1.15,.15,0)); p.lathe('goo', [(.054,-.012),(.030,-.009),(.010,-.012)], 14, line=False)
    p = tin('TinC', .11, .24, 'tin_teal', ('tin_teal', 'hazard'), 'OIL', [((.10,-.03,-.05), .08, (-.016,.004,0)), ((-.08,-.07,.07), .06, (.010,.008,0))], 26)
    p.lathe('steel_dull', [(.020,.115),(.020,.128),(.024,.129),(.024,.143),(.018,.146)], 12, (.055,0,0)); p.pipe('steel_dull', [(-.085,0,.112),(-.080,0,.140),(-.040,0,.158),(.000,0,.150),(.012,0,.118)], .0042, 6, 3)
    p = G('Bottle'); n = 18; p.lathe('bottle', [(.012,-.128),(.030,-.139),(.036,-.140),(.0385,-.134),(.0385,-.06),(.0385,.012),(.034,.034),(.0215,.060),(.0155,.082),(.0140,.112),(.0140,.120),(.0175,.122),(.0175,.130),(.0140,.133),(.0140,.137)], n)
    p.lathe('cork', [(.0100,.134),(.0112,.146),(.0095,.148)], 8, (.0008,0,0), (.06,0,0), line=False); p.lathe('foil_b', [(.0150,.088),(.0152,.112),(.0146,.114)], 12, caps=False, line=False)
    p.grid('label', [[((.0392)*math.sin(a), -.0392*math.cos(a), z+.002*math.sin(a*3)) for a in [-1.25+2.5*i/9 for i in range(10)]] for z in (-.095,-.060,-.010)], closed=False, line=False); words(p, 'ink_flat', 'GIN', .024, FRONT(0,0,-.040), .0402); words(p, 'label_red', 'NO VII', .010, FRONT(0,0,-.074), .0402)
    p = G('Plank'); P = [(-.250,-.060),(-.215,-.052),(-.238,-.030),(-.185,-.018),(-.232,.006),(-.205,.024),(-.246,.044),(-.228,.064),(.02,.0645),(.215,.064),(.247,.040),(.196,.022),(.240,.004),(.176,-.014),(.232,-.032),(.208,-.050),(.250,-.063),(0,-.0645)]
    bm = bmesh.new(); f = bm.faces.new([bm.verts.new((x, -.0115, z)) for x, z in P]); r = bmesh.ops.extrude_face_region(bm, geom=[f]); [setattr(v.co, 'y', v.co.y+.023) for v in r['geom'] if isinstance(v, bmesh.types.BMVert)]; p.bm(bm, 'wood_new', None, .0026, 1, None, .9)
    for x, z in ((-.17,.035),(-.165,-.035),(.150,.040),(.155,-.038)): nail(p, (x,-.0125,z), (0,-1,0))
    for x, z, a in ((-.165,.0,.5),(.150,.010,-.3)): p.pipe('nail', [(x,.008,z), (x+.004,.030,z), (x+.014*a,.043,z+.006)], .0018, 4, 1, line=False)
def crate():
    p = G('Crate'); S = .56; R = p.R; h = S/2; T = .020
    for a in range(4):
        q = a*pi/2; M = Matrix.Rotation(q, 4, 'Z'); p.frame = M
        for i, z in enumerate((-.185,-.002,.184)):
            w = (.176,.168,.170)[i]; x = .262; board(p, 'wood_new' if (a+i) % 3 else 'wood_grey', S-.004, w, T, (R.uniform(-.002,.002),-h+T/2,z+R.uniform(-.003,.003)), (0,R.uniform(-.008,.008),0), chips=1 if (a*3+i) in (2,7,10) else 0, bevel=.0035, nails=[(s*(x-.018),d*.045) for s in (-1,1) for d in (-1,1)])
        for s in (-1, 1): p.box('wood_dark', (.045,.040,S-.03), (s*(h-T-.023),-h+T+.021,0), bevel=.004, line=False)
        if a % 2:          # rope handles in the two ends
            p.pipe('gear_rope', [(-.075,-h+.006,.030), (-.066,-h-.003,.018), (-.030,-h-.006,-.012), (.030,-h-.006,-.014), (.066,-h-.003,.016), (.075,-h+.006,.028)], .0075, 5, 1); [p.lathe('ink_flat', [(.015,-.001),(.015,.001)], 8, (s*.075,-h-.0008,.028), (pi/2,0,0), line=False) for s in (-1, 1)]
        else: words(p, 'stencil', 'BAIT' if a == 0 else 'NL&P', .105, FRONT(-.02,-h-.0022,-.002), r=.0085); words(p, 'stencil', 'TINSEL ROW', .030, FRONT(.05,-h-.0022,-.178), r=.0026) if a == 0 else None
    p.frame = Matrix()
    for i in range(4):
        x = -h+.071+i*.1395; board(p, 'wood_new' if i % 2 else 'wood_grey', S-.044 if i != 2 else S-.050, .134, .018, (x,0,h-.010), (pi/2,0,pi/2) if False else (-pi/2,0,pi/2), chips=1, bevel=.0035, nails=[])
        board(p, 'wood_dark', S-.044, .134, .016, (x,0,-h+.010), (pi/2,0,pi/2), chips=0, bevel=0, line=False)
        for s in (-1, 1): [nail(p, (x+d*.04, s*.236, h+.0002), (0,0,1)) for d in (-1, 1)]
    for sx in (-1, 1):
        for sy in (-1, 1): p.box('steel_dull', (.050,.0018,.030), (sx*(h-.024),sy*(h+.0004),h-.060), bevel=0, line=False); p.box('steel_dull', (.0018,.050,.030), (sx*(h+.0004),sy*(h-.024),h-.060), bevel=0, line=False); nail(p, (sx*(h-.030),sy*(h+.0012),h-.060), (0,sy,0)); nail(p, (sx*(h+.0012),sy*(h-.030),h-.060), (sx,0,0))
def bin_():
    p = G('Bin'); n = 28; sp = [((-.20,-.12,.05), .20, (.045,.030,0)), ((.16,-.17,-.20), .14, (-.022,.026,0)), ((.05,.24,.12), .18, (-.004,-.035,0)), ((.22,.08,.24), .12, (-.024,0,-.006))]
    prof = [(.196,-.394,0),(.206,-.398,0),(.206,-.372,0),(.207,-.345,.0),(.211,-.325,1),(.221,-.13,1),(.232,.08,1),(.241,.270,1),(.2425,.292,0),(.2435,.325,0),(.2520,.332,0),(.2520,.344,0),(.2440,.350,0)]
    p.grid('zinc', [[dent(Vector(((q+w*.0060*(1 if i % 4 < 2 else -1))*math.cos(2*pi*i/n), (q+w*.0060*(1 if i % 4 < 2 else -1))*math.sin(2*pi*i/n), z)), sp) for i in range(n)] for q, z, w in prof])
    p.grid('zinc', [[dent(Vector((q*math.cos(2*pi*i/n), q*math.sin(2*pi*i/n), z)), sp) for i in range(n)][::2] for q, z in ((.226,.050),(.2355,.052),(.2365,.068),(.227,.070))], caps=False, line=False)
    p.frame = Matrix.Translation((.006,-.004,.352)) @ Euler((.035,-.025,.3)).to_matrix().to_4x4(); m = 24; ld = [((.12,.10,.07), .13, (-.008,-.006,-.030)), ((-.21,.08,.0), .10, (.020,0,.012))]
    p.grid('zinc', [[dent(Vector((q*math.cos(2*pi*i/m), q*math.sin(2*pi*i/m), z)), ld) for i in range(m)] for q, z in ((.250,-.030),(.263,-.030),(.2640,.006),(.246,.014),(.240,.022),(.180,.052),(.176,.062),(.098,.085),(.02,.094))])
    p.pipe('steel_dull', [(-.070,0,.086),(-.064,0,.112),(-.040,.002,.134),(.040,-.003,.132),(.064,0,.110),(.070,0,.086)], .0080, 5, 1); [p.box('steel_dull', (.026,.034,.006), (s*.074,0,.090), (0,s*.2,0), .001, line=False) for s in (-1, 1)]; p.frame = Matrix()
    for s in (-1, 1): p.pipe('steel_dull', [(s*.238,-.058,.205),(s*.250,-.058,.180),(s*.262,-.045,.135),(s*.264,.045,.130),(s*.250,.058,.180),(s*.238,.058,.205)], .0062, 5, 1, line=False); [p.box('steel_dull', (.012,.030,.040), (s*.238,q*.058,.205), (0,s*-.05,0), 0) for q in (-1, 1)]; [p.screw('nail', (s*.2450,q*.058,.216), (s,0,0), .0050, .003, False, 6) for q in (-1, 1)]
    words(p, 'stencil_w', 'ROW', .062, FRONT(0,0,.170), .2445, .0050)
def bollard():
    p = G('Bollard'); n = 20; fl = lambda a, z: 1-.055*abs(math.sin(a*5))**.6 if .165 < z < .52 or .665 < z < .70 else 1.
    p.lathe('cast', [(.130,.0),(.130,.055),(.120,.068),(.104,.074),(.110,.092),(.092,.118),(.0850,.160),(.0845,.170),(.0765,.515),(.0765,.522),(.0800,.530),(.0800,.545),(.0765,.552),(.0755,.640),(.0800,.648),(.0790,.664),(.0745,.700),(.0980,.728),(.1010,.750),(.0950,.770),(.0720,.792),(.0885,.840),(.0860,.878),(.0520,.930),(.0270,.944),(.004,.965)], n, squash=fl)
    p.lathe('band', [(.0775,.556),(.0785,.560),(.0775,.632),(.0765,.636)], 24, line=False, caps=False)
    for k in range(4): a = k*pi/2+pi/4; p.screw('cast', (.117*math.cos(a),.117*math.sin(a),.066), (math.cos(a)*.5,math.sin(a)*.5,1), .0090, .007, False, 6)
    p.lathe('cast', [(.028,-.002),(.028,.004),(.022,.006)], 14, (0,-.0800,.600), (pi/2,0,0), line=False); words(p, 'stencil_w', 'N', .030, FRONT(0,-.0868,.600), r=.0030)
    p.pipe('steel_dull', [(.082+.004,.022*math.cos(a),.440+.026*math.sin(a)-.01) for a in [2*pi*k/12 for k in range(12)]], .0045, 5, 1, (1,0,0), closed=True); p.box('cast', (.022,.016,.018), (.082,0,.457), bevel=.003)
def sheet(g, m, w, h, M, nx, nz, spots=(), bulge=0., line=None):
    """Pressed sheet facing -Y in M, with dents."""
    g.grid(m, [[M @ dent(Vector((-w/2+w*i/nx, -bulge*math.sin(pi*i/nx)*math.sin(pi*j/nz), h*j/nz)), spots) for i in range(nx+1)] for j in range(nz+1)], closed=False, line=line)
def cabinet():
    p = G('Cabinet'); I = Matrix.Translation
    p.box('cab_paint', (.740,.400,1.215), (0,.006,.700), bevel=.010); p.box('steel_dull', (.800,.480,.090), (0,0,.045), bevel=.008); p.box('cast', (.760,.440,.020), (0,0,.098), bevel=.004)
    p.grid('cab_paint', [[(x*.408,y,z) for y, z in ((-.248,1.312),(-.250,1.326),(-.20,1.348),(.10,1.392),(.236,1.386),(.246,1.366),(.246,1.312))] for x in (-1, -.985, .985, 1)]); p.box('cast', (.790,.470,.012), (0,0,1.306), bevel=.003)
    for s in (-1, 1):
        x = s*.1835; w = .352; p.box('cab_paint', (w,.018,1.130), (x,-.203,.705), bevel=.005)
        sheet(p, 'cab_paint', w-.075, .430, I((x,-.2155,.205)), 6, 6, [((-.05*s,0,.18), .17, (0,.014,0)), ((.10,0,.33), .10, (0,.009,0))], .006, False)
        for q in (-1, 1): p.box('cab_paint', (.012,.007,.455), (x+q*(w/2-.032),-.2145,.420), bevel=.002, line=False); p.box('cab_paint', (w-.052,.007,.012), (x,-.2145,.420+q*.222), bevel=.002, line=False)
        for i in range(6): p.box('cab_paint', (w-.110,.016,.006), (x,-.2180,.700+i*.026), (.75,0,0), .0012, line=False); p.box('ink_flat', (w-.110,.0012,.012), (x,-.2126,.690+i*.026), bevel=0, line=False)
        for z in (.26,.70,1.16): p.cyl('steel_dull', .0085, .080, (s*.3630,-.2130,z), n=8, bevel=.001); p.box('steel_dull', (.036,.003,.060), (s*.3400,-.2135,z), bevel=0, line=False); [p.screw('nail', (s*.335,-.2155,z+q*.020), (0,-1,0), .0050, .0025, False, 6) for q in (-1, 1)]
        p.box('hazard', (.326,.0016,.075), (x,-.2132,1.215), bevel=0, line=False)
        for i in range(4): k = -.115+i*.082; y = -.2145; V = [(x+k-.020,y,1.1776),(x+k+.018,y,1.1776),(x+k+.052,y,1.2524),(x+k+.014,y,1.2524)]; p.put(V, [[0,1,2,3]], 'ink_flat', [[(0,0),(.04,0),(.04,.07),(0,.07)]], None, False)
    p.box('ink_flat', (.005,.004,1.120), (0,-.2125,.705), bevel=0, line=False)
    p.cyl('brass', .012, .022, (.036,-.222,.930), (pi/2,0,0), 10, .002); p.box('steel_dull', (.014,.014,.120), (.036,-.238,.905), (0,.08,0), .004); p.box('brass', (.034,.016,.034), (.036,-.232,.820), bevel=.005); p.pipe('steel_dull', [(.026,-.232,.836),(.027,-.232,.858),(.036,-.232,.866),(.045,-.232,.858),(.046,-.232,.836)], .0032, 5, 2, (0,1,0), line=False)
    p.lathe('cab_edge', [(.066,.0),(.066,.004),(.060,.007),(.0,.0085)], 22, (-.1835,-.2125,1.010), (pi/2,0,0)); p.lathe('cab_sun', [(.030,.0),(.030,.0035),(.024,.0085),(0,.0110)], 16, (-.1835,-.2200,1.010), (pi/2,0,0), line=False)
    for k in range(12): a = k*pi/6; p.plate('cab_sun', [(-.0045,.034),(.0045,.034),(0,.056 if k % 2 else .062)], .0020, 0, 0, line=False, M=I((-.1835,-.2210,1.010)) @ Matrix.Rotation(a, 4, 'Y') @ Matrix.Rotation(pi/2, 4, 'Z'))
    p.box('label', (.200,.0012,.130), (.190,-.2130,1.030), (0,.03,0), 0, line=False); words(p, 'label_red', 'LIVE', .044, FRONT(.190,-.2142,1.055), r=.0040); words(p, 'ink_flat', 'KEEP OFF', .022, FRONT(.190,-.2142,1.000), r=.0019)
    for s in (-1, 1): p.pipe('steel_dull', [(s*.29,.212,.10),(s*.29,.232,.30),(s*.29,.232,.95),(s*.29,.205,1.08)], .016, 8, 2, (1,0,0)); p.box('steel_dull', (.060,.010,.018), (s*.29,.238,.60), bevel=.002, line=False)
    for s in (-1, 1): [p.box('cab_paint', (.006,.250,.010), (s*.373,.01,.80+i*.030), (0,s*.6,0), 0, line=False) for i in range(5)]
def barrier():
    p = G('Barrier'); L = 1.98; R = p.R
    for z, tl in ((.555,.010), (.905,-.012)):
        PY = -.112 if z < .7 else -.064; M = kit.xf((0,PY,z), (0,tl,0)); w = .185; board(p, 'wood_grey', L, w, .026, (0,PY,z), (0,tl,0), chips=1, bevel=.004)
        for f in (-1, 1):
            for i in range(8):
                x = -.880+i*.250; a = .060; m = 'hazard_wood' if i % 2 else 'white_wood'; ed = lambda x: max(-L/2+.022, min(L/2-.022, x)); V = [(ed(x-.125-a),f*.0146,-w/2+.005), (ed(x+.125-a),f*.0146,-w/2+.005), (ed(x+.125+a),f*.0146,w/2-.005), (ed(x-.125+a),f*.0146,w/2-.005)]; V = V if f < 0 else V[::-1]; p.put(V, [[0,1,2,3]], m, [[(v[0]+z*.7+f*.2, v[2]+z*3) for v in V]], M, False)
    for s in (-1, 1):
        x = s*.74; Ls = [(-1,-1), (1,-1), (1,-.72), (-.72,-.72), (-.72,1), (-1,1)]
        for f in (-1, 1): p.pipe('steel_dull', [(x,f*.150,.010), (x+R.uniform(-.004,.004),f*.082,.52), (x,f*.012,1.050)], .017, 6, 1, (1,0,0), sect=Ls)
        p.box('steel_dull', (.030,.320,.008), (x,0,.012), bevel=.002); p.box('steel_dull', (.026,.190,.006), (x,0,.330), bevel=.0015); p.cyl('steel_dull', .010, .050, (x,0,1.035), Y, 8, .002)
        for z in (.555,.905):
            for q in (-.045, .045): p.screw('nail', (x,(-.127 if z < .7 else -.079),z+q), (0,-1,0), .0110, .006, False, 6)
    # sandbag thrown over one foot
    bag = [(-.99,.02,.060),(-.95,.075,.070),(-.86,.105,.072),(-.74,.115,.082),(-.62,.110,.072),(-.53,.080,.064),(-.49,.025,.055)]
    p.grid('sack', [[(x+.010*math.sin(a*3), .012+.98*w*math.cos(a)*(1+.05*math.sin(a*5+x*30)), max(.004, .062+(h*.80)*math.sin(a))) for a in [2*pi*k/12 for k in range(12)]] for x, w, h in bag]); p.pipe('gear_rope', [(-.505,.012+.045*math.cos(a),.060+.040*math.sin(a)) for a in [2*pi*k/8 for k in range(8)]], .006, 5, 1, (1,0,0), closed=True, line=False)
    words(p, 'ink_flat', 'NL&P', .055, kit.xf((.10,-.0465,.905), (pi/2,0,0)), r=.0045) if False else None
def skip():
    p = G('Skip'); I = Matrix.Translation; RZ = lambda a: Matrix.Rotation(a, 4, 'Z'); hx, hy = .930, .550; z0, z1 = .150, 1.060; R = p.R
    for a, w, d, seed in ((0, 1.86, hy, 1), (pi, 1.86, hy, 2), (pi/2, 1.10, hx, 3), (-pi/2, 1.10, hx, 4)):
        p.frame = Matrix(); r = random.Random(seed); sp = [((r.uniform(-w*.4, w*.4),0,r.uniform(.15,.75)), r.uniform(.16,.30), (0,r.uniform(.020,.045),0)) for _ in range(4)]; sheet(p, 'skip_paint', w, z1-z0, RZ(a) @ I((0,-d,z0)), 14 if w > 1.5 else 9, 7, sp, line=False)
        for x in ([-.84,-.50,-.17,.17,.50,.84] if w > 1.5 else [-.46,0,.46]): p.frame = RZ(a) @ I((x,-d-.012,z0+.43)) @ Euler((0,r.uniform(-.012,.012),0)).to_matrix().to_4x4(); p.box('skip_paint', (.060,.036,.820), bevel=.012, line=False)
        p.frame = RZ(a); p.box('skip_paint', (w+.05,.050,.060), (0,-d-.008,z1-.020), bevel=.012); p.box('skip_paint', (w+.02,.045,.070), (0,-d-.004,z0+.020), bevel=.010)
    p.frame = Matrix(); a, b = hx-.05, hy-.05; Q = [(-a,-b),(a,-b),(a,b),(-a,b)]; V = [(x, y, z) for z in (z0+.02, z1-.01) for x, y in Q]      # the inside: dark walls and floor, facing inwards
    p.put(V, [(0,1,2,3)]+[(i, i+4, (i+1) % 4+4, (i+1) % 4) for i in range(4)], 'cast', [[(0,0),(1,0),(1,1),(0,1)]]*5, None, False)
    r = random.Random(1); sp = [((r.uniform(-1.86*.4, 1.86*.4),0,r.uniform(.15,.75)), r.uniform(.16,.30), (0,r.uniform(.020,.045),0)) for _ in range(4)]
    for c, x in zip('NL&P', (-.67,-.335,0,.335)):
        n = len(p.V); words(p, 'stencil_w', c, .200, FRONT(x,-hy-.011,.640), r=.0150); o = Vector((0,-hy-.004,z0))
        for i in range(n, len(p.V)): p.V[i] = dent(p.V[i]-o, sp)+o
    for s in (-1, 1):       # two lids, one of them not quite shut on a black sack
        tilt = -.004 if s < 0 else .15; p.frame = I((s*.470,.540,1.084)) @ Euler((-tilt,s*.008,0)).to_matrix().to_4x4()
        p.grid('lid', [[(x,y,z+.022*math.sin((x+.455)/.91*pi)*(1 if q else .6)) for y, z, q in ((.02,0,1),(-.30,.018,1),(-.70,.018,1),(-1.110,.0,1),(-1.120,-.030,1),(-1.095,-.030,0),(-.70,-.008,0),(-.30,-.008,0),(.02,-.022,0))] for x in (-.455,-.440,-.24,0,.24,.440,.455)])
        for x in (-.30, 0, .30): p.box('lid', (.040,.90,.016), (x,-.52,.036), bevel=.006)
        p.pipe('steel_dull', [(-.10,-1.118,-.010),(-.09,-1.150,-.006),(.09,-1.150,-.006),(.10,-1.118,-.010)], .008, 6, 1); p.frame = Matrix()
    p.cyl('steel_dull', .014, 1.84, (0,.560,1.092), XR, 8); [p.box('skip_paint', (.050,.040,.080), (x,.560,1.080), bevel=.008) for x in (-.90,-.02,.02,.90)]
    p.grid('rubber', [[(.42+.33*q*(math.cos(a)+.10*math.cos(a*3+t*4)), -.37+.21*q*(math.sin(a)+.12*math.sin(a*4+t*6)), 1.00+.165*t+.012*math.sin(a*5+t*9)) for a in [2*pi*k/14 for k in range(14)]] for t, q in ((0,.92),(.25,1.02),(.5,.93),(.75,.70),(.92,.40),(1.,.10))])
    for sx in (-1, 1):
        p.box('skip_paint', (.050,.620,.110), (sx*(hx+.022),0,.820), bevel=.010); p.box('ink_flat', (.052,.50,.060), (sx*(hx+.0225),0,.820), bevel=0, line=False)
        for sy in (-1, 1): x, y = sx*.78, sy*.42; p.plate('steel_dull', [(y-.055,.150),(y+.055,.150),(y+.018,.060),(y-.018,.060)], .070, x, .004); p.lathe('rubber', [(.040,-.024),(.076,-.022),(.080,-.012),(.080,.012),(.076,.022),(.040,.024)], 12, (x,y,.080), XR, line=False); p.cyl('steel_dull', .014, .086, (x,y,.080), XR, 6, line=False)
def stall():
    p = G('Stall'); R = p.R
    for x in (-1.15, 1.15):
        for y in (-.55, .55): h = 2.36 if y > 0 else 2.09; p.box('wood_dark', (.070,.066,h), (x,y,h/2), (R.uniform(-.008,.008),R.uniform(-.008,.008),0), .007); p.box('steel_dull', (.080,.076,.050), (x,y,.026), bevel=.003); p.pipe('gear_rope', [(x+.043*math.cos(a),y+.041*math.sin(a),(2.17 if y > 0 else 1.96)+.0085*a/(2*pi)*1.6) for a in [2*pi*k/6 for k in range(13)]], .0085, 4, 1, (0,1,0), line=False)
    for i in range(5): y = -.50+i*.250; board(p, 'wood_new' if i % 2 else 'wood_grey', 2.50, .238, .040, (R.uniform(-.012,.012),y,.870), (-pi/2,0,0), chips=1, bevel=.006, nails=[(s*1.15,q*.06) for s in (-1, 1) for q in (-1, 1)])
    for i in range(3): board(p, ('wood_dark','wood_new','wood_dark')[i], 2.42, .118, .022, (0,-.600,.785-i*.124), (0,R.uniform(-.006,.006),0), chips=1, bevel=.004, line=False, nails=[(s*1.16,q*.03) for s in (-1, 1) for q in (-1, 1)])
    for i in range(4): board(p, 'wood_dark', 2.32, .255, .026, (0,-.40+i*.268,.250), (-pi/2,0,0), chips=0, bevel=0)
    for s in (-1, 1): board(p, 'wood_dark', 1.30, .080, .026, (s*1.100,0,.560), (0,.60*s*0+.62,pi/2), chips=0, bevel=.004); p.box('wood_dark', (.045,1.18,.055), (s*1.15,0,2.030), (.115,0,0), .005)
    p.box('wood_dark', (2.44,.055,.075), (0,.55,2.300), bevel=.006); p.box('wood_dark', (2.44,.055,.075), (0,-.55,2.050), bevel=.006)
    # awning: one heavy cloth, sagging between the rails, holding water, hem scalloped and torn
    n = 18; rings = []; tags = []
    for i in range(n+1):
        x = -1.35+2.70*i/n; u = abs((x/1.15)); bay = math.sin(min(1, abs(math.fmod(abs(x), 1.15)/1.15))*pi); st = i/n*9; sc = abs(math.sin(st*pi))**.55
        def top(y): t = (y+.86)/1.62; return 2.075+.275*t-.075*math.sin(t*pi)*(.55+.45*bay)-.012*math.sin(x*9+y*5)-.05*max(0, u-1)
        ys = [.780,.560,.330,.080,-.180,-.440,-.680,-.860]; T = [(y, top(y)) for y in ys]; zf = T[-1][1]; w = .016*math.sin(x*13)+.010*math.sin(x*29+1); hem = zf-.105-.085*sc-(.0 if i not in (5, 14) else -.055); T += [(-.880+w*.4, zf-.060), (-.884+w, hem)]
        B = [(-.874+w, hem+.002), (-.866+w*.4, zf-.060), (-.848, zf-.012)]+[(y, z-.012) for y, z in T[-4::-1]][0:]; rings.append([(x,y,z) for y, z in T+B]); tags.append('awning_a' if int(st) % 2 else 'awning_b')
    p.sm = 1.2; p.grid('awning_b', rings, tags=tags[:-1]); p.sm = .95
    p.box('tarp', (.21,.165,.004), (-.62,-.30,2.090), (.16,.03,.2), 0, line=False)
    # wares: eels and flatfish on hooks, a rope of onions, sacks and a box below
    p.pipe('gear_rope', [(-1.13,-.52,2.00), (-.55,-.50,1.925), (0,-.50,1.905), (.60,-.50,1.930), (1.13,-.52,2.00)], .0060, 5, 2)
    for x, L, w in ((-.86,.34,.030), (-.70,.42,.026), (-.52,.30,.034), (.30,.36,.030), (.47,.28,.036), (.66,.40,.026)):
        z = 1.900 if abs(x) < .6 else 1.925; p.pipe('nail', [(x,-.50,z+.012),(x+.006,-.50,z-.020),(x,-.50,z-.045)], .0022, 4, 1, line=False); tw = R.uniform(-.8,.8); c, s = math.cos(tw), math.sin(tw)
        pr = [(0,.25),(.06,.75),(.18,1.0),(.55,.90),(.86,.30),(.90,.28),(1.,1.05)]; p.grid('fish', [[(x+c*w*q*math.cos(a)+.012*math.sin(t*4)-s*w*.42*(q if t < .9 else .12)*math.sin(a), -.50+s*w*q*math.cos(a)+c*w*.42*(q if t < .9 else .12)*math.sin(a), z-.040-L*t) for a in [2*pi*k/6 for k in range(6)]] for t, q in pr], line=False)
    for k in range(6): a = k*2.4; p.lathe('onion', [(.008,.036),(.030,.016),(.030,-.014),(.006,-.030)], 7, (-.10+.026*math.cos(a),-.50+.026*math.sin(a),1.845-k*.040), (R.uniform(-.5,.5),R.uniform(-.5,.5),0), line=False)
    for x, y, w, h, m in ((-.72,-.10,.20,.34,'sack'), (-.30,.12,.18,.28,'sack')): p.grid(m, [[(x+w*q*(math.cos(a)+.10*math.cos(a*3+x*9)), y+w*.85*q*(math.sin(a)+.08*math.sin(a*4)), .265+h*t) for a in [2*pi*k/8 for k in range(8)]] for t, q in ((0,.86),(.18,1.05),(.5,1.),(.78,.70),(.88,.34),(.94,.28),(1.05,.46))])
    p.frame = Matrix.Translation((.55,.02,.265)) @ Matrix.Rotation(.12, 4, 'Z')
    for s in (-1, 1):
        for i in range(2): p.box('wood_new', (.56,.014,.105), (0,s*.20,.060+i*.118), bevel=0); p.box('wood_grey', (.014,.40,.105), (s*.28,0,.060+i*.118), bevel=0)
    p.box('ink_flat', (.54,.38,.01), (0,0,.150), bevel=0, line=False); p.frame = Matrix()
    # price board on the skirt
    p.box('slateboard', (.340,.010,.200), (.68,-.622,.675), (0,.05,0), 0); words(p, 'chalk', 'EELS', .060, FRONT(.68,-.6285,.700), r=.0040); words(p, 'chalk', 'NO CREDIT', .024, FRONT(.68,-.6285,.630), r=.0018)
def make():
    small(); crate(); bin_(); bollard(); cabinet(); barrier(); skip(); stall(); ns = ['Ember','Tracer','TinA','TinB','TinC','Bottle','Plank','Crate','Bin','Bollard','Cabinet','Barrier','Skip','Stall']
    for k in ns: normals(PARTS[k])
    finish([([(k, (0,0,0))], .05 if k in ('Ember','TinA','TinB','TinC','Bottle','Plank') else .18 if k in ('Crate','Bin','Bollard') else .30) for k in ns]); print('props:', {k: (gk.COUNT[k], sum(gk.COUNT[k])) for k in ns})
    for k in ns:
        if sum(gk.COUNT[k]) > 3000: print(k, sorted(((n, *v) for n, v in gk.LOG[k].items()), key=lambda q: -q[1]-q[2])[:9])
        P = np.array([v[:] for v in PARTS[k].V]); print(k, 'size', np.round(P.min(0), 3), np.round(P.max(0), 3))

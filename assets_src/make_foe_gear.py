"""foe_gear.glb: what the seven other kinds carry and wear (docs/FOES.md). Our own models; only the Glazier's back pack is a scan
(Poly Haven, CC0: portable_generator, its pictures go to game/assets/real, outside git).
Grip at the origin, long axis along +Y here (= -Z in Godot), top +Z (= +Y in Godot).
    /opt/bl/bin/python assets_src/make_foe_gear.py"""
import sys, os, math; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), 'lib'))
import kit, bpy, bmesh, random
from mathutils import Vector, Matrix, Euler
from gearkit import *
import gearkit as gk
WEAR.update({'cast': 'cast_edge', 'steel_dull': 'steel_edge', 'foe_amber': 'foe_amber_e', 'foe_white': 'foe_white_e', 'foe_black': 'cast_edge', 'steel_edge': 'steel_hi', 'brass': 'brass_hi', 'skip_edge': 'steel_edge'})
FW = (-pi/2, 0, 0); SIDE = (0, pi/2, 0)            # turn a thing that stands along Z so it points forward (+Y), or right (+X)
def ring(k, r, z=0., a0=0.): return [(r*math.cos(a0+2*pi*i/k), r*math.sin(a0+2*pi*i/k), z) for i in range(k)]
def patch(g, m, P, line=False):
    """Skin over a grid of points, open; picture in metres."""
    g.grid(m, P, closed=False, caps=False, line=line)
def sun(g, M, r, m='foe_amber', rays=12, on=None, h=.0025):
    """Noonday's disc: a ring, a full round and wedge rays. on: function(x, z) -> point on a bent surface, else flat in the XY plane of M."""
    f = (lambda x, y, k: Vector(on(x, y, k))) if on else (lambda x, y, k: M @ Vector((x, y, k)))
    n = 28; V = [f(0, 0, h)]+[f(r*.50*math.cos(2*pi*i/n), r*.50*math.sin(2*pi*i/n), h) for i in range(n)]; g.put(V, [[0, 1+i, 1+(i+1) % n] for i in range(n)], m, [[(V[j].x, V[j].z) for j in (0, 1+i, 1+(i+1) % n)] for i in range(n)], None, False)
    for i in range(rays):
        a = 2*pi*i/rays; w = pi/rays*.62; q = [(r*.60, a-w), (r, a-w*.45), (r, a+w*.45), (r*.60, a+w)]; V = [f(R*math.cos(b), R*math.sin(b), h) for R, b in q]; g.put(V, [[0, 1, 2, 3]], m, [[(v.x, v.z) for v in V]], None, False)
def rivets(g, pts, n, r=.007, m='steel_dull'):
    for p in pts: g.screw(m, p, n, r, r*.55, False, 7)
def knurl(g, m, r, a, b, n=10, ribs=7):
    """Ribbed rubber or cord grip along +Y from a to b."""
    L = b-a; prof = [(r*.8, a)]
    for i in range(ribs): z = a+L*(i+.12)/ribs; prof += [(r*.90, z), (r*1.04, z+L*.22/ribs), (r*1.04, z+L*.58/ribs), (r*.90, z+L*.80/ribs)]
    g.lathe(m, prof+[(r*.8, b)], n, (0, 0, 0), FW)

# ------------------------------------------------------------------ Bulwark: a door of steel, a slit to look through, a short club
def shield():
    g = G('Shield'); W, LO, HI, Y = .43, -.88, .74, .125; SL = (.17, .43, .51); R = random.Random(4)
    dents = [((-.20, .10), .16, .016), ((.24, -.34), .13, .013), ((.10, .27), .09, .008), ((-.28, -.62), .12, .012), ((.31, .60), .10, .010), ((-.02, -.10), .10, .007), ((-.33, .42), .07, .007)]
    def at(x, z, h=0.):
        y = Y-.62*x*x+h; a = max(0, z-.62)/.12
        for (cx, cz), r, d in dents: q = math.hypot(x-cx, z-cz)/r; y -= d*(1-q*q)**2 if q < 1 else 0
        return (x, y-.02*a*a, z)
    def edge(z):           # corners cut off
        return W-max(0, z-(HI-.09))*.9-max(0, (LO+.07)-z)*.9
    xs = sorted({round(-1+2*i/16, 4) for i in range(17)}); zs = sorted({round(LO+(HI-LO)*i/26, 4) for i in range(27)}|{SL[1], SL[2], HI-.09, LO+.07})
    def sheet(h, m, flip):
        V = []; F_ = []; U = []; T = []; k = len(xs)
        for z in zs:
            for x in xs: X = x*edge(z); X = math.copysign(SL[0], X) if SL[1]-1e-6 <= z <= SL[2]+1e-6 and abs(abs(X)-SL[0]) < .027 else X; V.append(at(X, z, h))
        for i in range(len(zs)-1):
            for j in range(k-1):
                q = [i*k+j, i*k+j+1, (i+1)*k+j+1, (i+1)*k+j]; cx = sum(V[a][0] for a in q)/4; cz = sum(V[a][2] for a in q)/4
                if abs(cx) < SL[0] and SL[1] < cz < SL[2]: continue
                q = q if flip else q[::-1]; F_.append(q); U.append([(V[a][0], V[a][2]) for a in q]); T.append('foe_white' if (not flip and cz < LO+.16) else m)
        g.put(V, F_, T, U, None, None if not flip else True)
    sheet(.004, 'foe_black', False); sheet(-.004, 'steel_dull', True)
    for i in range(7):     # warning stripes over the foot
        a = -.42+i*.14; P = [(a, LO+.012), (a+.07, LO+.012), (a+.13, LO+.15), (a+.06, LO+.15)]; P = [(max(-edge(z)+.005, min(edge(z)-.005, x)), z) for x, z in P]; g.put([at(x, z, .0062) for x, z in P], [[3, 2, 1, 0]], 'foe_amber', [[(x, z) for x, z in P[::-1]]], None, False)
    rim = [(-W, LO+.07), (-W+.063, LO), (W-.063, LO), (W, LO+.07), (W, HI-.09), (W-.081, HI), (-W+.081, HI), (-W, HI-.09)]; P = []
    for a, b in zip(rim, rim[1:]+rim[:1]):
        n = max(1, int(math.dist(a, b)/.16)); P += [at(a[0]+(b[0]-a[0])*i/n, a[1]+(b[1]-a[1])*i/n) for i in range(n)]
    g.pipe('steel_dull', P, .0125, 6, 1, sect=[(-1, -1), (1, -1), (1.15, 0), (1, 1), (-1, 1), (-1.15, 0)], closed=True)
    # frame round the slit, thick glass, a bolted hood over it
    x, a, b = SL
    for z, h in ((a-.016, .034), (b+.016, .034)): g.box('steel_dull', (2*x+.09, .022, h), (0, Y+.008, z), bevel=.004)
    for s in (-1, 1): g.box('steel_dull', (.036, .022, b-a), (s*(x+.026), Y-.006, (a+b)/2), bevel=.004)
    g.box('glass_dark', (2*x+.02, .010, b-a+.01), (0, Y-.012, (a+b)/2), bevel=0, line=False)
    for s in (-.055, .055): g.box('steel_dull', (.008, .012, b-a), (s, Y+.006, (a+b)/2), bevel=.001)
    g.box('steel_dull', (2*x+.10, .055, .007), (0, Y+.034, b+.036), (.35, 0, 0), .002)
    rivets(g, [(s*k*(x+.03)/2, Y+.020, z) for s in (-1, 1) for k in (.35, 1.1, 1.95) for z in (a-.016, b+.016)], (0, 1, 0), .006)
    # straps of steel across, riveted
    for z in (-.44, .33):
        P = [[at(-W+.02+(2*W-.04)*i/12, z+q, .012 if abs(q) < .02 else .005) for i in range(13)] for q in (-.028, -.022, .022, .028)][::-1]; patch(g, 'cast', P, None); rivets(g, [at(-W+.05+(2*W-.10)*i/7, z, .012) for i in range(8)], (0, 1, 0), .0075)
    sun(g, None, .205, on=lambda u, v, h: at(-u, -.055+v, .0065+h))
    n = len(g.V); g.strokes('foe_white', 'NOONDAY', .085, Matrix(), .0082)
    for i in range(n, len(g.V)): v = g.V[i]; g.V[i] = Vector(at(-v.x, -.365+v.y, .0082))
    # behind: ribs, a padded forearm rest, the grip at the origin
    for x in (-.24, .24): g.box('cast', (.034, .020, 1.40), (x, Y-.62*x*x-.016, -.07), bevel=.003)
    g.cyl('rubber', .017, .125, (0, 0, 0), SIDE, 10, .003)
    for s in (-1, 1): g.pipe('steel_dull', [(s*.066, 0, 0), (s*.082, .012, 0), (s*.088, .060, 0), (s*.088, .110, 0)], .0085, 6, 2); g.box('steel_dull', (.05, .008, .06), (s*.088, .112, 0), bevel=.002)
    g.box('leather', (.13, .022, .16), (-.17, .070, .02), (0, 0, .12), .008); g.pipe('strap_man', [(-.235, .075, .02), (-.235, .0, .02), (-.17, -.045, .02), (-.105, .0, .02), (-.105, .075, .02)], .024, 4, 3, sect=[(-.13, -1), (.13, -1), (.13, 1), (-.13, 1)])
def club():
    g = G('Club'); knurl(g, 'rubber', .0185, -.075, .085); g.lathe('cast', [(.012, -.092), (.022, -.090), (.024, -.080), (.020, -.072)], 12, rot=FW); g.lathe('brass', [(.024, .084), (.027, .088), (.027, .096), (.021, .102)], 12, rot=FW)
    g.lathe('grip', [(.0190, .100), (.0205, .16), (.0235, .30), (.0262, .40), (.0262, .455)], 12, rot=FW, caps=False)
    for y in (.215, .245): g.lathe('steel_dull', [(.0215, y-.006), (.0245, y-.004), (.0245, y+.004), (.0220, y+.006)], 12, rot=FW)
    g.lathe('foe_amber', [(.0225, .262), (.0245, .264), (.0252, .300), (.0238, .302)], 12, rot=FW)
    g.lathe('cast', [(.0262, .400), (.0305, .404), (.0320, .430), (.0320, .492), (.0285, .508), (.012, .514)], 12, rot=FW)
    for k in range(6):
        for y in (.425, .475): a = k*pi/3+(y > .45)*.5; g.screw('steel_edge', (.032*math.cos(a), y, .032*math.sin(a)), (math.cos(a), 0, math.sin(a)), .0085, .007, False, 6)
    g.pipe('leather', [(0, -.086, .0), (.018, -.13, -.02), (.034, -.17, -.06), (.010, -.175, -.10), (-.018, -.15, -.07), (-.006, -.10, -.02)], .0032, 4, 3, line=False)

# ------------------------------------------------------------------ Lineman: 2.6 m of insulated pole and a hook
def pole():
    g = G('Pole'); A, E = -.55, 1.72; r = .0165
    g.lathe('foe_amber', [(r, A+.03), (r, .55), (r*.98, 1.2), (r*.94, E)], 10, rot=FW, caps=False)
    for y in (.62, .98, 1.30): g.lathe('foe_white', [(r*1.02, y), (r*1.06, y+.002), (r*1.06, y+.042), (r*1.02, y+.044)], 10, rot=FW, line=False)
    g.lathe('rubber', [(.013, A-.01), (.022, A-.004), (.024, A+.02), (.024, A+.05), (.019, A+.056)], 10, rot=FW); knurl(g, 'rubber', .0215, -.13, .13, 10, 8); knurl(g, 'rubber', .0205, .28, .50, 10, 7)
    # the insulator: glazed sheds between brass caps
    g.lathe('brass', [(.017, E-.03), (.026, E-.026), (.028, E), (.022, E+.008)], 12, rot=FW); prof = [(.018, E+.004)]
    for i in range(4): y = E+.010+i*.026; prof += [(.019, y), (.043-.002*i, y+.006), (.045-.002*i, y+.011), (.024, y+.017), (.019, y+.022)]
    g.lathe('ceramic', prof, 16, rot=FW, caps=False); y = E+.114; g.lathe('brass', [(.020, y-.002), (.027, y+.002), (.027, y+.030), (.018, y+.040), (.0155, y+.085)], 12, rot=FW)
    # forged head: spike and a hook that turns back; flat section, bright on the inside where the rope and wire run
    y += .06; g.pipe('steel_edge', [(0, y, 0), (0, y+.06, 0), (0, y+.12, .002), (0, 2.05, .0)], [.0135, .012, .009, .0012], 6, 2)
    q = [(0, y+.004, -.004), (0, y+.050, -.020), (0, y+.100, -.058), (0, y+.118, -.110), (0, y+.090, -.158), (0, y+.036, -.176), (0, y-.018, -.160), (0, y-.052, -.128)]
    g.pipe('steel_edge', q, [.0135, .0132, .0125, .0118, .0108, .0095, .0070, .0010], 6, 3, sect=[(-.75, -1), (.75, -1), (1.0, 0), (.75, 1), (-.75, 1), (-1.0, 0)])
    for k in range(5): g.pipe('gear_rope', [(.0*math.cos(a)+.0215*math.cos(a), E-.075+k*.0085+.0085*a/(2*pi), .0215*math.sin(a)) for a in [2*pi*i/8 for i in range(9)]], .0048, 4, 1, line=False)
    g.box('steel_dull', (.012, .05, .010), (0, E-.10, .022), bevel=.002); g.pipe('gear_rope', [(.02, E-.07, 0), (.034, E-.11, -.05), (.020, E-.12, -.12), (.028, E-.115, -.17)], .0042, 4, 3, line=False)

# ------------------------------------------------------------------ Glazier: the lamp, held by a rear handle and a bar under the front; the pack on his back
def lamp():
    g = G('GlazierLamp'); X, Y0, Y1, Z0, Z1 = .21, .135, .345, -.05, .31; C = (Z0+Z1)/2; H = Z1-Z0
    g.box('foe_white', (2*X, Y1-Y0-.05, H), (0, (Y0+Y1)/2+.012, C), bevel=.010); g.box('foe_black', (2*X-.07, .05, H-.07), (0, Y0+.012, C), bevel=.012)
    for i in range(9): x = -.128+i*.032; g.box('cast', (.007, .055, H-.11), (x, Y0-.018, C), bevel=.0015)
    # front frame, a black field with nine lenses, and the wire over them
    for z in (Z0+.011, Z1-.011): g.box('foe_black', (2*X+.022, .040, .034), (0, Y1, z), bevel=.005)
    for s in (-1, 1): g.box('foe_black', (.034, .040, H-.044), (s*(X-.006), Y1, C), bevel=.005)
    g.box('cast', (2*X-.03, .01, H-.03), (0, Y1-.013, C), bevel=0, line=False); p = .1165; q = .1010
    for i in range(3):
        for j in range(3):
            x = (i-1)*p; z = C+(j-1)*q; k = 14
            g.lathe('steel_hi', [(.0485, 0), (.0500, .008), (.0460, .010), (.0410, .001)], k, (x, Y1-.006, z), FW, line=False, caps=False); g.lathe('glow_flood', [(.0425, .000), (.0400, .009), (.029, .016), (.014, .020), (.004, .021)], k, (x, Y1-.007, z), FW, line=False)
    for z in (C-.05, C+.05): g.pipe('steel_dull', [(-X+.02, Y1+.022, z), (X-.02, Y1+.022, z)], .0032, 5, 1, line=False)
    for x in (-.058, .058): g.pipe('steel_dull', [(x, Y1+.022, Z0+.02), (x, Y1+.022, Z1-.02)], .0032, 5, 1, line=False)
    # shutters: they make the square even bigger when seen from the front
    for s in (-1, 1): g.box('foe_black', (.0045, .100, H-.03), (s*(X+.030), Y1+.058, C), (0, 0, -s*.55), .0015); [g.cyl('steel_dull', .006, .05, (s*(X+.008), Y1+.016, C+d), (0, 0, 0), 6) for d in (-.11, .11)]
    g.box('foe_black', (2*X-.03, .115, .0045), (0, Y1+.066, Z1+.026), (.42, 0, 0), .0015); [g.cyl('steel_dull', .006, .05, (d, Y1+.014, Z1+.004), SIDE, 6) for d in (-.13, .13)]
    # handles: D-grip behind (origin), bar under the front, carrying eyes for the strap
    g.lathe('rubber', [(.012, -.062), (.0165, -.058), (.0165, .058), (.012, .062)], 10); [g.pipe('steel_dull', [(0, 0, s*.056), (0, .012, s*.074), (0, .060, s*.080), (0, .118, s*.066+.03)], .0085, 6, 2) for s in (-1, 1)]; g.box('steel_dull', (.05, .012, .20), (0, .112, .03), bevel=.003); g.box('hazard', (.010, .016, .024), (0, .020, .040), bevel=.003, line=False)
    g.lathe('rubber', [(.011, -.085), (.0155, -.080), (.0155, .080), (.011, .085)], 10, (0, .285, Z0-.044), SIDE); [g.pipe('steel_dull', [(s*.080, .285, Z0-.044), (s*.100, .285, Z0-.040), (s*.106, .285, Z0+.004)], .008, 6, 2) for s in (-1, 1)]
    for s in (-1, 1): g.box('steel_dull', (.016, .045, .045), (s*(X+.004), .20, Z1-.05), bevel=.003); g.pipe('steel_dull', [(s*(X+.016), .20+.022*math.cos(a), Z1-.05+.022*math.sin(a)) for a in [2*pi*i/8 for i in range(8)]], .0035, 5, 1, closed=True, line=False)
    for s in (-1, 1): rivets(g, [(s*(X-.02), Y1+.020, z) for z in (Z0+.011, C, Z1-.011)], (0, 1, 0), .005)
    g.box('foe_amber', (.16, .004, .05), (0, Y0+.001-.018, Z1-.012), bevel=0, line=False); sun(g, Matrix.Translation((-X-.0012, .235, C+.02)) @ Matrix.Rotation(-pi/2, 4, 'Y') @ Matrix.Rotation(0, 4, 'X'), .075, h=.0012); sun(g, Matrix.Translation((X+.0012, .235, C+.02)) @ Matrix.Rotation(pi/2, 4, 'Y'), .075, h=.0012)
    g.pipe('rubber', [(.10, Y0-.01, Z0+.05), (.115, Y0-.07, Z0+.02), (.12, Y0-.12, Z0-.05), (.115, Y0-.15, Z0-.13)], .0085, 6, 3)

# ------------------------------------------------------------------ Fuseman: a charge like a fat tin with a burning tip; the belt that holds more of them
def charge_body(g, M, lit=True, s=1., n=12):
    keep = g.frame; g.frame = keep @ M @ Matrix.Scale(s, 4)
    g.lathe('foe_amber', [(.036, -.062), (.041, -.058), (.041, -.022)], n, caps=True, tags=['cast', 'foe_amber']); g.lathe('glow_fuse' if lit else 'foe_white', [(.0385, -.0225), (.0385, .0005)], n, line=False, caps=False); g.lathe('foe_amber', [(.041, .000), (.041, .046), (.036, .056), (.022, .060)], n, tags=['foe_amber', 'foe_amber_e', 'cast'])
    for z in (-.022, .0): g.lathe('steel_dull', [(.0405, z-.004), (.0435, z-.002), (.0435, z+.002), (.0405, z+.004)], n, caps=False)
    for k in range(4): a = k*pi/2+.4; g.box('steel_dull', (.006, .006, .026), (.0415*math.cos(a), .0415*math.sin(a), -.011), (0, 0, a), .001, line=False)
    g.lathe('brass', [(.018, .058), (.018, .068), (.011, .072), (.009, .084)], 8); g.pipe('gear_rope', [(0, 0, .080), (.004, .002, .095), (.012, 0, .108)], .0038, 5, 2, line=False)
    if lit: g.lathe('glow_fuse', [(.002, -.008), (.007, -.002), (.0062, .007), (.001, .018)], 7, (.0135, 0, .112), (0, .5, 0), line=False)
    g.frame = keep
def charge(): g = G('Charge'); charge_body(g, Matrix.Rotation(-pi/2, 4, 'X'), True, 1.12, 18); g.strokes('foe_white', 'IX', .020, Matrix.Translation((0, .032, .0465)) @ Matrix.Rotation(pi, 4, 'Z'), .0018)
BELT = (.262, .205, .06)
def belt(rx=None, ry=None, cy=None):
    """Round his waist: origin in the middle of the ring, front +Y."""
    rx, ry, cy = rx or BELT[0], ry or BELT[1], 0; g = G('Belt'); n = 26; q = lambda a, o: ((rx+o)*math.sin(a), cy+(ry+o)*math.cos(a)); dz = lambda a: -.016*math.cos(a)
    P = [[(*q(2*pi*i/n, o), z+dz(2*pi*i/n)) for i in range(n)] for o, z in ((0, -.030), (.008, -.029), (.008, .029), (0, .030))]; g.grid('leather', P, True, False)
    put = lambda a, o, z: Matrix.Translation((*q(a, o), z+dz(a))) @ Matrix.Rotation(-a, 4, 'Z')
    g.frame = put(0, .010, 0); g.box('brass', (.075, .010, .062), bevel=.003); g.box('leather', (.046, .012, .036), bevel=.001, line=False); g.box('brass', (.008, .014, .044), bevel=.002, line=False)
    for k, a in enumerate((.62, 1.12, -.62, -1.12)):
        g.frame = Matrix(); charge_body(g, put(a, .050, .010), False, .92, 10); g.frame = put(a, .050, 0)
        g.frame = put(a, .012, -.0); g.box('leather', (.085, .008, .085), bevel=.002, line=False); g.frame = put(a, .050, -.02); g.lathe('strap_man', [(.0405, -.012), (.0425, -.010), (.0425, .010), (.0405, .012)], 10, caps=False, line=False); g.frame = Matrix()
    for k, a in enumerate((1.55, 1.75, 1.95, 2.15, -1.55, -1.75, -1.95, -2.15)):      # hand flares: paper tubes with a striking cap
        g.frame = put(a, .024, -.005) @ Matrix.Rotation(.06*(-1)**k, 4, 'Y'); g.lathe('foe_amber' if k % 2 else 'label_red', [(.0135, -.085), (.0145, -.083), (.0145, .070)], 8, caps=True); g.lathe('foe_white', [(.0160, .066), (.0160, .094), (.0125, .099)], 8); g.box('strap_man', (.036, .032, .020), (0, 0, -.004), bevel=.002, line=False)
    g.frame = put(pi, .030, 0); g.box('leather', (.15, .055, .115), (0, 0, -.015), bevel=.010); g.box('leather', (.156, .060, .045), (0, .002, .035), bevel=.008); g.cyl('brass', .008, .006, (0, .034, .014), FW, 8, line=False); g.frame = Matrix()

# ------------------------------------------------------------------ Ticker: key and blades
def key():
    g = G('Key'); B = (pi/2, 0, 0)                          # sticks out of his back: along -Y
    g.lathe('cast', [(.046, -.014), (.050, -.006), (.050, .006), (.040, .014), (.026, .018)], 14, rot=B); [g.screw('brass_hi', (.039*math.cos(a), -.012, .039*math.sin(a)), (0, -1, 0), .005, .003, True, 6) for a in (.5, 2.07, 3.64, 5.21)]
    g.lathe('brass', [(.015, .012), (.015, .030), (.021, .034), (.021, .044), (.0125, .050), (.0125, .112), (.020, .118), (.020, .150), (.013, .158), (.006, .166)], 12, rot=B); g.box('brass', (.030, .030, .030), (0, -.134, 0), bevel=.005)
    for s in (-1, 1):       # the two wings: flat, pierced, worn bright where fingers would turn them
        n = 20; o = lambda R, q: [(s*(.080+(.064+R)*math.cos(a)), (.058+R)*math.sin(a)) for a in [2*pi*i/n for i in range(n)]]; c, t = math.cos(.65), math.sin(.65)*s
        L = [[(x, -.134+y*c-z*t, z*c+y*t) for x, z in o(R, 0)] for R, y in ((-.022, -.0052), (-.019, -.0082), (-.003, -.0082), (0, -.0050), (0, .0050), (-.003, .0082), (-.019, .0082), (-.022, .0052), (-.022, -.0052))]; g.grid('brass', L if s > 0 else [r[::-1] for r in L], True, False, tags=['brass_hi', 'brass', 'brass_hi', 'brass_hi', 'brass_hi', 'brass', 'brass_hi', 'brass'])
def blade():
    g = G('Blade'); knurl(g, 'rubber', .0155, -.055, .055, 8, 6); g.lathe('cast', [(.010, -.078), (.019, -.074), (.019, -.060), (.014, -.054)], 8, rot=FW); g.box('cast', (.018, .022, .075), (0, .066, .002), bevel=.004)
    # a ground clock spring: thick back, bright edge, notched like an escapement
    O = [(.072, .018), (.20, .026), (.33, .030), (.43, .022), (.50, -.008), (.455, -.020), (.36, -.030), (.24, -.031), (.12, -.026), (.072, -.018)]; back = .0042
    bm = bmesh.new(); V = {}
    def v(x, y, z): k = (round(x, 5), round(y, 5), round(z, 5)); V.setdefault(k, None); V[k] = V[k] or bm.verts.new((x, y, z)); return V[k]
    st = [(.072, .018, -.018, -.008), (.13, .021, -.027, -.010), (.20, .026, -.031, -.011), (.27, .029, -.031, -.011), (.34, .030, -.030, -.010), (.41, .025, -.025, -.008), (.46, .012, -.019, -.007), (.502, -.012, -.0125, -.0122)]
    for a, b in zip(st, st[1:]):
        for s in (-1, 1): f = lambda q: (v(s*back/2, q[0], q[1]), v(s*back/2, q[0], q[3]), v(0, q[0], q[2])); A_, B_ = f(a), f(b); bm.faces.new([A_[0], B_[0], B_[1], A_[1]]); bm.faces.new([A_[1], B_[1], B_[2], A_[2]])
        bm.faces.new([v(-back/2, a[0], a[1]), v(-back/2, b[0], b[1]), v(back/2, b[0], b[1]), v(back/2, a[0], a[1])])
    g.bm(bm, 'steel_edge', None, 0)
    for i in range(4): g.box('cast', (.0062, .010, .011), (0, .125+i*.028, .0205+.0013*i), (.5, 0, 0), 0, line=False)
    g.box('foe_amber', (.0050, .060, .013), (0, .285, .012), bevel=0, line=False); g.lathe('brass', [(.008, -.006), (.008, .006)], 8, (0, .095, 0), SIDE, line=False)

# ------------------------------------------------------------------ Stoker: the door of his fire. Origin in its middle, faces +Y, hinges at -X
DOOR = (.30, .27)
def door():
    g = G('BoilerDoor'); W, H = DOOR; cx = 0; n = 20
    sq = lambda r, o: [(cx+math.copysign(abs(math.cos(a))**.55, math.cos(a))*(W/2+o)*r, math.copysign(abs(math.sin(a))**.55, math.sin(a))*(H/2+o)*r) for a in [2*pi*(i+.5)/n for i in range(n)]]
    f = lambda P, y: [(x, y, z) for x, z in P]
    g.grid('cast', [f(sq(1, -.03), .010), f(sq(1, -.010), .012), f(sq(1, 0), .008), f(sq(1, 0), -.012), f(sq(1, -.03), -.014)][::-1], True, False)   # rim
    for i in range(6):                                                                                                                                # grate bars with the glow between them
        z = -H/2+.045+i*(H-.09)/5; w = W-.055 if 0 < i < 5 else W-.075; g.box('cast', (w, .022, .021), (cx, -.001, z), (.35, 0, 0), .004)
    g.box('cast', (.030, .026, H-.05), (cx-.052, .004, 0), bevel=.005); g.box('cast', (.030, .026, H-.05), (cx+.052, .004, 0), bevel=.005)
    for z in (-.085, .085):
        g.cyl('steel_dull', .0125, .052, (-W/2-.012, .006, z), n=10, bevel=.002); g.box('cast', (.120, .012, .030), (-W/2+.052, .017, z), bevel=.004); rivets(g, [(-W/2+.033, .023, z), (-W/2+.093, .023, z)], (0, 1, 0), .008)
    g.box('steel_dull', (.050, .014, .030), (cx+W/2-.030, .018, 0), bevel=.004); g.pipe('steel_edge', [(cx+W/2-.030, .024, .0), (cx+W/2-.026, .050, -.004), (cx+W/2-.020, .056, -.045), (cx+W/2-.022, .056, -.085)], [.008, .008, .009, .011], 7, 3)
    sun(g, Matrix.Translation((cx, .0175, 0)) @ Matrix.Rotation(-pi/2, 4, 'X'), .078, 'brass_hi', 10, h=.004); g.lathe('cast', [(.050, -.004), (.050, .016), (.044, .020)], 18, (cx, 0, 0), FW)
    g.box('foe_amber', (W-.12, .004, .016), (cx, .0125, H/2-.012), bevel=0, line=False)

# ------------------------------------------------------------------ Foreman: heavy six-shot pistol, cane, whistle, shoulder lamps
def pistol():
    g = G('Pistol'); Z = .062
    grip = [(.018, .038), (.030, .020), (.020, -.010), (.004, -.045), (-.006, -.082), (-.040, -.090), (-.052, -.074), (-.040, -.035), (-.030, -.002), (-.034, .030), (-.022, .046)]
    g.plate('grip', grip, .030, bevel=.007, seg=2); g.plate('steel_dull', [(y*.99, z*.99) for y, z in grip], .012, bevel=.001)
    for s in (-1, 1): g.screw('brass_hi', (s*.0152, -.012, -.018), (s, 0, 0), .009, .003, False, 12)
    g.plate('gunmetal', [(-.040, .038), (-.046, .060), (-.034, .078), (-.010, .092), (.092, .092), (.092, .020), (.030, .018), (.018, .030)], .023, bevel=.003)
    g.lathe('steel_dull', [(.020, -.029), (.0285, -.026), (.0285, .024), (.026, .029), (.012, .031)], 18, (0, .040, Z), FW)                                # the drum, six flutes
    for k in range(6): a = k*pi/3+pi/6; g.box('ink_flat', (.0085, .036, .0045), (.0282*math.cos(a), .052, Z+.0282*math.sin(a)), (0, -a+pi/2, 0), .0015, line=False); a -= pi/6; g.cyl('brass_hi', .0072, .003, (.018*math.cos(a), .0095, Z+.018*math.sin(a)), FW, 8, line=False)
    o = [(math.cos(pi/8+k*pi/4)*1.08, math.sin(pi/8+k*pi/4)*1.08) for k in range(8)]
    g.pipe('gunmetal', [(0, .085, Z+.018), (0, .300, Z+.018)], .0158, 8, 1, sect=o); g.cyl('ink_flat', .0092, .004, (0, .2995, Z+.018), FW, 10, line=False); g.cyl('steel_edge', .0135, .010, (0, .299, Z+.018), FW, 12, line=False); g.cyl('ink_flat', .0088, .012, (0, .3002, Z+.018), FW, 10, line=False)
    g.cyl('steel_dull', .0070, .115, (0, .150, Z-.010), FW, 8, .001); g.box('gunmetal', (.012, .016, .030), (0, .205, Z+.002), bevel=.002); g.box('gunmetal', (.0075, .205, .008), (0, .190, Z+.036), bevel=.001)
    g.plate('steel_edge', [(.270, .098), (.292, .098), (.290, .114), (.284, .114)], .0045, bevel=.0006); g.box('gunmetal', (.013, .012, .009), (0, -.004, .095), bevel=.001)
    g.plate('steel_edge', [(-.032, .066), (-.050, .088), (-.062, .092), (-.060, .100), (-.036, .100), (-.018, .078)], .0095, bevel=.0015); g.pipe('gunmetal', [(0, .020, .022), (0, .020, -.006), (0, .040, -.017), (0, .064, -.008), (0, .072, .020)], .0042, 6, 3); g.pipe('steel_edge', [(0, .044, .022), (0, .040, .006), (0, .046, -.008)], [.0045, .0035, .0025], 5, 2, line=False)
    g.box('foe_amber', (.0240, .012, .012), (0, .100, Z+.018), bevel=0, line=False); g.pipe('steel_dull', [(.008*math.cos(a), -.050+.0, -.098+.009*math.sin(a)) for a in [2*pi*i/8 for i in range(8)]], .0020, 4, 1, closed=True, line=False)
def cane():
    g = G('Cane'); g.lathe('foe_black', [(.0125, -.045), (.0130, .10), (.0118, .45), (.0098, .800)], 10, rot=FW, caps=False)
    g.lathe('brass', [(.0142, .062), (.0165, .066), (.0165, .094), (.0142, .098)], 12, rot=FW); g.lathe('brass', [(.0110, .775), (.0128, .779), (.0120, .845), (.0085, .850), (.0060, .862)], 10, rot=FW); g.lathe('foe_amber', [(.0132, .110), (.0137, .112), (.0135, .150), (.0130, .152)], 10, rot=FW, line=False)
    g.lathe('brass', [(.013, .040), (.016, .044), (.018, .054), (.030, .062), (.034, .076), (.031, .092), (.020, .102), (.006, .105)], 14, rot=(pi/2, 0, 0)); [g.box('brass_hi', (.006, .020, .011), (.033*math.cos(a), -.076, .033*math.sin(a)), (0, -a, 0), .002, line=False) for a in [2*pi*i/12 for i in range(12)]]
    g.pipe('leather', [(0, .055, .014), (.012, .02, .030), (.020, -.03, .010), (.010, -.02, -.05), (-.010, .01, -.06), (-.012, .045, -.012)], .0025, 4, 3, line=False)
def whistle():
    g = G('Whistle'); g.cyl('brass', .0125, .019, (0, 0, 0), SIDE, 16, .0012); g.plate('brass', [(.0, .0125), (.040, .0110), (.042, .0050), (.010, .0030), (.0, .0)], .0165, bevel=.0010); g.box('ink_flat', (.012, .0055, .003), (0, .011, .0112), bevel=0, line=False); g.cyl('ink_flat', .0032, .0195, (0, 0, 0), SIDE, 8, line=False)
    g.pipe('steel_edge', [(0, -.0165+.006*math.cos(a), .006*math.sin(a)) for a in [2*pi*i/8 for i in range(8)]], .0012, 4, 1, closed=True, line=False)
    g.pipe('gear_rope', [(0, -.021, 0), (.004, -.035, -.004), (.012, -.050, -.022), (.010, -.052, -.050), (-.004, -.040, -.080), (-.010, -.030, -.110)], .0018, 5, 3, line=False)
def shoulderlamp():
    g = G('ShoulderLamp'); g.box('foe_black', (.074, .190, .018), (0, 0, .009), bevel=.004)
    q = [(math.cos(a), math.sin(a)) for a in [pi*i/8 for i in range(9)]]; Y = [-.074, -.066, -.040, -.036, -.014, -.010, .010, .014, .036, .040, .066, .074]; R = [.80, .94, .96, .90, .90, .96, .96, .90, .90, .96, .94, .80]
    g.grid('glow_amber', [[(.030*r*c, y, .017+.046*r*s) for c, s in q] for y, r in zip(Y, R)], True, True, line=False)
    for s in (-1, 1): g.box('foe_black', (.070, .018, .058), (0, s*.083, .036), bevel=.008); rivets(g, [(d, s*.0925, .036) for d in (-.02, .02)], (0, s, 0), .004)
    for y in (-.0385, .0385): g.pipe('steel_dull', [(-.036, y, .014), (-.036, y, .040), (-.022, y, .064), (0, y, .071), (.022, y, .064), (.036, y, .040), (.036, y, .014)], .0030, 5, 2, line=None)
    g.pipe('steel_dull', [(0, -.080, .0715), (0, .080, .0715)], .0030, 5, 1); g.pipe('rubber', [(.02, -.09, .012), (.026, -.115, .004), (.024, -.14, -.02)], .005, 5, 2)

def pack():
    """The Glazier's power: a small generator set, turned on its side and strapped on. Back plate at Y = 0, everything behind it (-Y)."""
    import make_real as mr
    i = 'portable_generator'; g = mr.fetch(i); had = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=g); bpy.context.view_layer.update(); new = [o for o in bpy.data.objects if o not in had]; bm = bmesh.new(); uvl = bm.loops.layers.uv.new('UVMap'); mats = []
    for o in [o for o in new if o.type == 'MESH']:
        me = o.data; M = o.matrix_world; vs = [bm.verts.new(M @ v.co) for v in me.vertices]; uv = me.uv_layers.active.data
        for p in me.polygons:
            m = me.materials[p.material_index].name.split('.')[0]
            if m not in mats: mats.append(m)
            try: f = bm.faces.new([vs[v] for v in p.vertices])
            except ValueError: continue
            f.material_index = mats.index(m)
            for l, k in zip(f.loops, p.loop_indices): l[uvl].uv = uv[k].uv
    for o in new: bpy.data.objects.remove(o)
    print('pack', mats)
    if len(mats) > 1:
        for f in bm.faces:
            for l in f.loops: u = l[uvl].uv; l[uvl].uv = ((u.x+f.material_index)/len(mats), u.y)
            f.material_index = 0
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0008); me = bpy.data.meshes.new('GlazierPack'); bm.to_mesh(me); bm.free(); me.materials.append(kit.mat('real_'+i))
    a, b = mr.box(me); me.transform(Matrix.Translation(-(a+b)/2)); me.transform(Matrix.Rotation(-pi/2, 4, 'Y') @ Matrix.Identity(4)); a, b = mr.box(me); print('   size', [round(x, 2) for x in b-a])
    k = .48/(b.z-a.z); me.transform(Matrix.Diagonal((k*1.0, k*.78, k, 1))); a, b = mr.box(me); me.transform(Matrix.Translation((0, -b.y-.022, .02)))
    o = bpy.data.objects.new('GlazierPack', me); bpy.context.scene.collection.objects.link(o); mr.hollow(o); mr.thin(o, 5200); o.data.validate(); return o, mats
def packmeshes(o):
    """Shell and shade for the scan, then our own frame and straps joined to it."""
    me = o.data; bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm, faces=bm.faces)
    for f in bm.faces: f.smooth = True
    for e in bm.edges: e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(0) < .65
    bm.to_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0006); l = bpy.data.meshes.new('GlazierPack_line'); bm.to_mesh(l); bm.free(); l.materials.append(kit.mat('outline_cast')); lo = bpy.data.objects.new('GlazierPack_line', l); bpy.context.scene.collection.objects.link(lo); kit.ALL[:] = [o]; kit.bake_ao(.2, 20); kit.ALL.clear()
def frame():
    g = G('PackFrame')
    for s in (-1, 1): g.pipe('steel_dull', [(s*.13, -.012, -.27), (s*.13, -.012, .30), (s*.10, -.012, .335)], .011, 6, 2)
    for z in (-.20, .02, .24): g.box('canvas_pad', (.25, .020, .075), (0, -.004, z), bevel=.007)
    g.pipe('steel_dull', [(-.10, -.012, .335), (.10, -.012, .335)], .011, 6, 1); g.pipe('rubber', [(.14, -.10, -.20), (.20, -.06, -.24), (.22, .04, -.20), (.21, .12, -.12)], .0095, 6, 3)
    g.lathe('foe_black', [(.026, 0), (.026, .02), (.020, .024)], 10, (.10, -.10, .30)); g.lathe('glow_amber', [(.019, .022), (.021, .034), (.017, .050), (.006, .057)], 10, (.10, -.10, .30), line=False)

NAMES = 'Shield Pole GlazierLamp GlazierPack Charge Belt Key Blade BoilerDoor Pistol Cane Whistle ShoulderLamp Club'.split()
if __name__ == '__main__':
    kit.reset(); po, mats = pack(); packmeshes(po)
    for f in (shield, club, pole, lamp, charge, belt, key, blade, door, pistol, cane, whistle, shoulderlamp, frame): f()
    for g in PARTS.values(): normals(g)
    finish([([(n, (0, 0, 0))], d) for n, d in dict(Shield=.12, Pole=.05, GlazierLamp=.12, Charge=.04, Belt=.08, Key=.05, Blade=.03, BoilerDoor=.08, Pistol=.04, Cane=.03, Whistle=.02, ShoulderLamp=.05, Club=.03, PackFrame=.12).items()])
    # frame and scan become one object
    for a in ('', '_line'):
        x, y = bpy.data.objects['GlazierPack'+a], bpy.data.objects['PackFrame'+a]; bpy.ops.object.select_all(action='DESELECT'); x.select_set(True); y.select_set(True); bpy.context.view_layer.objects.active = x; bpy.ops.object.join()
    import make_real as mr; mr.OUT = os.path.join(kit.OUT, 'real'); os.makedirs(mr.OUT, exist_ok=True); mr.pictures('portable_generator', mats, mr.fetch('portable_generator'), 1024, 0, .95)
    miss = [n for n in NAMES if n not in bpy.data.objects]; assert not miss, miss
    for n in NAMES:
        o = bpy.data.objects[n]; l = bpy.data.objects.get(n+'_line'); P = [v.co for v in o.data.vertices]; print(f"   {n}: {sum(len(p.vertices)-2 for p in o.data.polygons)} + {sum(len(p.vertices)-2 for p in l.data.polygons) if l else 0} shell, from {[round(min(p[k] for p in P), 2) for k in range(3)]} to {[round(max(p[k] for p in P), 2) for k in range(3)]}", sorted({m.name for m in o.data.materials}))
    kit.export('foe_gear')

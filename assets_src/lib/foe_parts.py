"""Extra pieces per kind for make_foes.py: what turns a database character into one of Noonday's. Every material becomes a mesh of its own
(name Clockman_<n>), because parts.gd and lean.gd take bodies apart one surface at a time."""
import kit, bpy, bmesh, math, os, numpy as np
import gearkit as gk
from gearkit import G, PARTS, pi
from mathutils import Vector, Matrix, Euler
from mathutils.bvhtree import BVHTree
FW = (-pi/2, 0, 0); SIDE = (0, pi/2, 0)
LEAD = {}
def weights(kind, me, W, B, J):
    """Stiff things stay stiff: plates and joints of the machine-like bodies follow one bone, so nothing bends like rubber."""
    if kind == 'stoker': h, c = B.index('head'), B.index('chest'); W[:, c] += W[:, h]; W[:, h] = 0      # hood, window and pack are one welded piece: he turns as a whole and keeps his head
    if kind in ('ticker', 'stoker'):
        k = 2.6 if kind == 'ticker' else 1.8; W = W**k; W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
    return W
class Look:
    """Straight looks at the body: how far it reaches at a place."""
    def __init__(s, body): s.t = BVHTree.FromPolygons([v.co[:] for v in body.data.vertices], [list(p.vertices) for p in body.data.polygons])
    def front(s, x, z, d=1): h = s.t.ray_cast(Vector((x, 2*d, z)), Vector((0, -d, 0))); return h[0].y if h[0] else None
def press(obs, test, plane):
    """Whatever sticks out in front of a new piece is pressed flat behind it."""
    for o in obs:
        for v in o.data.vertices:
            if test(v.co): v.co.y = min(v.co.y, plane(v.co))
def lineman(g, body, line, J, L):
    """Welder's goggles that glow, over a riveted steel mouthpiece: no bare face."""
    z0 = J['Head'].z+.092; F = max(L.front(x, z0+d) or 0 for x in (-.034, 0, .034) for d in (-.02, 0, .02)); f = lambda x, z: F+.006-3.2*x*x-1.3*max(0, z0-.055-z)-.7*max(0, z-z0-.02)
    press((body, line), lambda c: abs(c.x) < .082 and z0-.125 < c.z < z0+.058 and c.y > F-.075, lambda c: f(c.x, c.z)-.010)
    xs = [-.086+.172*i/12 for i in range(13)]; zs = [z0-.128, z0-.110, z0-.085, z0-.055, z0-.030, z0, z0+.028, z0+.048, z0+.060]; w = [.55, .72, .88, .97, 1, 1, 1, .92, .80]
    P = [[(x*k, f(x*k, z), z) for x in xs] for z, k in zip(zs, w)]; Q = [[(x, y-.012, z) for x, y, z in r] for r in P]
    g.grid('steel_dull', P[::-1], closed=False, caps=False, line=True); rim = P[0]+[r[-1] for r in P[1:-1]]+P[-1][::-1]+[r[0] for r in P[1:-1]][::-1]; g.pipe('leather', [Vector(p)+Vector((0, -.003, 0)) for p in rim], .0062, 5, 1, closed=True)
    for s in (-1, 1):
        a = Matrix.Translation((s*.036, f(.036, z0)-.004, z0+.004)) @ Matrix.Rotation(-s*.14, 4, 'Z'); g.frame = a
        g.lathe('foe_brass', [(.027, -.004), (.034, .000), (.036, .012), (.036, .026), (.0325, .030), (.0290, .029), (.0285, .021)], 20, rot=FW, caps=False); g.lathe('foe_port', [(.0287, .021), (.0240, .0245), (.013, .0272), (.002, .028)], 18, rot=FW, line=False); g.frame = Matrix()
    g.box('foe_brass', (.018, .010, .008), (0, f(0, z0)+.012, z0+.006), bevel=.002)
    for i in range(5): z = z0-.066-i*.0095; g.box('ink_flat', (.052-.004*i, .004, .0040), (0, f(0, z)+.0008, z), (.25, 0, 0), 0, line=False)
    for x, z in ((-.068, z0-.045), (.068, z0-.045), (-.050, z0-.100), (.050, z0-.100), (0, z0+.046)): g.screw('foe_brass', (x, f(x, z)+.001, z), (x*3, 1, 0), .0048, .004, False, 6)
    r = [(.092*math.sin(a), J['Head'].y+.012+.105*math.cos(a), z0+.004) for a in [pi*.30+pi*1.4*i/12 for i in range(13)]]; out = []
    for x, y, z in r:                                                                    # strap round the hood, lying on the wool
        d = Vector((x, y-J['Head'].y, 0)).normalized(); h = L.t.ray_cast(Vector((0, J['Head'].y, z))+d*.6, -d); out.append((h[0]+d*.004) if h[0] else Vector((x, y, z)))
    g.pipe('leather', out, .014, 4, 1, up=(0, 0, 1), sect=[(-.18, -1), (.18, -1), (.18, 1), (-.18, 1)])
def stoker(g, body, line, J, L):
    """No face in the hood but a stove window with bars; and the mouth of the fire in his chest, behind the door."""
    z0 = J['Head'].z-.045; F = max(L.front(x, z0+d) or 0 for x in (-.03, 0, .03) for d in (-.05, 0, .05)); R = .108
    press((body, line), lambda c: math.hypot(c.x, c.z-z0) < R+.012 and c.y > F-.20, lambda c: F-.045); c = Matrix.Translation((0, F-.030, z0)); g.frame = c
    g.lathe('cast', [(R+.020, -.030), (R+.022, .010), (R+.014, .024), (R-.010, .026), (R-.016, .016), (R-.016, -.010)], 26, rot=FW, caps=False); g.lathe('foe_fire', [(R-.014, -.004), (R*.5, -.002), (.002, .000)], 22, rot=FW, line=False)
    for i in range(5): x = -.064+i*.032; h = math.sqrt((R-.008)**2-x*x); g.pipe('cast', [(x, .008, -h), (x, .020, -h*.4), (x, .020, h*.4), (x, .008, h)], .0072, 6, 2)
    g.pipe('cast', [(-R+.01, .016, 0), (0, .031, 0), (R-.01, .016, 0)], .0065, 6, 2)
    for k in range(8): a = pi/8+k*pi/4; g.screw('foe_brass', ((R+.004)*math.cos(a), .024, (R+.004)*math.sin(a)), (0, 1, 0), .0085, .007, False, 6)
    g.frame = Matrix(); LEAD[g.name] = lambda p: 'chest'
    # the fire: same opening as BoilerDoor in make_foe_gear.py
    cz = STOVE[1]; W, H = .30, .27; n = 24; Y = max(L.front(x, cz+d) or 0 for x in (-.10, 0, .10) for d in (-.10, 0, .10))+.004; STOVE[0] = Y
    press((body, line), lambda c: abs(c.x) < W/2+.02 and abs(c.z-cz) < H/2+.02 and c.y > Y-.20, lambda c: Y-.034)
    sq = lambda o, y: [(math.copysign(abs(math.cos(a))**.55, math.cos(a))*(W/2+o), Y+y, cz+math.copysign(abs(math.sin(a))**.55, math.sin(a))*(H/2+o)) for a in [2*pi*(i+.5)/n for i in range(n)]]
    g.grid('cast', [sq(.050, -.075), sq(.046, -.012), sq(.036, .000), sq(.006, .002), sq(-.008, -.006), sq(-.014, -.030)], True, False); g.grid('foe_fire', [sq(-.013, -.029), sq(-.06, -.026), sq(-.12, -.024)], True, True, line=False)
    for k in range(10): a = 2*pi*(k+.5)/10; q = [(math.copysign(abs(math.cos(a))**.55, math.cos(a))*(W/2+.024)), cz+math.copysign(abs(math.sin(a))**.55, math.sin(a))*(H/2+.024)]; g.screw('foe_brass', (q[0], Y-.001, q[1]), (0, 1, 0), .009, .007, False, 6)
    for x, z, h in ((-.07, -.085, .045), (-.02, -.09, .060), (.045, -.085, .040), (.085, -.09, .055)): g.box('ink_flat', (.040, .012, h), (x, Y-.022, cz+z), (0, x*3, 0), .006, line=False)      # coal lying in front of the glow
STOVE = [0, 1.37]
def glazier(g, body, line, J, L):
    """His visor is a little window: curved lit glass in a dark frame, with glazing bars."""
    z0 = 1.690; a, b = .094, .072; F = max(L.front(x, z0+d) or 0 for x in (-.03, 0, .03) for d in (-.04, 0, .04)); y = lambda x, z: F+.004-3.6*x*x-1.2*(z-z0)**2
    press((body, line), lambda c: (c.x/(a+.004))**2+((c.z-z0)/(b+.004))**2 < 1 and c.y > F-.10, lambda c: y(c.x, c.z)-.014); n = 28
    r = lambda k, o: [(x, y(x, z)+o, z) for x, z in [(k*a*math.copysign(abs(math.cos(t))**.75, math.cos(t)), z0+k*b*math.copysign(abs(math.sin(t))**.75, math.sin(t))) for t in [2*pi*i/n for i in range(n)]]]
    g.grid('foe_port', [r(1.0, 0), r(.75, .003), r(.4, .004), r(.02, .005)], True, True, line=False); g.pipe('cast', r(1.03, -.001), .0085, 6, 1, closed=True); g.pipe('foe_amber', r(1.13, -.008), .004, 5, 1, closed=True, line=False)
    for x in (-.034, .034): h = b*.93; g.pipe('cast', [(x, y(x, z0+h*q)+.009, z0+h*q) for q in (-1, -.5, 0, .5, 1)], .0030, 5, 1, line=False)
    g.pipe('cast', [(a*.99*q, y(a*.99*q, z0+.006)+.010, z0+.006) for q in (-1, -.6, -.2, .2, .6, 1)], .0030, 5, 1, line=False)
def bulwark(g, body, line, J, L):
    """The eye slit becomes a lit gauge: a strip of glass with the ticks of a dial."""
    z0 = 1.754; F = max(L.front(x, z0+d) or 0 for x in (-.02, 0, .02) for d in (-.03, 0, .03)); y = lambda x: F-.012-3.4*x*x; h = .0165; w = .094
    press((body, line), lambda c: abs(c.x) < w+.004 and abs(c.z-z0) < h+.006 and c.y > F-.12, lambda c: y(c.x)-.012); X = [-w+2*w*i/12 for i in range(13)]
    g.grid('foe_port', [[(x, y(x)-.002+(.002 if abs(q) < 1 else 0), z0+h*q) for x in X] for q in (1, .4, -.4, -1)], closed=False, caps=False, line=False)
    for s in (-1, 1): g.pipe('cast', [(x, y(x)+.002, z0+s*(h+.004)) for x in X], .0062, 6, 1)
    for i in range(17):
        x = -.080+.010*i; k = .5 if i % 4 else 1.; g.box('ink_flat', (.0016 if i % 4 else .0030, .003, h*.75*k), (x, y(x)+.003, z0+h-h*.37*k), (0, 0, -6.8*x), 0, line=False)
    x = -.026; g.pipe('ink_flat', [(x, y(x)+.005, z0+h), (x+.012, y(x)+.005, z0-h)], .0017, 4, 1, line=False)
def fuseman(g, body, line, J, L):
    """The port in the hood: lit glass behind three thick bars, in a bolted brass ring."""
    z0 = 1.742; R = .070; F = max(L.front(R*1.1*math.cos(t), z0+R*1.1*math.sin(t)) or 0 for t in [k*pi/6 for k in range(12)])+.002; press((body, line), lambda c: math.hypot(c.x, c.z-z0) < R*1.18 and c.y > F-.12, lambda c: F-.030); g.frame = Matrix.Translation((0, F, z0))
    g.lathe('foe_brass', [(R+.016, -.020), (R+.019, .004), (R+.013, .014), (R+.001, .015), (R-.004, .008), (R-.004, -.016)], 26, rot=FW, caps=False); g.lathe('foe_port', [(R-.003, -.014), (R*.6, -.007), (R*.2, -.004), (.001, -.004)], 22, rot=FW, line=False)
    for x in (-.033, 0, .033): h = math.sqrt((R+.002)**2-x*x); g.pipe('cast', [(x, .006, -h), (x, .013, -h*.4), (x, .013, h*.4), (x, .006, h)], .0068, 6, 2)
    for k in range(8): a = pi/8+k*pi/4; g.screw('cast', ((R+.008)*math.cos(a), .0135, (R+.008)*math.sin(a)), (0, 1, 0), .0062, .005, False, 6)
    g.frame = Matrix()
def foreman(g, body, line, J, L):
    """His steel hat becomes a works helmet: a brim all round with a long peak, a comb and ribs, the brass sun in front."""
    hd = J['Head']; me = body.data; top = max(v.co.z for v in me.vertices if abs(v.co.x) < .05); H = [v.co for v in me.vertices if v.co.z > top-.13 and abs(v.co.x) < .2]; rx = max(abs(c.x) for c in H); y0, y1 = min(c.y for c in H), max(c.y for c in H); cy = (y0+y1)/2; ry = (y1-y0)/2
    zb = lambda y: top-.108+.20*(y-cy)                                                   # the brim rises to the front
    for o in (body, line):                                                               # the old flared edge folds in under the brim
        for v in o.data.vertices:
            c = v.co; q = math.hypot(c.x/rx, (c.y-cy)/ry)
            if c.z > top-.26 and c.z < zb(c.y)+.012 and q > .80 and c.y < y1-.02 and c.z > hd.z+.02: k = .80/q; c.x *= k; c.y = cy+(c.y-cy)*k
    n = 32; ring = lambda o, dz, pk=0.: [((rx+o)*math.sin(a), cy+(ry+o+pk*max(0, math.cos(a))**3)*math.cos(a), zb(cy+ry*math.cos(a))+dz-pk*.38*max(0, math.cos(a))**3) for a in [2*pi*i/n for i in range(n)]]
    g.grid('helmet', [ring(-.022, .020), ring(.000, .012), ring(.026, .001, .036), ring(.036, -.005, .040), ring(.036, -.010, .040), ring(.026, -.006, .034), ring(-.018, .000)], True, False)
    def over(x, o=0.):                                                                   # line over the dome at a side distance x
        out = []
        for i in range(9):
            a = pi*(.13+.74*i/8); d = Vector((0, math.cos(a), math.sin(a))); h = L.t.ray_cast(Vector((x, cy, top-.10))+d*.5, -d); out.append((h[0]+Vector((0, d.y, d.z))*o) if h[0] else None)
        return [q for q in out if q]
    g.pipe('helmet', over(0, .004), .011, 5, 2, up=(1, 0, 0), sect=[(-.62, -1), (.62, -1), (.42, 1.2), (-.42, 1.2)]); [g.pipe('helmet', over(s*.045, .000), .006, 5, 2, up=(1, 0, 0)) for s in (-1, 1)]
    b = [ring(-.004, .013), ring(-.002, .030)]; g.grid('foe_amber', [[(x*1.0, cy+(y-cy)*1.0, z) for x, y, z in r] for r in b], True, False, line=False)
    y = L.front(0, zb(y1)+.050) or y1; M = Matrix.Translation((0, y+.003, zb(y1)+.048)) @ Matrix.Rotation(-pi/2-.0, 4, 'X') @ Matrix.Rotation(.0, 4, 'X'); g.frame = M; g.lathe('foe_brass', [(.0, .010), (.013, .009), (.016, .006), (.016, -.004)][::-1], 16, caps=False)
    for k in range(10): a = 2*pi*k/10; g.box('foe_brass', (.0075, .012, .004), (.0235*math.sin(a), .0235*math.cos(a), .003), (0, 0, -a), .001, line=False)
    g.frame = Matrix()
def ticker(g, body, line, J, L):
    """One eye: a clock glass in a brass ring, with the ticks of a dial."""
    z0 = J['Head'].z+.085; F = max(L.front(x, z0+d) or 0 for x in (-.02, 0, .02) for d in (-.02, 0, .02)); press((body, line), lambda c: math.hypot(c.x, c.z-z0) < .036 and c.y > F-.05, lambda c: F-.010)
    g.frame = Matrix.Translation((0, F-.012, z0)) @ Matrix.Rotation(-.06, 4, 'X'); g.lathe('foe_brass', [(.030, -.012), (.041, -.004), (.043, .012), (.040, .020), (.0345, .021), (.0335, .012)], 22, rot=FW, caps=False); g.lathe('foe_eye', [(.0338, .010), (.029, .0155), (.018, .020), (.002, .022)], 20, rot=FW, line=False)
    for k in range(12): a = 2*pi*k/12; g.box('ink_flat', (.0022 if k % 3 else .0042, .0030, .0075), (.0272*math.sin(a), .0168, .0272*math.cos(a)), (0, a, 0), 0, line=False)
    g.lathe('ink_flat', [(.0075, .0195), (.0060, .0235), (.001, .0240)], 10, rot=FW, line=False); g.frame = Matrix()
def extra(kind, body, line, J):
    f = globals().get(kind)
    if f is None or kind == 'extra': return []
    gk.WEAR.update({'cast': 'cast'}); g = G('Clockman_x'); LEAD[g.name] = lambda p: 'head'; f(g, body, line, J, Look(body)); gk.normals(g); had = set(bpy.data.objects); gk.finish([([(g.name, (0, 0, 0))], .06)]); out = []; lead = LEAD[g.name]
    x = bpy.data.objects['Clockman_x']; ln = bpy.data.objects['Clockman_x_line']; mats = [m.name for m in x.data.materials]
    for i, m in enumerate(mats):
        o = x.copy(); o.data = x.data.copy(); o.name = o.data.name = 'Clockman_%s' % m; bpy.context.scene.collection.objects.link(o); bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.delete(bm, geom=[q for q in bm.faces if q.material_index != i], context='FACES')
        for q in bm.faces: q.material_index = 0
        bm.to_mesh(o.data); bm.free(); o.data.materials.clear(); o.data.materials.append(kit.mat(m)); out.append(o)
    ln.name = ln.data.name = 'Clockman_x_line'; out.append(ln); bpy.data.objects.remove(x)
    for o in out:
        for n in ('head', 'chest'): o.vertex_groups.new(name=n)
        for v in o.data.vertices: o.vertex_groups[lead(v.co)].add([v.index], 1, 'REPLACE')
    print('   extra', {o.name: sum(len(p.vertices)-2 for p in o.data.polygons) for o in out}, 'stove', STOVE if kind == 'stoker' else ''); return out

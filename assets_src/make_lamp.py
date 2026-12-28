"""Noonday street lamp. Post and swan neck, a hinged head that can be crushed, shot out or torn off.
Parts (Godot: Y up, the arm reaches to +Z): Post (keys nx, ny, nz bend the neck 1 m at its tip), Head and Bulb (origin at the hinge;
keys crush = squeezed by the Clasp, shot = cage burst), Stump (what is left of the glass), Frayed (torn wires), Cable (1 m, scaled by the game)."""
import sys, os, math; sys.path.insert(0, os.path.join(os.path.dirname(__file__), 'lib'))
import kit, bpy, bmesh
from mathutils import Vector
kit.reset()
PI = math.pi
def rev(p, m, prof, n=20, inside=False, loop=False, frame=None):
    """Turned surface without lids. inside: seen from within."""
    bm = bmesh.new(); L = [[bm.verts.new((r*math.cos(2*PI*i/n), r*math.sin(2*PI*i/n), z)) for i in range(n)] for r, z in prof]
    for a, b in list(zip(L, L[1:]))+([(L[-1], L[0])] if loop else []):
        for i in range(n):
            q = (a[i], a[(i+1)%n], b[(i+1)%n], b[i]); bm.faces.new(q if inside else q[::-1])
    p._add(bm, m, frame, fix=loop)
def keys(obs, fs):
    for o in obs:
        o.shape_key_add(name='Basis', from_mix=False)
        for n, f in fs.items():
            k = o.shape_key_add(name=n, from_mix=False); k.slider_min = -1
            for i, v in enumerate(o.data.vertices): k.data[i].co = f(v.co.copy())
def done(): kit.bake_ao(.4); kit.ALL.clear()

# ---------------------------------------------------------------- post and neck
p = kit.Part('Post')
p.lathe('iron', [(.24,0),(.24,.07),(.225,.10),(.19,.13),(.185,.62),(.155,.70),(.10,.76),(.078,.84),(.074,1.32),(.094,1.34),(.094,1.40),(.068,1.43),(.056,3.66),(.078,3.68),(.078,3.80),(.056,3.82),(.054,4.20),(.082,4.22),(.082,4.32),(.05,4.40),(.02,4.50)], n=10)
for i in range(4):
    a = i*PI/2+PI/4
    p.box('iron', (.05,.10,.42), (.18*math.cos(a), .18*math.sin(a), .34), (0,0,a+PI/2), .01, .7)
p.box('iron', (.13,.03,.30), (0,-.183,.40), bevel=.008)                                   # service door
p.box('amber_paint', (.16,.03,.20), (0,-.075,1.75), bevel=.008)
NECK = [(0,-.0,4.26),(0,-.05,4.40),(0,-.15,4.50),(0,-.30,4.565),(0,-.48,4.595),(0,-.66,4.595),(0,-.84,4.575),(0,-1.00,4.535),(0,-1.12,4.475),(0,-1.15,4.44)]
p.limb('iron', [(*q, .036-.007*i/9) for i, q in enumerate(NECK)], 8, up=(1,0,0))
p.limb('iron', [(0,-.03,3.74,.017),(0,-.17,3.80,.017),(0,-.33,3.97,.017),(0,-.44,4.18,.017),(0,-.50,4.38,.017),(0,-.52,4.58,.017)], 6, up=(1,0,0))
p.box('iron', (.09,.07,.10), (0,-.52,4.59), bevel=.012)                                    # clamp where the brace meets the neck
for x in (-.05,.05): p.cyl('iron', .013, .02, (x,-.52,4.60), (0,PI/2,0), 6)
p.limb('rubber', [(.045,-.09,4.37,.010),(.05,-.18,4.47,.010),(.045,-.34,4.535,.010),(.045,-.50,4.55,.010),(.045,-.70,4.53,.010),(.045,-.90,4.51,.010),(.03,-1.09,4.46,.010)], 5, up=(1,0,0))   # feed cable
p.box('iron', (.105,.10,.07), (0,-1.15,4.43), bevel=.012)
for x in (-.042,.042): p.box('iron', (.016,.075,.11), (x,-1.15,4.36), bevel=0)          # fork
p.cyl('iron', .019, .115, (0,-1.15,4.35), (0,PI/2,0), 8)
def w(v):
    if v.z < 3.7 or v.y > -.03: return 0
    s = min(1, (-v.y-.03)/1.05); return s*s*(3-s)/2
obs = p.build(); done()
keys(obs, {'nx': lambda v: v+Vector((w(v),0,0)), 'ny': lambda v: v+Vector((0,0,w(v))), 'nz': lambda v: v+Vector((0,-w(v),0))})

# ---------------------------------------------------------------- head: origin at the hinge
p = kit.Part('Head'); M = 'iron_dark'
p.box(M, (.045,.05,.09), (0,0,-.025), bevel=.01)
p.lathe(M, [(.036,-.05),(.07,-.06),(.074,-.10)][::-1], 12)
rev(p, M, [(.074,-.09),(.118,-.105),(.088,-.120),(.088,-.137),(.128,-.150),(.10,-.166),(.115,-.180),(.19,-.205),(.27,-.245),(.335,-.300),(.366,-.345),(.374,-.395)], 20)
rev(p, 'glow_refl', [(.366,-.398),(.350,-.345),(.310,-.300),(.235,-.250),(.130,-.222),(.05,-.215)][::-1], 20, inside=True)
rev(p, 'brass', [(.366,-.380),(.386,-.380),(.392,-.392),(.388,-.408),(.366,-.408)], 20, loop=True)
for i in range(4):                                                                       # clamps that hold rim and cage
    a = i*PI/2+PI/8; c, s = math.cos(a), math.sin(a)
    p.box('brass', (.05,.036,.055), (.384*c,.384*s,-.388), (0,0,a), 0); p.cyl(M, .010, .02, (.412*c,.412*s,-.39), (0,PI/2,a), 6)
p.lathe('ceramic', [(.05,-.215),(.078,-.222),(.082,-.240),(.066,-.246),(.066,-.254),(.076,-.260),(.074,-.278),(.052,-.284)][::-1], 12)
p.lathe('brass', [(.054,-.282),(.058,-.29),(.050,-.297),(.057,-.304),(.046,-.314)][::-1], 10)
RIB = [(.352,-.405),(.345,-.455),(.305,-.515),(.236,-.556)]; LOW = [(.232,-.560),(.15,-.583),(.03,-.592)]
for i in range(8):
    a = i*PI/4; c, s = math.cos(a), math.sin(a)
    for part in (RIB, LOW): p.limb(M, [(r*c, r*s, z, .0085) for r, z in part], 4, up=(-s,c,0))
for r, z, t in ((.322,-.492,.010),(.150,-.583,.009)): rev(p, M, [(r-t,z+t*.5),(r+t,z+t*.5),(r,z-t)], 16, loop=True)
p.lathe(M, [(.036,-.578),(.040,-.592),(.026,-.606),(.010,-.612)][::-1], 8)
def wob(v, f): return math.sin(v.x*f+1.3)*math.sin(v.y*f*1.17+.4)*math.sin(v.z*f*.9+2.1)
BITE = [(-PI/2, .42, .5), (PI/2+.62, .36, .42), (PI/2-.75, .30, .42)]      # where the three fingers press: angle, depth, width
def crush(v):
    r = math.hypot(v.x, v.y); a = math.atan2(v.y, v.x); q = 1.0; up = 0
    if v.z > -.10: return v
    e = min(1, (-v.z-.10)/.26)
    for b, d, wd in BITE:
        g = math.exp(-((a-b+PI)%(2*PI)-PI)**2/(2*wd*wd*.55)); q -= d*g*e; up += .085*g*e*min(1, r/.3)
    o = v.copy(); o.x *= q; o.y *= q
    if v.z < -.40: o.z = -.40+(v.z+.40)*.50; tw = (v.z+.40)*2.6; c, s = math.cos(tw), math.sin(tw); o.x, o.y = (o.x*c-o.y*s)*.86, (o.x*s+o.y*c)*.86
    o.z += up*(.4 if v.z < -.4 else 1)-.05*e*math.cos(a*3+.6)*min(1, r/.3)
    k = .020*e; o += Vector((wob(v,31), wob(v+Vector((3,1,2)),29), wob(v+Vector((1,5,2)),33)))*k*2.0
    o.x += .10*(o.z+.10)*e; return o
BROKE = {0: (1.7,.9), 1: (1.2,1.5), 3: (1.4,.8), 5: (.8,1.3), 6: (1.8,1.0)}
def shot(v):
    r = math.hypot(v.x, v.y); a = math.atan2(v.y, v.x) % (2*PI); i = int(a/(PI/4)+.5) % 8; off = abs((a-i*PI/4+PI)%(2*PI)-PI); o = v.copy()
    if v.z > -.40:                                                                       # the bullet's dent in the rim
        g = math.exp(-((a-.5+PI)%(2*PI)-PI)**2/.10)*min(1, max(0, (r-.15)/.2)); o.x *= 1-.16*g; o.y *= 1-.16*g; o.z += .05*g; return o
    c, s = math.cos(i*PI/4), math.sin(i*PI/4)
    if v.z > -.5575 and r > .20:
        t = min(1, (-min((-.405,-.455,-.515,-.556), key=lambda q: abs(q-v.z))-.405)/.15)
        if i in BROKE and off*r < .03 and not -.505 < v.z < -.484: k = BROKE[i][0]*t*t; o += Vector((c*.13*k-s*.05*k, s*.13*k+c*.05*k, -.02*k+.06*k*(i%2)))
        else: o += Vector((0,0,-.012*t))
    else:                                                                                # the lower basket hangs askew
        o.z += -.075+.34*v.x+.20*v.y; o.x += .035; 
        if i in BROKE and off*r < .03 and r > .16: k = 1.0*BROKE[i][1]; o.z -= .06*k; o.x -= c*.04*k; o.y -= s*.04*k
    return o
obs = p.build(); done(); keys(obs, {'crush': crush, 'shot': shot})

# ---------------------------------------------------------------- bulb, what is left of it, wires
def filament(p, bend=0):
    for s in (-1, 1): p.limb('glow_fil', [(s*.012,0,-.31,.004),(s*.02,0,-.37,.004),(s*(.045+bend*.01),bend*.02,-.425-bend*.02*s,.0035)], 4, up=(0,1,0))
    n = 9; pts = [(-.045+.09*i/n, .010*(1 if i%2 else -1), -.425+(.018 if i%2 else -.012)-.012*math.sin(PI*i/n), .0042) for i in range(n+1)]
    if bend: pts = pts[:4]
    p.limb('glow_fil', pts, 4, up=(0,1,0))
p = kit.Part('Bulb')
rev(p, 'glass_lamp', [(.050,-.300),(.056,-.325),(.085,-.355),(.118,-.390),(.132,-.430),(.124,-.470),(.092,-.505),(.045,-.525),(.004,-.531)], 16)
filament(p); obs = p.build(outline=False); done()
def implode(v):
    r = math.hypot(v.x, v.y); a = math.atan2(v.y, v.x)
    if r < .05 and v.z > -.46: return v+Vector((.02*(v.z+.31)*4*.3, 0, .02))              # filament sags
    e = min(1, max(0, (-v.z-.325)/.08)); q = 1-e*(.42+.24*math.sin(a*3+1)+.10*math.sin(a*7+v.z*40)); o = v.copy(); o.x *= q; o.y *= q
    o.z += e*(-v.z-.40)*.75+.02*math.sin(a*4)*e; return o
keys(obs, {'crush': implode, 'shot': lambda v: v})
p = kit.Part('Stump'); bm = bmesh.new(); n = 16; R = [.075,.02,.055,.03,.012,.04,.095,.03,.05,.015,.06,.02,.035,.08,.025,.04]
A = [bm.verts.new((.050*math.cos(2*PI*i/n), .050*math.sin(2*PI*i/n), -.300)) for i in range(n)]
B = [bm.verts.new(((.056+R[i]*.62)*math.cos(2*PI*i/n), (.056+R[i]*.62)*math.sin(2*PI*i/n), -.325-R[i])) for i in range(n)]
for i in range(n): bm.faces.new((A[i], B[i], B[(i+1)%n], A[(i+1)%n]))
p._add(bm, 'glass_lamp', fix=False); filament(p, 1); p.build(outline=False); done()
p = kit.Part('Frayed')
for i, (dx, dy, L) in enumerate(((.10,.04,.26),(-.07,.07,.19),(.02,-.10,.31))):
    q = [(dx*.1,dy*.1,.02,.010),(dx*.25,dy*.3,-L*.35,.010),(dx*.75,dy*.8,-L*.7,.009),(dx*1.2,dy*1.1,-L*.95,.008)]; p.limb('rubber', q, 5, up=(0,1,.2)); x, y, z, _ = q[-1]
    p.limb('brass', [(x,y,z+.005,.005),(x+dx*.3,y+dy*.2,z-.02,.004),(x+dx*.7,y+dy*.7,z-.03,.002)], 4, up=(0,1,.2))
p.box('iron', (.05,.03,.05), (.03,0,-.01), (.3,.6,.2), .006); p.build(outline=False); done()
p = kit.Part('Cable'); p.cyl('rubber', .011, 1, (0,0,-.5), n=6); p.build(outline=False); done()
for o in bpy.data.objects: print(o.name, sum(len(q.vertices)-2 for q in o.data.polygons))
kit.export('lamp')

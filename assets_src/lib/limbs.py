"""The Clasp and the Fan: two back-mounted working arms, built like heavy utility plant of the 1930s to 50s: open riveted box beams, pinned joints
with bronze bushings, tie-rod cylinders, racks and toothed quadrants at the fingers. The study and all numbers are in docs/LIMBS.md.
Every piece has its origin at its joint and points along +Y, top = +Z. The attachment numbers below are shared with limbs.gd: do not change one side only."""
import math, numpy as np
from mathutils import Matrix, Vector
from mathutils.geometry import tessellate_polygon
from gearkit import *
import gearkit as gk
UP_L, FO_L = .86, .80; EYE_U = (0, .30, .085); EYE_F = (0, -.112, .038); HUB = .055       # eyes of the cylinder on Upper (from the shoulder) and of the rod on Fore (from the elbow)
WEAR.update({'rib': 'rib_e', 'lac': 'lac_e', 'stl': 'stl_e', 'brz': 'brz_e'})
T3 = [(math.cos(2*pi*k/3+pi/2), math.sin(2*pi*k/3+pi/2)) for k in range(3)]; XR = (0, pi/2, 0); Y = (-pi/2, 0, 0)
FLAT = Matrix(((0,0,-1,0), (0,1,0,0), (1,0,0,0), (0,0,0,1)))          # turns a side plate into a floor: (y, z) -> (y, -x), thickness along Z
# ---- outlines in the side view (y, z)
def circ(y, z, r, n=10, a=.5): return [(y+r*math.cos(2*pi*(i+a)/n), z+r*math.sin(2*pi*(i+a)/n)) for i in range(n)]
def arc(y, z, r, a0, a1, n): return [(y+r*math.cos(math.radians(a0+(a1-a0)*i/n)), z+r*math.sin(math.radians(a0+(a1-a0)*i/n))) for i in range(n+1)]
def rnd(P, r, k=1):
    """Cut or round the corners of an outline."""
    o = []; n = len(P)
    for i in range(n):
        p = Vector(P[i]); a = Vector(P[i-1])-p; b = Vector(P[(i+1) % n])-p; q = min(r, a.length*.45, b.length*.45); p0 = p+a.normalized()*q; p1 = p+b.normalized()*q
        for j in range(k+1): t = j/k; o.append(tuple(p0*(1-t)**2+p*2*t*(1-t)+p1*t*t))
    return o
def area(P): return sum(P[i-1][0]*P[i][1]-P[i][0]*P[i-1][1] for i in range(len(P)))/2
def inset(P, b):
    o = []; n = len(P)
    for i in range(n):
        p = Vector(P[i]); e = (p-Vector(P[i-1])).normalized(); f = (Vector(P[(i+1) % n])-p).normalized(); m = Vector((-e.y-f.y, e.x+f.x)); m = m/max(m.length_squared, .4)*2; o.append(tuple(p+m*b))
    return o
def shell(g, V, T, M=None):
    M = g.frame @ M if M is not None else g.frame; V = np.array([(M @ Vector(v))[:] for v in V], F); T = np.array(T); g.shells.append((V, T[:, ::-1] if M.to_3x3().determinant() < 0 else T))
def cut(g, m, out, holes=(), w=.007, x=0., b=.0014, M=None, line=True, both=True):
    """Plate from an outline with real holes, thickness w along X at x, softly bevelled edges that show worn metal."""
    L = [list(out)]+[list(h) for h in holes]; L = [p if (area(p) > 0) == (i == 0) else p[::-1] for i, p in enumerate(L)]; me = WEAR.get(m, m); V = []; Fc = []; T = []; U = []
    if not b: prof = [(-w/2, 0), (w/2, 0)]; tg = [m]
    elif both: prof = [(-w/2, b), (-w/2+b, 0), (w/2-b, 0), (w/2, b)]; tg = [me, m, me]
    else: s = 1 if x >= 0 else -1; prof = [(-s*w/2, 0), (s*(w/2-b), 0), (s*w/2, b)]; tg = [m, me]; (prof, tg) = (prof, tg) if s > 0 else (prof[::-1], tg[::-1])
    ends = []
    for y, i in prof:
        ps = [inset(p, i) if i else p for p in L]; base = len(V); V += [(x+y, a, c) for p in ps for a, c in p]; ends.append((base, ps))
    n = sum(len(p) for p in L); run = 0; off = g.R.random()*3
    for p in L:
        k = len(p); s_ = [0]
        for i in range(k): s_.append(s_[-1]+(Vector(p[(i+1) % k])-Vector(p[i])).length)
        for r in range(len(prof)-1):
            for i in range(k):
                j = (i+1) % k; A = r*n+run; B = (r+1)*n+run; Fc.append((A+i, A+j, B+j, B+i)); T.append(tg[r]); U.append([(s_[i]+off, r*.01), (s_[i+1]+off, r*.01), (s_[i+1]+off, r*.01+w*.6), (s_[i]+off, r*.01+w*.6)])
        run += k
    def tess(ps): return [t if area([[q for p in ps for q in p][i] for i in t]) > 0 else t[::-1] for t in tessellate_polygon([[Vector((a, c, 0)) for a, c in p] for p in ps])]
    for (base, ps), up in ((ends[0], 0), (ends[-1], 1)):
        for t in tess(ps): t = tuple(t) if up else tuple(t)[::-1]; Fc.append(tuple(base+i for i in t)); T.append(m); U.append([(V[base+i][1]+off, V[base+i][2]) for i in t])
    g.put(V, Fc, T, U, M, False)
    if line:
        V = [(x+q, a, c) for q in (-w/2, w/2) for p in L for a, c in p]; Fc = []; run = 0
        for p in L:
            k = len(p)
            for i in range(k): j = (i+1) % k; Fc += [(run+i, run+j, n+run+j), (run+i, n+run+j, n+run+i)]
            run += k
        for t in tess(L): Fc += [tuple(t)[::-1], tuple(n+i for i in t)]
        shell(g, V, Fc, M)
def turn(g, m, prof, n=12, at=(0,0,0), rot=(0,0,0), tags=None, line=True, sh=None):
    """Turned piece; its dark shell is only the simple hull. prof: (radius, height)."""
    g.lathe(m, prof, n, at, rot, False, tags)
    if line:
        r = max(q[0] for q in prof); z0, z1 = prof[0][1], prof[-1][1]; pr = sh or [(max(prof[0][0], r*.55), z0), (r, min(q[1] for q in prof if q[0] > r*.93)), (r, max(q[1] for q in prof if q[0] > r*.93)), (max(prof[-1][0], r*.55), z1)]; ring(g, pr, max(6, n*2//3), kit.xf(at, rot))
def ring(g, pr, n, M):
    V = [(r*math.cos(2*pi*i/n), r*math.sin(2*pi*i/n), z) for r, z in pr for i in range(n)]; T = []; up = pr[-1][1] > pr[0][1]
    for a in range(len(pr)-1):
        for i in range(n): j = (i+1) % n; q = (a*n+i, a*n+j, a*n+n+j, a*n+n+i); T += [(q[0], q[1], q[2]), (q[0], q[2], q[3])]
    for i in range(1, n-1): T += [(0, i+1, i), ((len(pr)-1)*n, (len(pr)-1)*n+i, (len(pr)-1)*n+i+1)]
    shell(g, V, T if up else [t[::-1] for t in T], M)
def disc(r0, h, b, r1=0): return [(r1 or r0-b, 0), (r0, b), (r0, h-b), (r0-b, h)]
def side(s, x=0., y=0., z=0.):
    """Frame of something that sits on a side wall: its Z points outward along X."""
    return Matrix.Translation((s*x, y, z)) @ (Matrix.Rotation(pi/2, 4, 'Y') if s > 0 else Matrix.Rotation(-pi/2, 4, 'Y'))
def riv(g, p, nr, r=.0036, h=.0020, m='stl', n=5):
    q = Matrix.Translation(p) @ Vector(nr).to_track_quat('Z', 'Y').to_matrix().to_4x4(); V = [(r*math.cos(2*pi*i/n), r*math.sin(2*pi*i/n), 0) for i in range(n)]+[(0, 0, h*1.15)]
    Fc = [(i, (i+1) % n, n) for i in range(n)]; g.put(V, Fc, m, [[(V[i][0], V[i][1]) for i in f] for f in Fc], q, False)
def hexb(g, p, nr, r=.006, h=.005, m='stl', washer=False):
    q = Matrix.Translation(p) @ Vector(nr).to_track_quat('Z', 'Y').to_matrix().to_4x4() @ Matrix.Rotation(g.R.random()*pi, 4, 'Z'); o = g.sm; g.sm = .5
    g.grid(m, [[(k*r*math.cos(pi*i/3), k*r*math.sin(pi*i/3), z) for i in range(6)] for k, z in ((1.03, 0), (.88, h))], True, False, q, False); a = [(.88*r*math.cos(pi*i/3), .88*r*math.sin(pi*i/3), h) for i in range(6)]; g.put(a, [tuple(range(6))], WEAR.get(m, m), [[(x, y) for x, y, _ in a]], q, False); g.sm = o
    if washer: riv(g, p, nr, r*1.45, h*.22, m, 8)
def rod(g, m, a, b, r, n=6, line=False):
    g.pipe(m, [a, b], r, n, 1, (.3,.2,1), line=line)
def joint(g, x, y, z, r, s, h=.009):
    """Outer end of a joint pin on wall s: bronze bushing, steel washer, big nut with a grease nipple."""
    M = side(s, x, y, z); turn(g, 'brz', [(r, -.001), (r, h*.42), (r*.86, h*.66), (r*.78, h*.40)], 12, M.translation, M.to_euler(), ['brz','brz_e','brz'], sh=[(r, -.001), (r, h*.6)])
    turn(g, 'stl', [(r*.74, h*.40), (r*.66, h*.78)], 10, M.translation, M.to_euler(), ['stl_e'], False); o = g.frame; g.frame = o @ M; hexb(g, (0,0,h*.75), (0,0,1), r*.44, h*.75, washer=False); riv(g, (0,0,h*1.45), (0,0,1), r*.16, h*.45, 'brz', 6); g.frame = o
def words(g, txt, h, s, x, y, z, m='mark'):
    """Painted letters on a side wall, upright, reading correctly from outside."""
    M = Matrix.Translation((s*x, y, z)) @ (Matrix(((0,0,1,0), (1,0,0,0), (0,1,0,0), (0,0,0,1))) if s > 0 else Matrix(((0,0,-1,0), (-1,0,0,0), (0,1,0,0), (0,0,0,1)))); g.strokes(m, txt, h, M, h*.085)
def clamp(g, s, x0, x, y, z, r=.0098):
    """Saddle that holds a sheathed hose beside the beam (bolted to the wall at x0, hose axis at x)."""
    g.box('stl', (x-x0+.002, .020, .012), (s*(x0+x)/2, y, z-.013), bevel=.0012, line=False); turn(g, 'brz', [(r*1.10, -.006), (r*1.10, .006)], 7, (s*x, y, z), Y, ['brz'], False); hexb(g, (s*x, y, z+r*1.05), (0,0,1), .0042, .0050, washer=False)
def tube(g, m, pts, r=.0038, n=5, sub=2): g.pipe(m, pts, r, n, sub, line=False)
# ---------------------------------------------------------------- shoulder
def shoulder():
    g = G('Yoke')
    cut(g, 'lac', rnd([(-.125,-.33), (.125,-.33), (.105,-.10), (.055,.09), (-.055,.09), (-.105,-.10)], .02), [circ(0,-.02,.032,8), rnd([(-.07,-.19), (.07,-.19), (.055,-.10), (-.055,-.10)], .015)], .012, -.215, .002, Matrix(((0,1,0,0), (1,0,0,0), (0,0,1,0), (0,0,0,1))))
    for s in (-1, 1): cut(g, 'lac', rnd([(-.209,-.262), (.055,-.262), (.055,-.246), (-.10,-.205), (-.16,-.10), (-.209,-.03)], .010), [rnd([(-.19,-.235), (-.12,-.235), (-.165,-.15), (-.19,-.13)], .010)], .008, s*.062, .0015, both=False)
    g.box('lac', (.150, .125, .014), (0,-.005,-.254), bevel=.0025); turn(g, 'stl', [(.050,-.248), (.082,-.244), (.082,-.232), (.074,-.228)], 14, tags=['stl','stl','stl_e'])
    for x, z in ((-.095,-.30), (.095,-.30), (-.085,-.13), (.085,-.13), (-.045,.06), (.045,.06)): hexb(g, (x,-.209,z), (0,1,0), .010, .008)
    pass
    g = G('ShDrum'); g.sm = .7
    turn(g, 'lac', [(.060,-.228), (.076,-.224), (.080,-.218), (.080,-.206), (.072,-.202), (.072,-.186), (.076,-.182), (.076,-.150), (.080,-.146), (.080,-.134), (.050,-.129)], 14, tags=['stl','stl_e','stl','stl_e','ink','lac_e','lac','stl_e','stl','stl_e'])
    for i in range(7): a = 2*pi*i/7; g.box('glow_hush', (.0022, .0100, .010), (.0722*math.cos(a), .0722*math.sin(a), -.194), (0,0,a), 0, line=False)
    for i in range(9): a = 2*pi*(i+.25)/9; riv(g, (.0755*math.cos(a), .0755*math.sin(a), -.166), (math.cos(a), math.sin(a), 0), .0045, .003)
    for a in (.9, pi-.9, -pi/2): c, s = math.cos(a), math.sin(a); g.box('lac', (.022,.034,.030), (.082*c,.082*s,-.166), (0,0,a), .003); hexb(g, (.093*c,.093*s,-.166), (c,s,0), .008, .006)
    g = G('ShFork'); turn(g, 'stl', [(.052,-.128), (.070,-.126), (.070,-.119), (.066,-.116)], 14, tags=['stl','stl','stl_e'])
    g.box('lac', (.142,.094,.013), (0,-.025,-.1105), bevel=.0025)
    for s in (-1, 1):
        cut(g, 'lac', arc(0,0,.052,-35,190,7)+[(-.068,-.060), (-.070,-.116), (.020,-.116), (.030,-.070)], [rnd([(-.050,-.100), (.004,-.100), (.010,-.066), (-.040,-.066)], .008)], 0.011, s*.0625, .0018, both=False); M = side(s, .068)
        turn(g, 'lac', [(.050,.002), (.050,.012), (.045,.014), (.050,.017), (.050,.027), (.044,.036), (.026,.040)], 12, M.translation, M.to_euler(), ['lac','lac_e','lac_e','lac','lac_e','stl'])
        turn(g, 'brz', [(.024,.036), (.024,.043), (.020,.045)], 12, M.translation, M.to_euler(), ['brz','brz_e'], False); hexb(g, (s*.112,0,0), (s,0,0), .013, .008, washer=False)
        for i in range(6): a = 2*pi*(i+.3)/6; riv(g, (s*.1055, .034*math.cos(a), .034*math.sin(a)), (s,0,0), .0040, .0028)
        g.lathe('glow_hush', [(.0462,.0135), (.0462,.0147)], 14, M.translation, M.to_euler(), False, caps=False); hexb(g, (s*.0685,-.055,-.085), (s,0,0), .007, .005)
# ---------------------------------------------------------------- the two links
def upper():
    g = G('Upper'); bot = lambda y: -.058 if y < .3 else -.058+(y-.3)*.030
    out = arc(0,0,.050,75,285,7)+[(.10,-.056), (.30,-.060), (.70,-.046), (.775,-.036)]+arc(UP_L,0,.043,-110,110,7)+[(.77,.036), (.70,.047), (.36,.052), (.335,.066), (.265,.066), (.24,.054), (.09,.052)]
    holes = [rnd([(.100,-.030), (.185,-.034), (.150,.030), (.100,.028)], .012), rnd([(.215,-.036), (.345,-.036), (.290,.026), (.250,.026)], .012), rnd([(.378,-.032), (.500,-.030), (.470,.028), (.378,.028)], .012), rnd([(.532,-.028), (.655,-.024), (.655,.024), (.502,.028)], .012), circ(.735,0,.018,8)]
    for s in (-1, 1):
        cut(g, 'lac', out, holes, .007, s*.0425, .0018, both=False)
        # angle irons along the edges, riveted; a doubler plate round each pin
        g.box('stl', (.008,.42,.0085), (s*.0495,.555,.0425), (-.012,0,0), .0016); g.box('stl', (.008,.52,.0085), (s*.0495,.40,-.0485), (.020,0,0), .0016)
        for y in (.375,.44,.505,.57,.635,.70,.75): riv(g, (s*.0532,y,.0425-(y-.555)*.012), (s,0,0))
        for y in (.16,.24,.32,.40,.48,.56,.64): riv(g, (s*.0532,y,-.0485+(y-.40)*.020), (s,0,0))
        cut(g, 'lac', arc(UP_L,0,.038,-140,140,7)+[(.785,.020), (.785,-.020)], (), .0045, s*.0475, .0012, line=False, both=False); joint(g, .0490, UP_L, 0, .029, s, .0085)
        cut(g, 'lac', arc(0,0,.044,40,320,7)+[(.082,-.024), (.082,.024)], (), .0045, s*.0475, .0012, line=False, both=False); turn(g, 'brz', [(.032,-.0015), (.032,.0035), (.026,.0045)], 14, side(s,.0490).translation, side(s).to_euler(), ['brz','brz_e'], False)
        for y, z in ((.068,.015), (.068,-.015), (.795,.013), (.795,-.013)): riv(g, (s*.0495,y,z), (s,0,0), .0038, .0024)
        for y in (.24,.66): clamp(g, s, .046, .060, y, 0.)
        # ears for the rear eye of the cylinder
        cut(g, 'stl', arc(EYE_U[1],EYE_U[2],.018,-20,200,5)+[(.262,.056), (.262,.040), (.332,.040), (.328,.054)], (), .008, s*.0165, .0014, both=False); hexb(g, (s*.0205,EYE_U[1],EYE_U[2]), (s,0,0), .0105, .006)
        words(g, 'KEEP CLEAR', .0098, s, .0463, .575, .0325)
    g.box('stl', (.079,.084,.012), (0,.30,.042), bevel=0, line=False)
    for s in (-1, 1):
        for y in (.272,.328): hexb(g, (s*.031,y,.048), (0,0,1), .0055, .0045)
    # floor with slots, cross walls, the light under the cylinder
    cut(g, 'lac', [(.075,-.037), (.715,-.037), (.715,.037), (.075,.037)], [rnd([(y,-.020), (y+.085,-.020), (y+.085,.020), (y,.020)], .012) for y in (.10,.235,.37,.505)], .005, -.0425, .0012, FLAT, line=False, both=False)
    for y in (.205,.345,.485): g.box('lac', (.078,.006,.045), (0,y,-.026), bevel=0, line=False)
    g.box('stl', (.078,.010,.030), (0,.712,-.030), bevel=.0015, line=False)
    for a, b in ((.21,.34), (.35,.48), (.49,.70)): g.box('glow_hush', (.0035,b-a,.0025), (0,(a+b)/2,-.0385), bevel=0, line=False)
    g.cyl('stl', .021, .079, (0,0,0), XR, 12, line=False)
    # copper oil pipe along the left wall inside, up to the cylinder
    tube(g, 'brz', [(.030,.09,-.020), (.030,.64,-.018), (.030,.685,.004), (.030,.70,.030)], .0036)
def fore():
    g = G('Fore'); out = arc(0,0,.033,70,290,6)+[(.075,-.034), (.14,-.041), (.30,-.040), (.72,-.027), (.775,-.025), (.775,.025), (.72,.028), (.50,.031), (.44,.034), (.28,.034), (.11,.036), (.06,.034)]
    holes = [rnd([(.095,-.022), (.200,-.026), (.165,.020), (.095,.020)], .010), rnd([(.230,-.025), (.330,-.024), (.300,.016), (.198,.018)], .010), rnd([(.412,-.020), (.530,-.018), (.500,.014), (.384,.014)], .010), circ(.580,0,.0135,7), circ(.625,0,.0115,7)]
    for s in (-1, 1):
        cut(g, 'lac', out, holes, .007, s*.0295, .0016, both=False)
        cut(g, 'stl', arc(0,0,.030,-75,75,5)+arc(EYE_F[1],EYE_F[2],.0165,75,255,5), [circ(-.052,.018,.0085,6)], .008, s*.0165, .0014, both=False)       # the crank behind the pin
        hexb(g, (s*.0205,EYE_F[1],EYE_F[2]), (s,0,0), .0088, .0048, washer=False); turn(g, 'brz', [(.031,-.0005), (.031,.0045), (.024,.0052)], 14, side(s,.0330).translation, side(s).to_euler(), ['brz','brz_e'], False)
        g.box('stl', (.007,.52,.0070), (s*.0355,.40,-.0335), (.028,0,0), .0014); g.box('stl', (.007,.22,.0070), (s*.0355,.62,.0245), (-.018,0,0), .0014)
        for y in (.17,.25,.33,.41,.49,.57,.64): riv(g, (s*.0388,y,-.0335+(y-.40)*.028), (s,0,0), .0031, .0018)
        for y in (.535,.595,.655,.715): riv(g, (s*.0388,y,.0245-(y-.62)*.018), (s,0,0), .0031, .0018)
        for y, z in ((.20,-.005), (.66,-.005)): clamp(g, s, .033, .046 if y < .4 else .042, y, z, .0092)
        # bearing blocks for the winch
        cut(g, 'lac', arc(.36,.070,.016,-10,190,6)+[(.318,.040), (.318,.030), (.402,.030), (.402,.040)], (), .009, s*.0385, .0014); turn(g, 'brz', [(.011,0), (.011,.004), (.007,.005)], 10, side(s,.0425,.36,.070).translation, side(s).to_euler(), ['brz','brz_e'], False)
        for y in (.326,.394): hexb(g, (s*.0385,y,.039), (0,0,1), .0045, .0040, washer=False)
        words(g, 'LINE GANG', .0090, s, .0333, .458, .0222)
    g.cyl('brz', .0225, .058, (0,0,0), XR, 12, line=False)
    g.lathe('glow_hush', [(.0232,-.0095), (.0232,-.0075)], 8, (0,0,0), XR, False, caps=False); g.lathe('glow_hush', [(.0232,.0075), (.0232,.0095)], 8, (0,0,0), XR, False, caps=False)
    cut(g, 'lac', [(.115,-.027), (.70,-.024), (.70,.024), (.115,.027)], [rnd([(y,-.014), (y+.075,-.014), (y+.075,.014), (y,.014)], .009) for y in (.14,.25,.42)], .005, -.0290, .0012, FLAT, line=False, both=False)
    cut(g, 'lac', [(.515,-.026), (.775,-.024), (.775,.024), (.515,.026)], [rnd([(.662,-.013), (.738,-.013), (.738,.013), (.662,.013)], .008)], .005, .0225, .0012, FLAT, line=False, both=False)
    for y in (.105,.36,.52): g.box('lac', (.053,.006,.044), (0,y,-.004 if y > .2 else -.012), bevel=0, line=False)
    g.box('stl', (.056,.030,.006), (0,.36,.030), bevel=.0012, line=False)
    for a, b in ((.115,.35), (.37,.51)): g.box('glow_hush', (.0030,b-a,.0025), (0,(a+b)/2,-.0255), bevel=0, line=False)
    # wrist: bearing housing with a bolted flange; cable fairlead with two bronze rollers; the drive that rolls the hand below the beam
    turn(g, 'lac', [(.030,.738), (.039,.746), (.039,.766), (.047,.768), (.047,.779), (.044,.782)], 14, rot=Y, tags=['lac_e','lac','lac_e','stl','stl_e'])
    for i in range(7): a = 2*pi*(i+.5)/7; hexb(g, (.0425*math.cos(a), .768, .0425*math.sin(a)), (0,-1,0), .0040, .0045, washer=False)
    for s in (-1, 1): cut(g, 'stl', arc(.700,.055,.010,0,180,4)+[(.684,.022), (.716,.022)], (), .005, s*.0205, .0010, line=False, both=False)       # bracket for the cable wheel, axle at (0, .70, .055)
    g.cyl('brz', .0050, .052, (0,.700,.055), XR, 6, line=False)
    turn(g, 'lac', [(.012,.565), (.021,.570), (.021,.640), (.017,.645), (.015,.694)], 10, (0,0,-.0440), Y, ['stl_e','lac','lac_e','stl']); rod(g, 'pol', (0,.690,-.044), (0,.770,-.040), .0065, 7)
    for y in (.585,.625): turn(g, 'stl', [(.0226,-.004), (.0226,.004)], 10, (0,y,-.044), Y, ['stl'], False); g.box('stl', (.010,.008,.016), (0,y,-.030), bevel=0, line=False)
    tube(g, 'brz', [(.012,.572,-.050), (.016,.50,-.050), (.016,.30,-.046), (.010,.26,-.030)], .0030, 4)
def drive():
    g = G('Cyl'); g.sm = .8
    turn(g, 'stl', [(.0110,-.0105), (.0165,-.0095), (.0165,.0095), (.0110,.0105)], 10, rot=XR, tags=['brz','stl','brz'])
    g.pipe('stl', [(0,.012,0), (0,.040,0)], [.011,.015], 8, 1, line=False)
    q = [(x*.0245, z*.0245) for x, z in ((1,.5), (.5,1), (-.5,1), (-1,.5), (-1,-.5), (-.5,-1), (.5,-1), (1,-.5))]
    def cap(m, y0, y1, b=.002): g.grid(m, [[(x*k, y, z*k) for x, z in q] for y, k in ((y0, 1-b/.0245), (y0+b, 1), (y1-b, 1), (y1, 1-b/.0245))], True, True, None, True, tags=[m+'_e', m, m+'_e'])
    cap('stl', .036, .062); cap('stl', .350, .378)
    turn(g, 'lac', [(.0200,.060), (.0200,.352)], 12, rot=Y); g.lathe('stl', [(.0215,.198), (.0215,.212)], 12, (0,0,0), Y, False, ['stl'], caps=False)
    for sx in (-1, 1):
        for sz in (-1, 1): rod(g, 'stl', (sx*.0182,.030,sz*.0182), (sx*.0182,.384,sz*.0182), .0024, 4); hexb(g, (sx*.0182,.378,sz*.0182), (0,1,0), .0042, .0050, washer=False)
    turn(g, 'brz', [(.0190,.378), (.0190,.392), (.0160,.399), (.0118,.400)], 12, rot=Y, tags=['brz','brz_e','grs'], line=False)
    for y in (.049,.362): turn(g, 'brz', [(.0065,.022), (.0065,.030), (.0045,.033)], 6, (0,y,0), tags=['brz','brz_e'], line=False)
    tube(g, 'brz', [(0,.049,.031), (0,.075,.037), (.003,.20,.030), (0,.335,.037), (0,.362,.031)], .0032, 5, 2)
    g = G('Rod'); g.lathe('pol', [(.0105,-.420), (.0110,-.418), (.0110,-.030), (.0090,-.028), (.0090,-.016)], 12, rot=Y, tags=['pol','pol','stl_e','stl'], line=False); ring(g, [(.011,-.30), (.011,-.012)], 7, kit.xf((0,0,0), Y))
    turn(g, 'stl', [(.0085,-.0105), (.0150,-.0095), (.0150,.0095), (.0085,.0105)], 12, rot=XR, tags=['brz','stl','brz']); hexb(g, (0,-.036,0), (0,1,0), .0118, .012, washer=False)
def small():
    g = G('Ring'); g.sm = .7
    turn(g, 'stl', [(.049,-.017), (.052,-.014), (.052,-.005), (.046,-.004), (.046,.001), (.052,.002), (.052,.013), (.036,.017)], 14, rot=Y, tags=['stl_e','stl','stl_e','ink','brz_e','brz','brz_e'])
    g.lathe('glow_hush', [(.0464,-.0022), (.0464,-.0008)], 14, (0,0,0), Y, False, caps=False)
    for i in range(8): a = 2*pi*i/8; riv(g, (.052*math.cos(a), -.009, .052*math.sin(a)), (math.cos(a),0,math.sin(a)), .0026, .0022)
    g = G('Pulley')
    turn(g, 'stl', [(.030,-.0070), (.036,-.0055), (.029,0), (.036,.0055), (.030,.0070)], 12, rot=XR, tags=['stl_e','pol','pol','stl_e'])
    for s in (-1, 1):
        M = side(s, .0066); turn(g, 'brz', [(.014,0), (.012,.006)], 8, M.translation, M.to_euler(), ['brz'], False); hexb(g, (s*.0120,0,0), (s,0,0), .0070, .0045, washer=False)
        for i in range(4): a = 2*pi*i/4; g.put([(s*.0071,.0215*math.cos(a)+.0050*math.cos(s*2*pi*j/6),.0215*math.sin(a)+.0050*math.sin(s*2*pi*j/6)) for j in range(6)], [tuple(range(6))], 'ink', [[(0,0)]*6], None, False)
    g = G('HoseBit'); g.sm = 1.2; g.lathe('rub', [(.0074,0), (.0084,.025), (.0074,.050)], 5, rot=Y, line=False, caps=False)      # no dark shell: it is dark enough and there are a hundred of them
    g = G('CableBit')
    for s in (-1, 1): g.lathe('pol', [(.0034,0), (.0034,.050)], 4, (s*.008,0,0), Y, False, caps=False)
    g = G('Winch'); turn(g, 'stl', [(.022,-.0325), (.036,-.0312), (.036,-.0275), (.027,-.0255), (.027,.0255), (.036,.0275), (.036,.0312), (.022,.0325)], 14, rot=XR, tags=['stl','stl_e','stl_e','ink','stl_e','stl_e','stl'])
    # rope laid on the drum in turns, a ratchet wheel, a pin that shows it turning
    g.lathe('pol', [q for i in range(5) for q in ((.0275, -.0245+i*.0098), (.0312, -.0196+i*.0098))]+[(.0275,.0245)], 8, (0,0,0), XR, False, caps=False)
    for s in (-1, 1):
        for i in range(2): a = 2*pi*i/2; hexb(g, (s*.0320,.027*math.cos(a),.027*math.sin(a)), (s,0,0), .0040, .0030, washer=False)
    cut(g, 'brz', [(k*math.cos(2*pi*(i+o)/12), k*math.sin(2*pi*(i+o)/12)) for i in range(12) for k, o in ((.0385,0), (.0325,.25))], (), .0040, .0296, .0006, line=False)
# ---------------------------------------------------------------- the Clasp's hand
def hand():
    p = G('Palm'); p.sm = .7
    turn(p, 'lac', [(.046,.013), (.049,.017), (.049,.026), (.041,.030), (.047,.056), (.044,.070), (.034,.080), (.026,.082), (.020,.074)], 14, rot=Y, tags=['stl_e','stl','stl_e','lac','lac','lac_e','stl','ink'])
    p.lathe('glow_hush', [(.0205,.0745), (.0120,.0775), (.0040,.0745)], 12, (0,0,0), Y, False)
    for i in range(3): a = pi*i/3; p.box('stl', (.044,.004,.0036), (0,.082,0), (0,a,0), .0008, line=False)
    for i in range(6): a = 2*pi*(i+.5)/6; hexb(p, (.0445*math.cos(a), .0262, .0445*math.sin(a)), (0,1,0), .0038, .0040, washer=False)
    for k, (x, z) in enumerate(T3):
        p.frame = Matrix(((-z, 0, x, x*.055), (0, 1, 0, .075), (x, 0, z, z*.055), (0, 0, 0, 1)))
        for s in (-1, 1): cut(p, 'lac', arc(0,0,.0215,-60,150,5)+[(-.040,.010), (-.054,-.002), (-.052,-.024), (-.012,-.024)], (), .0070, s*.0256, .0012, both=False); hexb(p, (s*.0291,0,0), (s,0,0), .0120, .0055)
        # short cylinder on the back of the palm: pushes the rack that turns the finger
        turn(p, 'stl', [(.0070,-.062), (.0112,-.060), (.0112,-.026), (.0080,-.023)], 8, (0,0,.0270), Y, ['stl_e','stl','brz_e'], True, sh=[(.0112,-.062), (.0112,-.024)]); rod(p, 'pol', (0,-.026,.0270), (0,.006,.0270), .0042, 6); p.box('stl', (.014,.012,.014), (0,-.046,.013), bevel=.0010, line=False)
        p.frame = Matrix(); a = 2*pi*k/3-pi/6; c, s = math.cos(a), math.sin(a)
        cut(p, 'stl', [(.030,.030), (.052,.036), (.054,.056), (.046,.100), (.0415,.082), (.032,.070)], (), .0085, 0, .0018, Matrix(((-s,c,0,0), (0,0,1,0), (c,s,0,0), (0,0,0,1))) @ Matrix(((1,0,0,0), (0,1,0,0), (0,0,1,0), (0,0,0,1))))      # blunt teeth between the fingers: what is held is pressed on these
    def quadrant(g, r, w=.010, n=4):
        """Toothed sector round the joint: the rack of the link before it lies on its rim at any angle."""
        P = []
        for i in range(n*2+1): a = math.radians(172-i*150/(n*2)); k = r if i % 2 else r*.86; P.append((k*math.cos(a), k*math.sin(a)))
        cut(g, 'brz', P+[(.006,-.004), (-.006,-.006)], (), w, 0, 0, line=False)
    def bone(g, L, r, w, prof):
        """Forged bone: rings (t, half width, top, bottom) with cut corners."""
        R = [[(sx*w*k*cx, L*t, (zt if cz > 0 else zb)*(1 if abs(cz) > .9 else .62)) for sx, cx, cz in ((1,1,.6), (1,.62,1), (-1,.62,1), (-1,1,.6), (-1,1,-.6), (-1,.62,-1), (1,.62,-1), (1,1,-.6))] for t, k, zt, zb in prof]; g.grid('lac', R, True, True, None, True)
    for n, L, r in (('Finger0', .20, .0260), ('Finger1', .17, .0225)):
        g = G(n); g.sm = .75; w = .0190 if n == 'Finger0' else .0165
        turn(g, 'stl', [(.009,-w*1.12), (r*.86,-w), (r*.86,w), (.009,w*1.12)], 10, rot=XR, tags=['brz','stl','brz']); quadrant(g, r)
        bone(g, L, r, w, ((.05,.80,r*.60,-r*.72), (.16,1.0,r*.92,-r*1.10), (.30,.92,r*.74,-r*1.02), (.52,.78,r*.55,-r*.80), (.70,.90,r*.62,-r*.86), (.80,1.0,r*.60,-r*.74)))
        u = .0218 if n == 'Finger0' else .0193; q = .0235 if n == 'Finger0' else .0202
        for s in (-1, 1): cut(g, 'stl', arc(L,0,r*.80,-120,120,5)+[(L*.72,r*.52), (L*.66,0), (L*.72,-r*.60)], (), .0048, s*(u+.0012), .0011, both=False); hexb(g, (s*(u+.0036),L,0), (s,0,0), r*.46, .0042); riv(g, (s*(u+.0034),L*.78,0), (s,0,0), .0028, .0020)
        # rack cylinder on the back; its rod touches the next quadrant
        turn(g, 'lac', [(.0055,L*.20), (.0092,L*.22), (.0092,L*.60), (.0065,L*.63)], 8, (0,0,q+.0045), Y, ['stl_e','lac','brz_e'], True, sh=[(.0092,L*.20), (.0092,L*.62)]); rod(g, 'pol', (0,L*.62,q+.0035), (0,L*1.02,q+.0020), .0042, 6)
        for t in (.28,.54): g.lathe('stl', [(.0102,-.0025), (.0102,.0025)], 7, (0,L*t,q+.0045), Y, False, caps=False)
        # gripping face: worn cross ridges
        for t in (.26,.40,.54): g.box('stl', (w*1.5,.0085,.0060), (0,L*t,-r*(1.02 if t < .3 else .92)), bevel=0, taper=1.25, line=False)
        g.box('glow_hush', (w*2.0*.80+.0020,L*.16,.0022), (0,L*.42,r*.02), bevel=0, line=False)
    g = G('Finger2'); g.sm = .75; r = .0195; w = .0145; L = .19
    turn(g, 'stl', [(.008,-w*1.12), (r*.86,-w), (r*.86,w), (.008,w*1.12)], 10, rot=XR, tags=['brz','stl','brz']); quadrant(g, .0195, .010)
    # hook: broad back, sharp inner edge, ground bright toward the point
    H = ((.04,.0095,.0085,-.0095,0), (.16,.0110,.0145,-.0130,0), (.30,.0105,.0155,-.0125,0), (.40,.0100,.0145,-.0125,1), (.52,.0092,.0130,-.0150,1), (.66,.0078,.0080,-.0195,1), (.80,.0060,-.0005,-.0275,1), (.91,.0038,-.0130,-.0350,1), (1.0,.0006,-.0325,-.0385,1))
    H = [(t, ww*1.42, zt*1.42+(.0065 if t > .85 else 0), zb*(1.42 if t < .75 else 1.32 if t < .85 else 1.12), m) for t, ww, zt, zb, m in H]
    R = [[(ww,L*t,zt*.62+zb*.38), (ww*.55,L*t,zt), (-ww*.55,L*t,zt), (-ww,L*t,zt*.62+zb*.38), (-ww*.72,L*t+(.004 if m else 0),zt*.25+zb*.75), (0 if m else -ww*.4,L*t+(.006 if m else 0),zb), (.0001 if m else ww*.4,L*t+(.006 if m else 0),zb), (ww*.72,L*t+(.004 if m else 0),zt*.25+zb*.75)] for t, ww, zt, zb, m in H]
    g.grid('lac', R, True, True, None, True, tags=['lac','lac','lac_e','stl','stl','pol','pol','pol'])
    for s in (-1, 1): cut(g, 'stl', rnd([(.050,-.008), (.085,-.012), (.095,-.004), (.090,.008), (.050,.010)], .004), (), .0035, s*.0160, .0009, line=False, both=False); hexb(g, (s*.0176,.060,.000), (s,0,0), .0042, .0032, washer=False); hexb(g, (s*.0174,.080,-.001), (s,0,0), .0042, .0032, washer=False)
    for t in (.24,.34): g.box('stl', (.019,.0080,.0060), (0,L*t,-.0200), bevel=0, line=False)
# ---------------------------------------------------------------- the Fan
def fan():
    h = G('FanHub'); h.sm = .7
    for s in (-1, 1):
        # fork arms from the wrist ring to the plates above and below the pack of ribs
        cut(h, 'lac', [(.010,-.030), (.036,-.038), (.075,-.034), (.075,.034), (.036,.038), (.010,.030)], [], .0080, s*.0265, .0016, FLAT); h.frame = Matrix.Translation((0,HUB,0)) @ (Matrix() if s > 0 else Matrix.Rotation(pi, 4, 'Y'))
        turn(h, 'lac', [(.050,.0200), (.060,.0225), (.060,.0275), (.055,.0300), (.042,.0310), (.039,.0370), (.024,.0385)], 15, tags=['stl','stl_e','stl','lac_e','lac','lac_e'])
        turn(h, 'brz', [(.0235,.0380), (.0235,.0440), (.0200,.0465)], 12, tags=['brz','brz_e'], line=False); hexb(h, (0,0,.0460), (0,0,1), .0150, .0090, washer=False); riv(h, (0,0,.0545), (0,0,1), .0052, .0045, 'brz', 6)
        for k in range(5): a = 2*pi*(k+.5)/5; hexb(h, (.0490*math.cos(a), .0490*math.sin(a), .0300), (0,0,1), .0050, .0042, washer=False)
        h.lathe('glow_hush', [(.0335,.0376), (.0295,.0384)], 15, (0,0,0), (0,0,0), False, caps=False)
        h.frame = Matrix()
    # stop ring: a toothed crown behind the ribs with two lugs where the outer ribs come to rest
    P = arc(HUB,0,.056,112,248,8)+arc(HUB,0,.038,248,112,8); cut(h, 'stl', P, (), .030, 0, .0016, FLAT)
    for s in (-1, 1): h.box('brz', (.012,.014,.034), (s*.0510,HUB-.023,0), (0,0,s*.6), .0018)
    turn(h, 'stl', [(.022,-.012), (.041,-.010), (.043,-.006), (.043,.002), (.030,.006)], 16, rot=Y, tags=['stl','stl_e','stl','stl_e']); h.cyl('pol', .0085, .040, (0,HUB,0), n=10, line=False); h.lathe('glow_hush', [(.0105,-.019), (.0105,.019)], 10, (0,HUB,0), (0,0,0), False, caps=False)
    # one rib with its blade: flat in XY, turning round Z at the origin; no thicker than the 4 mm between two ribs
    b = G('Blade'); b.sm = .35; r = random.Random(11)
    rt = [(.115,.012), (.20,.026), (.222,.022), (.31,.048), (.335,.040), (.47,.076), (.495,.066), (.60,.094), (.63,.080), (.70,.088), (.765,.062), (.805,.026)]; lf = [(.822,.002), (.775,-.030), (.752,-.026), (.66,-.057), (.59,-.064), (.57,-.054), (.42,-.046), (.24,-.020), (.115,-.010)]
    O = [(y, x) for y, x in rt+lf]; n = len(O); I = inset(O if area(O) > 0 else O[::-1], .0085); O = O if area(O) > 0 else O[::-1]; I = [(y*1.0, x) for y, x in I]; I = [(y+r.uniform(-.003,.003), x+r.uniform(-.0022,.0022)) for y, x in I]
    V = [(x, y, 0) for y, x in O]+[(x, y, .0014) for y, x in I]+[(x, y, -.0014) for y, x in I]; Fc = []; T = []
    for i in range(n): j = (i+1) % n; Fc += [(i, n+i, n+j, j), (i, j, 2*n+j, 2*n+i)]; T += ['glass_e' if i % 3 else 'glass']*2
    for t in tessellate_polygon([[Vector((y, x, 0)) for y, x in I]]): a, c, d = t; k = area([I[a], I[c], I[d]]) > 0; t = (a, c, d) if not k else (d, c, a); Fc += [tuple(n+i for i in t), tuple(2*n+i for i in t[::-1])]; T += ['glass']*2
    b.put(V, Fc, T, [[(V[i][1], V[i][0]) for i in f] for f in Fc], None, False); shell(b, [(x, y, z) for z in (-.0008,.0008) for y, x in O], [q for i in range(n) for q in ((i, n+(i+1) % n, (i+1) % n), (i, n+i, n+(i+1) % n))]+[q for t in tessellate_polygon([[Vector((y, x, 0)) for y, x in O]]) for q in ((lambda t: (tuple(t), tuple(n+i for i in t[::-1])))(t if area([O[i] for i in t]) > 0 else t[::-1]))]) 
    b.sm = .7; cut(b, 'rib', arc(0,0,.0185,100,260,5)+[(.035,-.0095), (.075,-.0062), (.12,-.0085), (.60,-.0058), (.800,-.0044), (.842,0), (.800,.0044), (.60,.0058), (.12,.0085), (.075,.0062), (.035,.0095)], (), .0040, 0, .0011, FLAT, line=False); b.lathe('brz', [(.0125,-.0021), (.0125,.0021)], 8, line=False)
    for y, q in ((.330,(.030,.022)), (.520,(.046,.030)), (.680,(.050,.034))):       # riveted claws that hold the glass
        w1, w2 = q; cut(b, 'lac', [(y-.026,0), (y+.004,-w2), (y+.017,-w2), (y+.002,0), (y+.017,w1), (y+.004,w1)], (), .0041, 0, 0, FLAT, line=False)
        riv(b, (0,y-.010,.0020), (0,0,1), .0040, .0010, 'stl', 4); riv(b, (0,y-.010,-.0020), (0,0,-1), .0040, .0010, 'stl', 4)
SEG = ['Seg0','Seg1','Seg2','Seg3']
NEW = ['Yoke','ShDrum','ShFork','Upper','Fore','Cyl','Rod','Ring','Pulley','HoseBit','CableBit','Winch','Palm','Finger0','Finger1','Finger2','FanHub','Blade']
def build(): shoulder(); upper(); fore(); drive(); small(); hand(); fan()
TAGS = ['lac','lac_e','stl','stl_e','pol','brz','brz_e','rub','mark','glass','glass_e','ink','grs','rib','rib_e']
GLASS = ('glass','glass_e'); STEEL = ('rib','rib_e','stl','stl_e','pol','brz','brz_e')
RENAME = {k: 'limb_steel' if k in STEEL else 'limb_glass' if k in GLASS else 'limb_black' for k in TAGS}
def paint(names, size):
    """Black stove lacquer over red lead over iron, chipped at the edges; oiled steel, bronze, ground tips; smoke-black glass."""
    a = Atlas('limbs', [(n, (i*3.,0,0)) for i, n in enumerate(names)], TAGS, size, margin=.0010, ao=.05, rays=12, step=.0012); on = a.on; p = a.p[on]; t = a.t[on]; N = len(p); is_ = lambda *k: np.isin(t, [TAGS.index(q) for q in k]); mx = lambda c, h, m: c+(rgb(h)-c)*np.asarray(m)[:, None]
    loc = p.copy(); loc[:, 0] -= np.round(loc[:, 0]/3)*3; ed = a.edge[on]; dirt = np.clip(1-a.ao[on], 0, 1)
    big = fbm(p, .11, 3, 1); mid = fbm(p, .022, 4, 2); fine = noise(p, .0021, 4); nib = fbm(p, .0060, 3, 7); C = np.zeros((N, 3), F); H = np.zeros(N, F); Ro = np.full(N, .4, F)
    lum = lambda k: 1+k*(nib-.5)
    # lacquer: deep, a little blue, clouded by wear; chips run in from every edge, with a rim of red lead
    m = is_('lac','lac_e'); f1 = fbm(p, .034, 3, 13); reach = .0052*sm(.55, .80, f1)*(.35+.65*sm(.40, .65, big))-.0002; q = ed+(nib-.5)*.0030; chip = np.clip(sm(reach+.0003, reach-.0003, q)*(.55+.45*sm(.45, .6, nib))+sm(.0011, .0004, ed)*sm(.40, .60, f1)*.55+sm(.860, .866, f1*.55+nib*.45), 0, 1); lead = np.clip(sm(reach+.0022, reach+.0010, q)*sm(.50, .62, f1), 0, 1)*(1-chip)
    scr = np.exp(-(np.abs(noise(p*np.array([1,.10,1], F), .0050, 21)-.5)/.012)**2)*sm(.52, .66, fbm(p, .05, 3, 23))
    c = np.broadcast_to(rgb('171a23'), (N, 3)).copy(); c = mx(c, '0b0d14', sm(.35, .75, big)*.7); c = mx(c, '262c3b', sm(.50, .85, mid)*.45); c = mx(c, '39435a', scr*.5); c = mx(c, '5a2c22', lead*.8); c = mx(c, '757b84', chip*(.70+.30*fine)); c = mx(c, '4e3a30', chip*sm(.50, .70, fbm(p, .010, 3, 41))*.7)
    C[m] = c[m]; Ro[m] = (.20+.14*mid+.10*fine+.26*chip+.10*lead)[m]; H += (-.00030*chip-.00010*lead+.00007*nib-.00005*scr)*m
    # steel: rolled and oiled, darker in the hollows, bright where hands and links rub
    m = is_('stl','stl_e'); br = np.exp(-(ed/(.0010+.0030*sm(.45, .75, mid)))**2); c = np.broadcast_to(rgb('363b44'), (N, 3)).copy(); c = mx(c, '22262e', sm(.40, .72, big*.5+mid*.5)*.7); c = mx(c, '5c4032', sm(.62, .76, fbm(p, .014, 4, 51))*.5); c = mx(c, '8e96a2', np.clip(br*.60+is_('stl_e')*.15+scr*.3, 0, 1)); c *= lum(.22)[:, None]; C[m] = c[m]; Ro[m] = (.30+.16*nib+.10*mid-.08*br)[m]; H += (.00010*nib-.00006*scr)*m
    # ribs of the Fan: dark spring steel, ground bright only along the very edge
    m = is_('rib','rib_e'); c = np.broadcast_to(rgb('4a505b'), (N, 3)).copy(); c = mx(c, '23272f', sm(.40, .65, mid)*.6); c = mx(c, '4e382e', sm(.55, .70, fbm(p, .014, 4, 51))*.5); c = mx(c, 'a2abb8', np.exp(-(ed/.0009)**2)*(.35+.6*sm(.42, .60, mid))); C[m] = c[m]; Ro[m] = (.26+.14*nib)[m]
    # ground and polished: fine drawn lines, thin brown film of grease
    m = is_('pol'); ln = noise(p*np.array([1,.03,1], F), .0011, 61); c = np.broadcast_to(rgb('9ba3ad'), (N, 3)).copy()*(.72+.45*ln)[:, None]; c = mx(c, '4a4032', sm(.52, .72, mid)*.6); C[m] = c[m]; Ro[m] = (.16+.10*ln+.14*sm(.5, .7, mid))[m]
    m = is_('brz','brz_e'); c = np.broadcast_to(rgb('7c5a34'), (N, 3)).copy(); c = mx(c, '3e3022', sm(.42, .70, mid)*.8); c = mx(c, '3f5a4e', sm(.60, .75, fbm(p, .012, 3, 71))*.5); c = mx(c, 'c8a066', np.clip(np.exp(-(ed/.0016)**2)*.75+is_('brz_e')*.2, 0, 1)); C[m] = c[m]; Ro[m] = (.30+.18*nib)[m]; H += .00006*nib*m
    # woven sheath: two crossing rows of thread
    m = is_('rub'); y = loc[:, 1]; an = np.arctan2(loc[:, 2], loc[:, 0]); w = .5+.5*np.sin(y*2*pi/.0050+an*4)*np.sin(y*2*pi/.0050-an*4); c = np.broadcast_to(rgb('23252c'), (N, 3)).copy(); c = mx(c, '5a5348', w*.55); C[m] = c[m]; Ro[m] = .62; H += .00030*w*m
    m = is_('mark'); c = np.broadcast_to(rgb('b9ae92'), (N, 3)).copy(); c = mx(c, '171a23', sm(.56, .64, nib*.6+mid*.4)*.75); C[m] = c[m]; Ro[m] = .5
    # glass: flakes struck off the edge leave shell-shaped ripples; almost black in the middle, smoke-blue where it is thin
    m = is_('glass','glass_e'); an = np.sin(ed/.0021*2*pi*(.6+.5*big)+6*mid); th = np.exp(-(ed/.010)**2); c = np.broadcast_to(rgb('07080c'), (N, 3)).copy(); c = mx(c, '0e111a', sm(.45, .75, big*.6+mid*.4)*.6); c = mx(c, '2e3a60', np.clip(th*.45+is_('glass_e')*.40, 0, 1)); c = mx(c, '7d8db8', np.clip(an, 0, 1)*th*.45); c = mx(c, 'b4c0dc', np.exp(-(ed/.0014)**2)*(.35+.65*sm(.35, .6, mid))); C[m] = c[m]; Ro[m] = (.08+.08*mid)[m]; H += .00012*an*th*m
    m = is_('ink'); C[m] = rgb('08090d'); Ro[m] = .7; m = is_('grs'); C[m] = rgb('2a2018'); Ro[m] = .25
    # old grease and soot gather in the corners, thick and brown round the pins
    k = sm(.30, .85, dirt)*(~is_('glass','glass_e')); C = mx(C, '0c0a0b', k*.72); Ro = Ro*(1-k*.25)
    full = lambda v, z=0.: (lambda b: (b.__setitem__(on, v), b)[1])(np.full((a.N, a.N)+v.shape[1:], z, F)); a.write(full(C), full(H), full(Ro, .3), full(sm(.55, .97, dirt)*.55), .8)
def make():
    import os; build(); ns = NEW
    for k in ns: normals(PARTS[k])
    paint(ns, int(os.environ.get('LIMB_PX', 4096))); finish([([(k, (0,0,0))], .06) for k in ns], rename=RENAME); c = {k: sum(gk.COUNT[k]) for k in ns}
    # per limb: 2 pulleys and 2 hoses of 25 pieces; one winch, one hand of three fingers, one fan
    arm = sum(c[k] for k in ('Yoke','ShDrum','ShFork','Upper','Fore','Cyl','Rod','Ring'))+2*c['Pulley']+50*c['HoseBit']; print('limbs:', {k: gk.COUNT[k] for k in ns}); print('one arm', arm, 'hand', c['Palm']+3*(c['Finger0']+c['Finger1']+c['Finger2']), 'fan', c['FanHub']+9*c['Blade'], 'both limbs:', 2*arm+2*c['Winch']+c['Palm']+3*(c['Finger0']+c['Finger1']+c['Finger2'])+c['FanHub']+9*c['Blade'])

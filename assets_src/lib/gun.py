"""The Lineman's gun and the two gloved hands that hold it. +Y is forward, +Z up, metres."""
import math, numpy as np
from mathutils import Matrix, Vector
from gearkit import *
import gearkit as gk
WEAR.update({'gunmetal': 'steel', 'steel': 'steel_hi', 'brass': 'brass_hi'})
DRUM = (0, .045, .012); HAMMER = (0, -.062, .030); BZ = .026
Y = (-pi/2, 0, 0); XR = (0, pi/2, 0)          # lathe axis along +Y / along X
def circ(cy, cz, r, a0, a1, n): return [(cy+r*math.cos(a0+(a1-a0)*i/n), cz+r*math.sin(a0+(a1-a0)*i/n)) for i in range(n+1)]

def gun():
    g = G('Gun')
    # frame: rear body, straps above and below the drum, front lug
    g.plate('gunmetal', [(.004,.040),(-.030,.0435),(-.050,.0405),(-.063,.031),(-.072,.017),(-.079,.001),(-.0785,-.010),(-.071,-.016),(-.058,-.020),(-.046,-.034),(.004,-.036)], .028, bevel=.0032)
    for s in (-1, 1):
        g.plate('gunmetal', [(-.004,.028),(-.026,.031),(-.043,.026),(-.056,.010),(-.050,-.004),(-.034,-.012),(-.026,-.024),(-.004,-.026)], .0022, s*.0145, .0008)          # side plate
        for y, z in ((-.0095,.0255),(-.046,.009),(-.012,-.019)): g.screw('steel', (s*.0156, y, z), (s,0,0), .0036, .0014)
        g.plate('steel', circ(-.028,.006,.0072,0,2*pi,11)[:-1], .003, s*.0160, .0007); g.screw('brass', (s*.0175,-.028,.006), (s,0,0), .0040, .0012)       # trigger pin
        g.plate('gunmetal', [(.0,-.022),(.012,-.030),(.090,-.030),(.090,-.024),(.012,-.0235)], .0022, s*.0100, .0006)
    g.lathe('gunmetal', [(.0315,-.0045),(.0315,.0030),(.0290,.0045),(.0290,.0045),(.012,.0052)], 28, (0,.0062,.012), Y)                  # recoil shield
    g.plate('gunmetal', [(.000,-.0365),(.088,-.0365),(.088,-.0245),(.000,-.0245)], .020, bevel=.0022)
    g.plate('gunmetal', [(-.046,.0415),(.104,.0440),(.104,.0525),(-.030,.0535),(-.046,.0500)], .0150, bevel=.0020)
    for i in range(7): g.box('gunmetal', (.0095,.0016,.0012), (0,.030+i*.0075,.0533), bevel=.0004, line=False)                               # anti-glare ribs on the strap
    g.plate('gunmetal', [(.079,-.0365),(.100,-.0365),(.112,-.022),(.119,.004),(.119,.043),(.104,.0525),(.079,.0525)], .0270, bevel=.0030)
    # hinge below the lug
    g.cyl('gunmetal', .0088, .0150, (0,.1010,-.0310), XR, 14, .0012)
    for s in (-1, 1): g.cyl('steel', .0092, .0070, (s*.0118,.1010,-.0310), XR, 14, .0012); g.screw('steel', (s*.0154,.1010,-.0310), (s,0,0), .0062, .0020)
    # break-open latch: T-bar with knurled ears
    g.plate('steel', [(-.056,.0465),(-.030,.0535),(-.018,.0535),(-.018,.0580),(-.034,.0600),(-.052,.0560)], .0110, bevel=.0014)
    for s in (-1, 1):
        g.cyl('steel', .0062, .0095, (s*.0125,-.042,.0520), XR, 12, .0012)
        for k in range(9): a = 2*pi*k/9; g.box('steel', (.0070,.0013,.0011), (s*.0125,-.042+.0062*math.cos(a),.0520+.0062*math.sin(a)), (a-pi/2,0,0), 0, line=False)
    for s in (-1, 1): g.plate('steel', [(-.018,.0530),(-.006,.0530),(-.008,.0605),(-.018,.0605)], .0030, s*.0042, .0007)                       # rear sight ears
    # barrel with octagon root, collars, clamps, porcelain, copper turns
    g.lathe('gunmetal', [(.0195,.112),(.0195,.121),(.0178,.123)], 8, (0,0,BZ), Y); g.lathe('steel', [(.0135,.118),(.0135,.345)], 18, (0,0,BZ), Y)
    pr = [(.0205,-.0155),(.0240,-.0130),(.0225,-.0085),(.0300,-.0030),(.0330,.0015),(.0318,.0050),(.0225,.0070),(.0200,.0115),(.0140,.0135)]
    for i in range(4):
        k = [1., 1., 1., .93][i]; g.lathe('ceramic', [(r*k if r > .015 else r, z) for r, z in pr], 20, (0,.1415+i*.0300,BZ), Y); g.lathe('rubber', [(.0165,-.0165),(.0185,-.0160),(.0185,-.0145),(.0165,-.0140)][1:3], 12, (0,.1415+i*.0300,BZ), Y, line=False, caps=False)
    def clamp(y, r, w, up):
        g.lathe('steel', [(r-.002,-w/2),(r,-w/2+.0008),(r,w/2-.0008),(r-.002,w/2)], 16, (0,y,BZ), Y); a = up
        M = Matrix.Translation((0,y,BZ)) @ Matrix.Rotation(a, 4, 'Y'); f = g.frame; g.frame = M
        for s in (-1, 1): g.box('steel', (.0030,w*.95,.0110), (s*.0035,0,r+.0045), bevel=.0008)
        g.cyl('brass', .0020, .0200, (0,0,r+.0062), XR, 8); g.cyl('brass', .0040, .0030, (.0075,0,r+.0062), XR, 6, .0005); g.cyl('steel', .0038, .0030, (-.0075,0,r+.0062), XR, 6, .0005); g.frame = f
    clamp(.2590, .0190, .0100, -.75); clamp(.1285, .0208, .0070, 2.3)
    g.pipe('copper', [(.0152*math.cos(a), .2675+.0031*a/(2*pi), BZ+.0152*math.sin(a)) for a in [2*pi*k/9 for k in range(67)]], .0016, 4, 1, (0,1,0), line=False)
    g.lathe('gunmetal', [(.0145,.2935),(.0168,.2945),(.0168,.3180),(.0150,.3195)], 18, (0,0,BZ), Y)
    for k in range(6): a = k*pi/3+.3; g.box('gunmetal', (.0040,.0200,.0022), (.0170*math.cos(a),.3063,BZ+.0170*math.sin(a)), (0,-a+pi/2,0), 0, line=False)
    g.lathe('steel', [(.0140,.3220),(.0182,.3235),(.0182,.3235),(.0182,.3300),(.0165,.3312),(.0165,.3335),(.0182,.3347),(.0182,.3440),(.0160,.3480),(.0118,.3490),(.0095,.3465)], 20, (0,0,BZ), Y, caps=False); g.lathe('ink_flat', [(.0096,.3466),(.0085,.3300)], 16, (0,0,BZ), Y, line=False)
    g.plate('steel', [(.312,.0425),(.343,.0425),(.341,.0480),(.336,.0600),(.332,.0605),(.320,.0480)], .0034, bevel=.0007); g.cyl('brass', .0017, .0050, (0,.3345,.0575), Y, 8, line=False)
    # rods below: ejector and tie rod with nuts, carried by the collars
    g.cyl('steel', .0040, .1420, (0,.190,-.0120), Y, 10); g.cyl('steel', .0062, .0120, (0,.2560,-.0120), Y, 12, .0010); g.cyl('gunmetal', .0066, .0100, (0,.1240,-.0120), Y, 12, .0010); g.plate('steel', [(.2540,-.017),(.2630,-.017),(.2630,.010),(.2540,.010)], .0060, bevel=.0008)
    # fuse on the left cheek: brass clips, glass tube with a quiet blue thread, cloth-covered wire to the first collar
    x, z = -.0205, .0345
    g.box('gunmetal', (.0050,.052,.0085), (-.0165,.0,z), bevel=.0010)
    for y in (-.021, .021): g.cyl('brass', .0050, .0085, (x,y,z), Y, 12, .0008); g.box('brass', (.0070,.0045,.0120), (x+.0010,y,z-.0005), bevel=.0008)
    g.cyl('blackglass', .0038, .0340, (x,0,z), Y, 10, line=False); [g.box('glow_hush', (.0011,.0330,.0011), (x-.0037*math.cos(q),0,z+.0037*math.sin(q)), (0,q,0), 0, line=False) for q in (.15, .95)]
    for k in range(3): g.lathe('steel', [(.0044,-.0007),(.0049,0),(.0044,.0007)], 8, (x,-.010+k*.010,z), Y, line=False)
    g.pipe('wire', [(x,.026,z),(-.022,.040,.0405),(-.0195,.062,.0470),(-.0170,.092,.0480),(-.0195,.114,.0440),(-.0165,.126,.0400)], .0019, 5, 2); g.pipe('wire', [(x,-.026,z),(-.0215,-.036,.0300),(-.0185,-.045,.0215),(-.0150,-.049,.0160)], .0019, 5, 2)
    # name plate, riveted on
    g.plate('plate', [(-.0065,-.0095),(-.0400,-.0095),(-.0400,.0030),(-.0065,.0030)][::-1], .0012, -.0172, .0004, M=Matrix.Translation((0,.060,-.0235)) if False else None) if False else None
    # guard, trigger, grip
    st = [(-1,-.32),(1,-.32),(1,.32),(-1,.32)]
    g.pipe('gunmetal', [(0,.036,-.0340),(0,.0345,-.0480),(0,.0270,-.0630),(0,.0100,-.0710),(0,-.0090,-.0700),(0,-.0230,-.0600),(0,-.0290,-.0480)], .0052, 4, 3, (1,0,0), sect=[(-.40,-1),(.40,-1),(.40,1),(-.40,1)])
    g.pipe('steel', [(0,.0010,-.0330),(0,.0035,-.0430),(0,.0065,-.0510),(0,.0125,-.0590)], [.0042,.0040,.0034,.0026], 4, 3, (1,0,0), sect=[(-.8,-1),(.8,-1),(.8,1),(-.8,1)])
    ax = [(-.0265,-.020,.0150,.0235),(-.0300,-.040,.0150,.0215),(-.0350,-.065,.0160,.0215),(-.0410,-.090,.0170,.0225),(-.0475,-.115,.0175,.0240),(-.0530,-.137,.0180,.0265)]
    def at(t): t = t*(len(ax)-1); i = min(int(t), len(ax)-2); f = t-i; return [a+(b-a)*f for a, b in zip(ax[i], ax[i+1])]
    def ring(t, k, n=14):
        y, z, rx, ry = at(t); c = lambda a: math.copysign(abs(a)**.8, a); return [((rx+k)*c(math.cos(2*pi*(i+.5)/n)), y+(ry+k)*c(math.sin(2*pi*(i+.5)/n)), z+.0035*math.sin(2*pi*(i+.5)/n)) for i in range(n)]
    g.grid('grip', [ring(i/5, 0) for i in range(6)])
    for i in range(9): t = .03+i*.066; g.grid('tape', [ring(t, .0004), ring(t+.004, .0016), ring(t+.066, .0011)], line=False, caps=False)
    g.grid('brass', [ring(.955, .0002), ring(.965, .0022), ring(1.0, .0030), ring(1.045, .0020), ring(1.06, -.004)]); g.screw('steel', (0,-.0540,-.1445), (0,-.25,-1), .0055, .002)
    g.pipe('steel', [(0,-.0790+.0075*math.cos(a),-.1440+.0085*math.sin(a)) for a in [2*pi*k/12 for k in range(12)]], .0016, 6, 1, (1,0,0), closed=True)
    for s in (-1, 1): g.screw('brass', (s*.0180,-.0465,-.1115), (s,0,0), .0048, .0018)
    d = G('Drum'); d.sm = .55; n = 42
    def fl(a, y):    # six flutes, open to the front
        k = abs((a/(pi/3)) % 1-.5); e = float(sm(-.010, .002, y)); return 1-(.135 if k < .1 else 0.)*e
    d.lathe('steel', [(.0270,-.0310),(.0310,-.0295),(.0310,-.0200),(.0310,-.0100),(.0310,-.0040),(.0310,.0020),(.0310,.0285),(.0292,.0310)], n, (0,0,0), Y, squash=fl)
    for i in range(6):
        a = i*pi/3+pi/3*.0; x, z = .0195*math.cos(a+pi/6), .0195*math.sin(a+pi/6)
        d.cyl('ink_flat', .0068, .0006, (x,.0311,z), Y, 9, line=False); d.lathe('brass', [(.0078,-.0332),(.0078,-.0312)], 9, (x,0,z), Y, line=False); d.cyl('steel', .0026, .0004, (x,-.0334,z), Y, 6, line=False)
        b = a+pi/6; d.box('gunmetal', (.0050,.0075,.0016), (.0310*math.cos(b),-.0235,.0310*math.sin(b)), (0,-b+pi/2,0), 0, line=False)
    d.cyl('gunmetal', .0072, .0040, (0,.0325,0), Y, 12, .0008)
    h = G('Hammer')
    h.plate('steel', [(-.0060,-.0080),(.0080,-.0080),(.0085,.0060),(.0110,.0160),(.0100,.0220),(.0020,.0240),(-.0050,.0290),(-.0160,.0345),(-.0235,.0350),(-.0240,.0315),(-.0150,.0275),(-.0095,.0170)], .0085, bevel=.0012)
    for k in range(5): h.box('steel', (.0098,.0012,.0014), (0,-.0225+k*.0026,.0352-.0002*k*k*.6), (.25,0,0), .0003, line=False)
    h.plate('steel', [(-.0140,.0310),(-.0250,.0345),(-.0250,.0305),(-.0150,.0265)], .0135, bevel=.0012); h.screw('brass', (.0043,.0,.0), (1,0,0), .0042, .0012); h.screw('brass', (-.0043,.0,.0), (-1,0,0), .0042, .0012)

# ---------------------------------------------------------------- hands
unit = lambda v: np.asarray(v, F)/np.linalg.norm(v)
class Hand:
    """fingers: [(points, radii, outward direction at the knuckle)], bones: [(a, b, ra, rb)], arm: axis of the forearm."""
    def __init__(s, fingers, bones, arm, back, seed):
        s.fi, s.bones, s.arm, s.back, s.seed = fingers, bones, Rope(arm), unit(back), seed; s.ax = unit(s.arm.P[np.searchsorted(s.arm.s, .05)]-s.arm.P[0]); s.segs = []
        for k, (P, r, out) in enumerate(fingers):
            P = [np.asarray(q, F) for q in P]; n = len(P)-1
            for i in range(n):
                u = unit(P[i+1]-P[i]); pre = unit(P[i]-P[i-1]) if i else None; nxt = unit(P[i+2]-P[i+1]) if i < n-1 else None; o = np.zeros(3, F)
                if pre is not None: o += pre-u
                if nxt is not None: o += u-nxt
                if np.linalg.norm(o) < .15 or i == 0: o = o*.3+np.asarray(out, F)
                o = unit(o-u*(o@u)); s.segs.append((k, i, P[i], P[i+1], r[i], r[i+1], u, o, np.cross(u, o), i == n-1))
    def fingers(s, p):
        d = {}
        for k, i, a, b, ra, rb, u, o, w, last in s.segs:
            e = cone(p, a, b, ra, rb); d[k] = e if k not in d else smin(d[k], e, .005)
            if i: e = np.linalg.norm(p-a-o*ra*.32, axis=-1)-ra*.86; d[k] = smin(d[k], e, .006)       # knuckle
        return d
    def base(s, p):
        D = s.fingers(p); f = None
        for k in D: f = D[k] if f is None else smin(f, D[k], .0022)
        b = None
        for a, c, ra, rb in s.bones: e = cone(p, a, c, ra, rb); b = e if b is None else smin(b, e, .016)
        A, S, _ = s.arm(p); S = (p-s.arm.P[0])@s.ax; w = np.maximum(A-(.0285+.10*np.clip(S-.01, 0, .05)), np.maximum(S-.075, -S-.03)); b = smin(b, w, .022); return smin(f, b, .010)
    def relief(s, p):
        """Height of seams, creases and folds (metres)."""
        sh = p.shape[:-1]; H = np.zeros(sh, F); best = np.full(sh, 1e9, F); G_ = np.zeros(sh, F); T = np.zeros(sh, F); near = np.full(sh, 1e9, F)
        for k, i, a, b, ra, rb, u, o, w, last in s.segs:
            q = p-a; L = float(np.linalg.norm(b-a)); t = q@u; d = cone(p, a, b, ra, rb); m = d < best; r = q-t[..., None]*u; rr = np.linalg.norm(r, axis=-1)+1e-6; co = (r@o)/rr; si = (r@w)/rr
            h = np.zeros(sh, F); sd = rr*np.arcsin(np.clip(co+.10, -1, 1)); h += .0008*np.exp(-(sd/.0010)**2)-.0005*np.exp(-((np.abs(sd)-.0024)/.0009)**2)       # side seam
            st = np.exp(-((sd-.0030)/.00055)**2)*(np.sin(t*2*pi/.0036) > -.1); h += .0005*st; wob = (noise(p, .004, 3+k)-.5)*.0025
            for J, on in ((0., i > 0), (L, not last)):
                if not on: continue
                x = t-J+wob
                for c, dp in ((-.0052, .00055), (-.0018, .0009), (.0018, .0009), (.0050, .0006)): h -= dp*np.exp(-((x-c)/.00085)**2)*sm(-.1, .55, co)*sm(.95, .4, np.abs(si))
                h -= .0014*np.exp(-((x)/.0014)**2)*sm(.2, -.5, co); h += .0006*np.exp(-(x/.009)**2)*sm(.3, .9, co)
            h -= .0008*np.abs(np.sin((t+si*.004+noise(p, .012, 9)*.012)*2*pi/.011))**8*sm(.3, -.4, co)*.8; H = np.where(m, h, H); G_ = np.where(m, st, G_); T = np.where(m, (t/L if last else 0)*np.ones(sh, F), T); best = np.minimum(best, d); near = np.minimum(near, np.abs(d))
        palm = sm(.0015, .006, best); h = np.zeros(sh, F); th = np.zeros(sh, F); out = p@s.back
        K = [np.asarray(P[0], F) for P, _, _ in s.fi[:4]]; W = s.arm.P[0]
        for i in range(3):                                   # the three darts on the back of a work glove
            a = (K[i]+K[i+1])/2+s.back*.012; b = a+(W+s.back*.03-a)*.62; ba = b-a; t = np.clip(((p-a)@ba)/(ba@ba), 0, 1); v = p-a-t[..., None]*ba; v = v-(v@s.back)[..., None]*s.back; e = np.linalg.norm(v, axis=-1); f = sm(-.01, .004, (p-a-t[..., None]*ba)@s.back)
            h += (.0010*np.exp(-(e/.0013)**2)-.0004*np.exp(-((e-.0034)/.0012)**2))*f; th = np.maximum(th, np.exp(-((e-.0026)/.0005)**2)*(np.sin(t*np.linalg.norm(ba)*2*pi/.0036) > -.1)*f)
        n1 = noise(p, .020, s.seed); n2 = noise(p, .007, s.seed+4); A, _, _ = s.arm(p); S = (p-s.arm.P[0])@s.ax; e1 = unit(np.cross(s.ax, s.back)); an = np.arctan2((p-s.arm.P[0])@e1, (p-s.arm.P[0])@np.cross(e1, s.ax))
        h -= .0013*np.abs(np.sin((S+n1*.020+.006*np.sin(an*2))*pi/.0095))**7*sm(-.035, .0, S)*sm(.045, .015, S); h -= .0010*np.exp(-((n1-.5)/.035)**2)*sm(.35, .65, n2)
        return H*(1-palm)+h*palm, np.where(palm > .5, th, G_), T*(1-palm), palm
    def cuff(s, p):          # stiff gauntlet, open at the back
        A, S, a = s.arm(p); r = .0325+.24*np.clip(S-.018, 0, 1)+.0016*np.sin(a*3+1+S*30)*sm(.03, .09, S)+.0022*np.sin(a*2+s.seed); return np.maximum(np.abs(A-r)-.0017, np.maximum(S-.098-.002*np.sin(a*2), .014-S))
    def cuffrel(s, p):
        A, S, a = s.arm(p); e = .098-S; h = .0009*sm(.0085, .0075, e)-.0006*np.exp(-((e-.0090)/.0008)**2); st = (np.exp(-((e-.0060)/.0006)**2))*(np.sin(a*.045/.0038*2*pi) > -.1); da = (a-1.2+pi) % (2*pi)-pi; sd = np.abs(da)*A
        h += .0010*np.exp(-(sd/.0013)**2); st = np.maximum(st, np.exp(-((sd-.0034)/.0006)**2)*(np.sin(S*2*pi/.0038) > -.1)); n = noise(p, .016, s.seed); h += .0005*st-.00045*np.abs(np.sin((S+n*.022+.008*np.sin(a*2+1))*pi/.016))**6*sm(.09, .04, S); return h, st, n
    def fold(s, S, a, p):
        n = noise(p, .045, s.seed+2)-.5; n2 = noise(p, .10, s.seed+3)-.5; f = lambda x: 1-np.abs(np.sin(x*pi))**.75*1.6
        bunch = f(S/.034+.45*np.sin(a+s.seed)+n*1.5)*sm(.30, .10, S); el = f(S/.052+.8*np.sin(a*1+2.2)+n2*2.0+n*.8)*sm(.16, .34, S)*.8; long = f(a*1.27+S*9+n2*2.5)*.35; return -(bunch*.0085+el*.0085+long*.0050)
    def sleeve(s, p):
        A, S, a = s.arm(p); r = .046+.017*sm(.085, .125, S)+.030*np.clip(S-.12, 0, .5); return np.maximum((A-r-s.fold(S, a, p))*.72, np.maximum(S-.56, .070-S))
    def sleeverel(s, p):
        A, S, a = s.arm(p); da = (a+.9+pi) % (2*pi)-pi; sd = da*.055; seam = .0014*np.exp(-((sd-.0015)/.0016)**2)-.0014*np.exp(-((sd+.0016)/.0010)**2); st = np.exp(-((sd-.0055)/.0007)**2)*(np.sin(S*2*pi/.0055) > 0); n = noise(p, .022, 40); fine = -.0010*np.abs(np.sin((S+a*.010+n*.034)*pi/.017))**6*noise(p, .05, 41); return seam-.0004*st+fine, st, n

def hands():
    yf = lambda z: -.001-(-.018-z)*.176; R_ = []
    zs = [-.0415, -.0625, -.0850, -.1070]
    R_.append(([(.0365,-.032,-.0405),(.0335,.004,-.0415),(.0205,.0215,-.0465),(.0030,.0190,-.0490)], [.0122,.0112,.0104,.0092], (1,.3,.2)))
    for k in (1, 2, 3): z = zs[k]; y = yf(z)-.006*0; q = [0,.0122,.0119,.0110][k]; R_.append(([(.0385,y-.030,z+.004),(.0345,y+.0125,z),(.0040,y+.0185,z-.001),(-.0235,y+.0045,z-.002)][:4], [q, q*.96, q*.92, q*.84], (1,.2,0)))
    R_.append(([(.0170,-.0900,-.0480),(-.0100,-.0880,-.0300),(-.0300,-.0560,-.0235),(-.0310,-.0240,-.0275)], [.0170,.0150,.0132,.0112], (0,-1,.5)))
    a = (.0290,-.1090,-.0830); bones = [((.026,-.104,-.066+(-.0095)*k), (.0365,[-.032,-.040,-.045,-.050][k],[-.0415,-.0600,-.0815,-.1030][k]), .0165, .0130) for k in range(4)]+[((.022,-.105,-.080), (.0165,-.088,-.050), .020, .0175), ((.020,-.100,-.095), (.016,-.078,-.110), .017, .0145)]
    r = Hand(R_, bones, [a, (.036,-.135,-.094), (.050,-.190,-.120), (.112,-.375,-.205), (.200,-.620,-.300)], (1,-.25,.25), 1)
    L_ = []; zl = [-.0890, -.1100, -.1305, -.1500]
    for k in range(4): z = zl[k]; y = max(yf(z), -.0235); q = [.0117,.0120,.0116,.0106][k]; L_.append(([(-.0570,y+.001,z-.001),(-.0440,y+.0385,z),(-.0080,y+.0445,z-.0005),(.0230,y+.0350,z-.001)], [q, q*.96, q*.92, q*.84], (-1,.4,0)))
    L_.append(([(-.0500,-.0830,-.1180),(-.0590,-.0560,-.0830),(-.0555,-.0190,-.0640),(-.0455,.0130,-.0560)], [.0175,.0148,.0130,.0110], (-1,-.2,.6)))
    a = (-.0580,-.0980,-.1520); bl = [((-.0575,-.094,-.138-.0085*k), (-.0560,yf(zl[k])*0-.010-.006*k,zl[k]-.001), .0165, .0130) for k in range(4)]+[((-.0560,-.098,-.146), (-.0500,-.083,-.118), .020, .0180), ((-.050,-.092,-.160), (-.030,-.055,-.160), .016, .0140)]
    l = Hand(L_, bl, [a, (-.0680,-.124,-.166), (-.1000,-.180,-.197), (-.2050,-.360,-.285), (-.3400,-.560,-.380)], (-1,-.25,.2), 5)
    for nm, h in (('HandR', r), ('HandL', l)):
        g = G(nm); P = np.concatenate([np.array(q[0], F) for q in h.fi]+[h.arm.P[:3]]); lo, hi = P.min(0)-.036, P.max(0)+.036
        full = lambda p, h=h: h.base(p)-h.relief(p)[0]*.6-(fbm(p, .024, 2, 77)-.5)*.0022
        g.soft(full, lo, hi, .0016, 2200, 'glove', .46, h.base)
        P = h.arm; tot = P.s[-1]
        def on(S, a, r): i = int(np.clip(np.searchsorted(P.s, S)-1, 0, len(P.d)-1)); f = np.clip((S-P.s[i])/P.l[i], 0, 1); d = P.d[i]; j = min(i+1, len(P.d)-1); k = max(0, (f-.5)) if j != i else 0; u = P.u[i]*(1-k)+P.u[j]*k; w = np.cross(P.d[i]*(1-k)+P.d[j]*k, u); c = P.P[i]+(P.P[i+1]-P.P[i])*f; return (c+(u*math.cos(a)+w*math.sin(a))*r).tolist()
        cr = lambda S, a: float(.0325+.24*max(S-.018, 0)+.0016*math.sin(a*3+1+S*30)*sm(.03, .09, S)+.0022*math.sin(a*2+h.seed))
        n = 18; an = [2*pi*k/n for k in range(n)]; rg = [(.012,-.004),(.014,.0008),(.026,.0014),(.045,.0010),(.064,.0016),(.082,.0012),(.0955,.0022),(.0980,.0014),(.0978,-.0014),(.080,-.0030)]
        g.grid('cuff', [[on(S+.002*math.sin(a*2)*(S > .09), a, cr(S, a)+e) for a in an] for S, e in rg], caps=False, own=True)
        n = 20; an = [2*pi*k/n for k in range(n)]; Ss = [.074,.090,.100,.110,.120,.130,.141,.153,.166,.180,.195,.211,.228,.246,.266,.288,.312,.338,.367,.400,.44,.49,.55]
        g.grid('sleeve', [[on(S, a, float(.040+.023*sm(.074, .118, S)+.030*max(S-.12, 0))+float(h.fold(np.float32(S), np.float32(a), np.array(on(S, a, .06), F)))*float(sm(.07,.1,S))) for a in an] for S in Ss], caps=False, own=True)
        # wrist strap with buckle
        o = h.arm.P; d = h.arm.d[1]; u = h.arm.u[1]; w = np.cross(d, u); i = np.searchsorted(h.arm.s, .022)-1; c = h.arm.P[i]+h.arm.d[i]*(.022-h.arm.s[i]); d, u = h.arm.d[i], h.arm.u[i]; w = np.cross(d, u); rr = lambda a, s: float(.0355+.24*max(s-.018, 0)+.0022*math.sin(a*2+h.seed))
        g.grid('strap', [[tuple(c+d*q+(u*math.cos(t)+w*math.sin(t))*(rr(t, .022+q)+e)) for t in [2*pi*k/26 for k in range(26)]] for q, e in ((-.0068,-.0005),(-.0064,.0017),(.0064,.0017),(.0068,-.0005))], caps=False)
        t = 1.9 if nm == 'HandR' else 1.2; out = u*math.cos(t)+w*math.sin(t); M = Matrix(np.stack([np.cross(out, d), d, out], 1).tolist()).to_4x4(); M.translation = Vector((c+out*(rr(t, .022)+.0030)).tolist()); g.frame = M
        g.pipe('brass', [(-.0085,-.0095,0),(.0085,-.0095,0),(.0085,.0095,0),(-.0085,.0095,0)], .0015, 6, 1, closed=True); g.cyl('brass', .0011, .0190, (0,0,.0003), (pi/2,0,0), 6); g.box('brass', (.0095,.0018,.0014), (.0045,0,.0012), bevel=.0004, line=False)
        for q in (-.016, -.023): g.cyl('ink_flat', .0012, .0002, (q,0,-.0009), n=8, line=False)
        g.box('strap', (.0045,.0165,.0050), (.015,0,-.0005), bevel=.0010); g.frame = Matrix()
    return r, l

# ---------------------------------------------------------------- pictures
METAL = ['gunmetal','steel','steel_hi','brass','brass_hi','copper']
def paint_gun():
    a = Atlas('gun', [('Gun',(0,0,0)),('Drum',DRUM),('Hammer',HAMMER)], METAL, 2048, [('HandR',(0,0,0)),('HandL',(0,0,0))], margin=.0015, ao=.03)
    on = a.on; p = a.p[on]; t = a.t[on]; n = a.n[on]; N = len(p); is_ = lambda *k: np.isin(t, [METAL.index(q) for q in k]); pr = p/np.array([1, 3., 1], F)
    big = fbm(p, .045, 5, 1); mid = fbm(p, .012, 4, 2); fine = noise(p, .0011, 3); fine2 = noise(p, .0022, 5); ed = a.edge[on]; ao = a.ao[on]
    wear = np.exp(-(ed/(.0003+.0018*fbm(p, .010, 4, 7)**2))**2)*sm(.38, .72, mid*.6+big*.6); rub = sm(.62, .82, fbm(p*np.array([1,.55,1], F), .030, 5, 11))*sm(.5, .9, ao)
    im = np.zeros((a.N, a.N), F); r = np.random.default_rng(4); from PIL import Image, ImageDraw; sc = Image.new('L', (a.N, a.N), 0); d = ImageDraw.Draw(sc)
    for i in range(5200): x, y = r.random(2)*a.N; L = r.exponential(26)+5; q = r.normal(0, .35)+(pi/2 if r.random() < .4 else 0); d.line([x, y, x+L*math.cos(q), y+L*math.sin(q)], fill=int(r.integers(60, 255)), width=1 if r.random() < .9 else 2)
    sc = gf(np.asarray(sc, F)/255, .5)[on]; pit = sm(.80, .93, fine2)*sm(.55, .8, fbm(p, .02, 3, 9)); lath = .5+.5*np.sin(p[:, 1]*2*pi/.00085); dirt = np.clip(1-ao, 0, 1); rust = sm(.60, .80, fbm(p, .016, 5, 21)+dirt*.25-.05)
    C = np.zeros((N, 3), F); H = np.zeros(N, F); Ro = np.full(N, .4, F); mx = lambda c, h, m: c+(rgb(h)-c)*m[:, None]
    # blued steel gone brown at the edges, silver where hands and holster rub
    m = is_('gunmetal'); c = np.broadcast_to(rgb('363d48'), (N, 3)).copy(); c = mx(c, '1e232c', big*.8); c = mx(c, '5e5648', sm(.5, .9, mid)*.40); c = mx(c, '6c7074', rub*.5); c = mx(c, 'b4b2aa', np.clip(wear*.9, 0, 1)); C[m] = c[m]; Ro[m] = (.30+.16*fine+.12*mid-.08*wear)[m]
    m = is_('steel','steel_hi'); c = np.broadcast_to(rgb('6e7277'), (N, 3)).copy(); c = mx(c, '484d55', big*.8); c = mx(c, '7c6c56', sm(.55, .9, mid)*.45); c = mx(c, 'c0beb6', np.clip(wear+rub*.25, 0, 1)); hi = is_('steel_hi'); c[hi] = mx(c, '9c9a94', .5*np.ones(N, F))[hi]; C[m] = c[m]; Ro[m] = (.24+.14*fine+.16*mid)[m]
    m = is_('brass','brass_hi'); c = np.broadcast_to(rgb('a8803e'), (N, 3)).copy(); c = mx(c, '5e4826', big*.8); c = mx(c, '4c6a58', sm(.45, .9, dirt+mid*.5-.2)*.5); c = mx(c, 'f0d48c', np.clip(wear+is_('brass_hi')*.4, 0, 1)); C[m] = c[m]; Ro[m] = (.26+.16*fine+.14*mid)[m]
    m = is_('copper'); c = np.broadcast_to(rgb('a8603a'), (N, 3)).copy(); c = mx(c, '4e3426', big*.8); c = mx(c, '4e7a68', sm(.62, .8, mid)*.6); C[m] = c[m]; Ro[m] = .32
    rs = rust*(1-wear)*np.where(is_('gunmetal','steel','steel_hi'), 1, 0)*.75; C = mx(C, '6a4028', rs*(.5+.5*fine)); C = mx(C, 'b8b8b6', sc*.35*(1-rs)); C = mx(C, '17181c', sm(.30, .85, dirt)*.70); C = C*(1-.5*pit)[:, None]
    H += -.00006*sc-.00025*pit+.00010*rs*fine+.00005*fine-.00020*wear*mid+.00005*lath*is_('steel')*(1-rs); Ro += .35*rs+.18*sc+.3*sm(.4, .9, dirt)
    # stamped words on the side plates and the lug
    ink = np.zeros(N, F)
    for s in (-1, 1):
        side = (n[:, 0]*s > .8)
        for txt, h, cy, cz in (('NOONDAY', .0058, -.0285, .0190), ('L&P', .0056, -.0150, -.0070), ('No VII', .0042, .0990, .0320), ('LINE', .0052, .0990, .0200), ('TOOL', .0052, .0990, .0125)):
            d_ = textdist(txt.upper(), h, p[:, 1]*(-1 if s < 0 else 1)*-1*-1, p[:, 2], cy*(-1 if s < 0 else 1), cz) if False else textdist(txt.upper(), h, p[:, 1]*s, p[:, 2], cy*s, cz); e = sm(.00040, .00022, d_)*side*(.45+.55*sm(.3, .6, mid)); H -= e*.00022; ink = np.maximum(ink, e*.9)
    full = lambda v, z=0.: (lambda o: (o.__setitem__(on, v), o)[1])(np.full((a.N, a.N)+v.shape[1:], z, F))
    a.write(full(C), full(H), full(Ro, .5), full(np.maximum(ink, sm(.55, .95, dirt)*.55)), .8)
def textdist(txt, h, u, v, cu, cv, track=.28):
    k = h/6; adv = [(3 if c in 'I ' else 4)*k+h*track*.6 for c in txt]; x = cu-(sum(adv)-h*track*.6)/2; D = np.full(u.shape, 1., F); near = (np.abs(v-cv) < h) & (np.abs(u-cu) < sum(adv)); U, W = u[near], v[near]; d = np.full(U.shape, 1., F)
    for c, a in zip(txt, adv):
        for ln in kit.GLYPH.get(c, []):
            for p, q in zip(ln, ln[1:]):
                ax, ay, bx, by = x+p[0]*k, cv-h/2+p[1]*k, x+q[0]*k, cv-h/2+q[1]*k; vx, vy = bx-ax, by-ay; t = np.clip(((U-ax)*vx+(W-ay)*vy)/(vx*vx+vy*vy), 0, 1); d = np.minimum(d, np.hypot(U-ax-t*vx, W-ay-t*vy))
        x += a
    D[near] = d; return D
def tex2(name, q):
    from PIL import Image; d = os.path.join(kit.OUT, 'tex'); T = TEX.get(name)
    if T is None: T = TEX[name] = np.dstack([np.asarray(Image.open(f'{d}/{name}_a.png'), F)/255, np.asarray(Image.open(f'{d}/{name}_n.png'), F)[..., 2:]/255])
    S = T.shape[0]; x = q[:, 0]*S; y = q[:, 1]*S; x0 = np.floor(x).astype(int); y0 = np.floor(y).astype(int); fx = (x-x0)[:, None].astype(F); fy = (y-y0)[:, None].astype(F); return (T[y0 % S, x0 % S]*(1-fx)+T[y0 % S, (x0+1) % S]*fx)*(1-fy)+(T[(y0+1) % S, x0 % S]*(1-fx)+T[(y0+1) % S, (x0+1) % S]*fx)*fy
TEX = {}
def tex3(name, tile, p, n, uv=None):
    """Tiled picture wrapped round a body (three directions, blended), or laid along uv. Returns colour, ink, roughness, height."""
    if uv is not None: r = tex2(name, uv/tile)
    else:
        w = np.abs(n)**8; w /= w.sum(1, keepdims=True); r = 0
        for i, ax in enumerate(([1, 2], [0, 2], [0, 1])): r = r+tex2(name, p[:, ax]/tile+i*.37)*w[:, i:i+1]
    return r[:, :3], r[:, 3], r[:, 4], r[:, 5]
def paint_hands(r, l, name, TG, size):
    a = Atlas(name, [('HandR',(0,0,0)),('HandL',(0,0,0))], TG, size, [('Gun',(0,0,0)),('Drum',DRUM)], margin=.0015, ao=.05)
    on = a.on; p = a.p[on]; n = a.n[on]; t = a.t[on]; o = a.own[on]; N = len(p); ao = a.ao[on]; C = np.zeros((N, 3), F); H = np.zeros(N, F); Ro = np.zeros(N, F); ink = np.zeros(N, F); mx = lambda c, h, m: c+(rgb(h)-c)*np.asarray(m)[:, None]
    for oi, h in enumerate((r, l)):
        for ti, tag in enumerate(TG):
            m = (t == ti) & (o == oi)
            if not m.any(): continue
            q, nn = p[m], n[m]; big = fbm(q, .05, 4, 5+oi); mid = fbm(q, .014, 4, 8)
            if tag == 'sleeve':
                A_, S_, a_ = h.arm(q); c, k, rg, hh = tex3('wool', .30, q, nn, np.stack([S_, a_*.3/(2*pi)*1.0], 1)); rel, st, _ = h.sleeverel(q); fo = h.fold(S_, a_, q); c = c*np.array([.27,.31,.40], F); c = c*(.7+.6*big)[:, None]; c = c*(1+sm(.002, .008, fo)*.5-sm(-.001, -.006, fo)*.45)[:, None]; C[m] = c; H[m] = rel*1.6+(hh-.5)*.0011; Ro[m] = rg-.12; ink[m] = k*.4+st*.5
            elif tag == 'strap':
                c, k, rg, hh = tex3('leather', .20, q, nn); C[m] = c*np.array([.30,.23,.19], F)*1.1; H[m] = (hh-.5)*.0006; Ro[m] = rg-.1; ink[m] = k*.5
            else:
                rel, st, x, palm = h.relief(q) if tag == 'glove' else (*h.cuffrel(q), None); c, k, rg, hh = tex3('leather', .11, q, nn); c = c*.55+c.mean(0)*.45
                hgt = rel; wear = sm(.0002, .0012, rel)*.8+sm(.55, .85, fbm(q, .022, 5, 14))*.5*sm(.5, .9, ao[m]); c = c*np.array([.52,.42,.34], F)
                c = mx(c, 'a8937a', np.clip(wear, 0, 1)*.55); c = mx(c, '2a2019', sm(-.0002, -.0011, rel)*.75); c = mx(c, '241d1a', sm(.52, .85, fbm(q, .030, 5, 30))*.60)
                if tag == 'glove': c = mx(c, '1e1a18', sm(.45, 1.0, x)*(.35+.4*mid)*.9)
                else: c = c*np.array([.80,.76,.74], F)
                c = mx(c, 'c8b48c', np.clip(st, 0, 1)*.45); C[m] = c; H[m] = rel*.9+(hh-.5)*.00045; Ro[m] = rg-.10*np.clip(wear, 0, 1); ink[m] = np.maximum(k*.3, sm(-.0004, -.0012, rel)*.7)
    full = lambda v, z=0.: (lambda b: (b.__setitem__(on, v), b)[1])(np.full((a.N, a.N)+v.shape[1:], z, F)); a.write(full(C), full(H), full(Ro, .6), full(ink), .9)
RENAME = {**{k: 'gun_metal' for k in METAL}, **{k: 'gun_hands' for k in ('glove','cuff','strap')}, 'sleeve': 'gun_sleeves'}
def make():
    gun(); r, l = hands()
    for k in ('Gun','Drum','Hammer','HandR','HandL'): normals(PARTS[k])
    paint_gun(); paint_hands(r, l, 'hands', ['glove','cuff','strap'], 2048); paint_hands(r, l, 'sleeves', ['sleeve'], 1024); O = (0,0,0)
    finish([([('Gun',O),('Drum',DRUM),('Hammer',HAMMER),('HandR',O),('HandL',O)], .10)], rename=RENAME)
    print('gun and hands:', {k: gk.COUNT[k] for k in ('Gun','Drum','Hammer','HandR','HandL')}, sum(sum(gk.COUNT[k]) for k in ('Gun','Drum','Hammer','HandR','HandL')))
    [print(k, sorted(((n, *v) for n, v in gk.LOG[k].items()), key=lambda q: -q[1]-q[2])[:14]) for k in ('Gun','Drum','HandR')]

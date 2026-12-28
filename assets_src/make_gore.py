"""Torn ends, loose strands and blood shapes, all from nothing.
Writes game/assets/gore/gore.glb, blood.png (16 ink-like blood shapes as height fields), flesh.png (fibres).
A torn end is modelled in a round measure: x, y inside the unit circle, z out of the wound (1 = the wound's own radius).
gore.gd fits it to the real hole in each man (radius per direction), so it always closes.
Vertex colour: r = corner darkness, g = bone, b = fat and skin, a = torn cloth."""
import sys, os, math; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), 'lib'))
import kit, bpy, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as gf, distance_transform_edt as edt
OUT = os.path.join(kit.OUT, 'gore'); os.makedirs(OUT, exist_ok=True); pi = math.pi; TAU = 2*pi
class Lump:
    def __init__(s): s.v, s.f, s.c = [], [], []
    def grid(s, P, C, closed=True):
        """P: rows x columns of points, C the same of colours."""
        n, m = P.shape[:2]; o = len(s.v); s.v += P.reshape(-1, 3).tolist(); s.c += C.reshape(-1, 4).tolist()
        for i in range(n-1):
            for j in range(m if closed else m-1):
                k = (j+1) % m; s.f.append((o+i*m+j, o+i*m+k, o+(i+1)*m+k, o+(i+1)*m+j))
    def tube(s, pts, rad, col, n=6, R=None, wob=0.):
        pts = np.asarray(pts, float); d = np.gradient(pts, axis=0); d /= np.linalg.norm(d, axis=1)[:, None]+1e-9; up = np.array([.31, .2, .93]); rows = []
        for i, p in enumerate(pts):
            u = np.cross(d[i], up); u /= np.linalg.norm(u)+1e-9; w = np.cross(u, d[i]); a = np.arange(n)*TAU/n
            r = rad[i]*(1+(wob*R.uniform(-1, 1, n) if R is not None else 0)); rows.append(p+np.outer(np.cos(a)*r, u)+np.outer(np.sin(a)*r, w))
        P = np.array(rows); C = np.asarray(col, float); C = np.broadcast_to(C if C.ndim == 2 else C[None], (len(pts), 4))
        s.grid(P, np.repeat(C[:, None], n, 1))
        e = len(s.v); s.v.append(pts[-1].tolist()); s.c.append(C[-1].tolist()); k = e-n
        for j in range(n): s.f.append((k+j, k+(j+1) % n, e))
    def build(s, name):
        me = bpy.data.meshes.new(name); me.from_pydata(s.v, [], s.f); at = me.color_attributes.new('c', 'FLOAT_COLOR', 'POINT')
        at.data.foreach_set('color', np.clip(np.asarray(s.c), 0, 1).ravel()); me.color_attributes.active_color = at
        uv = me.uv_layers.new(name='UVMap').data; co = np.asarray(s.v)
        for p in me.polygons:
            p.use_smooth = True
            for li in p.loop_indices: q = co[me.loops[li].vertex_index]; uv[li].uv = (q[0]*.5+q[2]*.2, q[1]*.5+q[2]*.3)
        me.materials.append(kit.mat('flesh')); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); print(name, len(s.v), 'points', sum(len(f)-2 for f in s.f), 'triangles')
def wave(R, a, k=(3, 5, 8, 13), amp=(1, .7, .5, .35)):
    """Uneven, seamless round the circle."""
    return sum(q*np.sin(a*n+R.uniform(0, TAU)) for n, q in zip(k, amp))/sum(amp)
def torn(R, bundles, bowl, NS=36, NR=11, flap=.45, seams=1.0):
    L = Lump(); a = np.arange(NS)*TAU/NS; r = np.array([0, .13, .26, .39, .51, .62, .72, .81, .89, .95, 1.0])[:NR]
    cen = []; 
    while len(cen) < bundles:
        q = R.uniform(-.88, .88, 2)
        if np.hypot(*q) < .86 and all(np.hypot(*(q-w)) > 1.15/math.sqrt(bundles) for w in cen): cen.append(q)
        elif R.random() < .004: cen.append(q*.8)
    cen = np.array(cen); hi = R.uniform(-.10, .22, bundles); w1 = wave(R, a)
    P = np.zeros((NR, NS, 3)); C = np.zeros((NR, NS, 4))
    for i, rr in enumerate(r):
        x, y = rr*np.cos(a), rr*np.sin(a); d = np.sort(np.hypot(x[:, None]-cen[None, :, 0], y[:, None]-cen[None, :, 1]), 1); k = np.argmin(np.hypot(x[:, None]-cen[None, :, 0], y[:, None]-cen[None, :, 1]), 1)
        edge = np.clip((d[:, 1]-d[:, 0])*math.sqrt(bundles)*.9, 0, 1); bump = np.sqrt(edge)
        z = bowl*(1-rr**2)+hi[k]*np.clip((1-rr)*4, 0, 1)*bump+.10*bump*seams+R.uniform(-.02, .02, NS)
        rim = np.clip((rr-.80)/.1, 0, 1); z = z*(1-rim)+rim*(.07+.09*w1)*(1 if rr < .97 else .2)
        P[i] = np.stack([x, y, z], 1); fat = np.clip((rr-.83)/.05, 0, 1)*(1 if rr < .97 else .5); C[i] = np.stack([.22+.78*edge*(1-.25*(bowl < 0)*(1-rr)), 0*x, fat+.10*(R.random(NS) < .12), 0*x], 1)
        if i == 0: P[i, :, 2] = P[i, :, 2].mean(); C[i] = C[i].mean(0)
    L.grid(P, C)
    # the cloth that tore: a jagged collar, standing off and curling
    j = np.arange(NS*2); b = j*TAU/(NS*2); tear = np.clip(.25+.55*wave(R, b, (4, 7, 11, 19, 31), (1, 1, .9, .8, .7))+R.uniform(-.25, .45, NS*2), .03, 1.1)*flap; curl = .05+.10*wave(R, b)
    rows = []; cols = []
    for q in (0, .45, 1.0):
        rr = 1.0+.035*(q > 0)+curl*q**1.5*(.4+tear); rows.append(np.stack([rr*np.cos(b), rr*np.sin(b), -.05+tear*q], 1)); cols.append(np.stack([.55+.35*q+0*b, 0*b, 0*b, 1+0*b], 1))
    L.grid(np.array(rows), np.array(cols)); return L
def strand(L, R, a, r0, z0, n, long, thick, col, out=1.0):
    """A sinew or vessel hanging out of the wound, thin at the end."""
    p = np.array([r0*math.cos(a), r0*math.sin(a), z0]); d = np.array([math.cos(a)*.5*out, math.sin(a)*.5*out, 1.]); pts = [p]
    for i in range(n): d = d+np.array([*R.uniform(-.55, .55, 2), -.10]); d /= np.linalg.norm(d); p = p+d*long/n; pts.append(p)
    t = np.linspace(0, 1, n+1); L.tube(pts, thick*(1-.75*t**1.3)*(1+.25*np.sin(t*17)), col, 5, R, .12)
def bone(L, R, x, y, z0, z1, r, hollow=True, n=12):
    """Broken end: jagged ring, dark marrow."""
    a = np.arange(n)*TAU/n; jag = (.6*np.sin(a*2+R.uniform(0, 6))+.35*np.sin(a*5+R.uniform(0, 6))+R.uniform(-.15, .25, n))*r*.8; c = lambda q, ao, b: np.tile([ao, b, .15*(1-b), 0], (n, 1)); ring = lambda k, z: np.stack([x+np.cos(a)*r*k, y+np.sin(a)*r*k, z], 1)
    P = [ring(1.06, np.full(n, z0)), ring(.98, np.full(n, (z0+z1)/2)), ring(1.0, z1+jag), ring(.68, z1+jag*.9), ring(.5, np.full(n, z1-r*.7)), ring(.02, np.full(n, z1-r*.9))]
    L.grid(np.array(P), np.array([c(0, .35, .6), c(1, .85, 1), c(2, 1, 1), c(3, .9, 1), c(4, .3, .15), c(5, .15, 0)]))
def ball(L, x, y, z, r, col, n=12, sq=1.0):
    t = np.linspace(.02, pi-.02, 6)[:, None]; a = np.arange(n)*TAU/n; P = np.stack([x+r*np.sin(t)*np.cos(a), y+r*np.sin(t)*np.sin(a), z-r*sq*np.cos(t)+0*a], 2); C = np.tile(col, (*P.shape[:2], 1)).astype(float); C[..., 0] *= np.clip(.45+.55*(1-np.cos(t))/1.2, 0, 1); L.grid(P, C)
def pipe(L, R, x, y, z0, z1, r, rings=0, col=(.95, .25, .55, 0)):
    n = 10; a = np.arange(n)*TAU/n; m = 7; rows = []; cols = []
    for i in range(m):
        t = i/(m-1); rr = r*(1+.12*(rings and i % 2)); rows.append(np.stack([x+np.cos(a)*rr, y+np.sin(a)*rr, z0+(z1-z0)*t+0*a+(R.uniform(-.3, .3, n)*r if i == m-1 else 0)], 1)); cols.append(np.tile([col[0]*(.5+.5*t), *col[1:]], (n, 1)))
    rows.append(rows[-1]*[1, 1, 1]-0); q = rows[-1]; q[:, 0] = x+(q[:, 0]-x)*.72; q[:, 1] = y+(q[:, 1]-y)*.72; cols.append(cols[-1]); w = q.copy(); w[:, 2] -= r*1.6; rows.append(w); cols.append(np.tile([.08, 0, 0, 0], (n, 1))); L.grid(np.array(rows), np.array(cols))
def gut(L, R, pts, r, n=7):
    """Smooth looped tube through points, pinched here and there."""
    pts = np.asarray(pts, float); t = np.linspace(0, len(pts)-1, len(pts)*4); from_ = lambda k: np.interp(t, np.arange(len(pts)), pts[:, k]); P = np.stack([gf(from_(k), 1.7, mode='nearest') for k in range(3)], 1)
    rad = r*(1+.16*np.sin(t*7.3)+.08*np.sin(t*13)); c = np.stack([.72+.28*np.sin(t*7.3), 0*t+.04, .42+.1*np.sin(t*3), 0*t], 1); L.tube(P, rad, c, n)
kit.reset(); M, B = (1, 0, .05, 0), (1, .9, 0, 0)
for side in 'AB':                                   # A: the end that stays on the trunk, B: the end on the part that came off
    R = np.random.default_rng(11+(side == 'B')*7); up = side == 'A'
    L = torn(R, 13, .16 if up else -.10, flap=.42); bone(L, R, 0, -.10, -.1, .42 if up else .30, .21); [ball(L, x, y, .16 if up else .06, .09, (1, .8, 0, 0), 8) for x, y in ((-.22, -.2), (.22, -.2), (0, -.36))]
    pipe(L, R, .02, .34, -.1, .46 if up else .34, .17, 1); [pipe(L, R, x, .2, -.1, .34+.1*(x > 0), .06, 0, (1, 0, .35, 0)) for x in (-.36, .37)]
    [strand(L, R, a, .6, .0, 5, R.uniform(.35, .85), .035, M) for a in R.uniform(0, TAU, 9)]; L.build('Neck'+side)
    L = torn(R, 15, .12 if up else .10, flap=.45)
    if up: bone(L, R, .02, .05, -.1, .24, .20); ball(L, -.3, .3, .06, .16, (.9, .55, .2, 0), 10, .6)
    else: ball(L, .02, .04, .22, .27, (1, .92, .05, 0)); 
    pipe(L, R, .42, -.1, -.1, .34, .07, 0, (1, 0, .35, 0)); [strand(L, R, a, R.uniform(.35, .75), .0, 6, R.uniform(.5, 1.1), .04, M) for a in R.uniform(0, TAU, 11)]; L.build('Shoulder'+side)
    L = torn(R, 19, .14 if up else .16, flap=.40); bone(L, R, .04, .02, -.1, .30 if up else .46, .20, n=14); pipe(L, R, -.3, .3, -.1, .28, .07, 0, (1, 0, .35, 0)); [strand(L, R, a, R.uniform(.3, .8), .0, 6, R.uniform(.4, .9), .04, M) for a in R.uniform(0, TAU, 11)]; L.build('Hip'+side)
    L = torn(R, 21, -.38 if up else -.30, NS=44, flap=.34); bone(L, R, 0, -.52, -.45, .22 if up else .16, .15, n=14); [ball(L, x, -.55, .02, .075, (1, .85, 0, 0), 8) for x in (-.2, .2)]; ball(L, 0, -.72, .06, .07, (1, .85, 0, 0), 8)
    for k in range(5):
        a = k*TAU/5+R.uniform(-.3, .3); w = R.uniform(.25, .5); q = lambda b, r, z: (r*math.cos(b), r*.75*math.sin(b)+.12, z)
        gut(L, R, [q(a, .15, -.35), q(a+.3, w, -.05), q(a+.9, w+.2, .06+.1*R.random()), q(a+1.5, w+.05, .0), q(a+2.1, w-.15, -.12), q(a+2.4, .1, -.4)], .115)
    if up: gut(L, R, [(.2, .3, -.3), (.3, .4, .1), (.32, .46, .5), (.24, .4, .95), (.36, .42, 1.25), (.42, .36, 1.05)], .085); gut(L, R, [(-.3, .2, -.3), (-.34, .32, .1), (-.36, .4, .42), (-.27, .44, .62), (-.24, .4, .38)], .08)
    [strand(L, R, a, R.uniform(.5, .86), .0, 6, R.uniform(.3, .65), .026, M) for a in R.uniform(0, TAU, 14)]; L.build('Waist'+side)
# one piece of a loose strand (a chain of these hangs and swings), 1 long along +Z here, and a lump that flies
R = np.random.default_rng(5); L = Lump(); t = np.linspace(-.08, 1.08, 6); L.tube(np.stack([0*t, 0*t, t], 1), .5*np.array([.80, 1.05, .95, 1.1, .92, .80]), (1, 0, .3, 0), 7); L.build('Link')
L = Lump(); t = np.linspace(.03, pi-.03, 6)[:, None]; a = np.arange(8)*TAU/8; k = 1+R.uniform(-.35, .35, (6, 8)); P = np.stack([np.sin(t)*np.cos(a)*k*.5, np.sin(t)*np.sin(a)*k*.36, np.cos(t)*k*.6+0*a], 2); C = np.zeros((6, 8, 4)); C[..., 0] = np.clip(k, .4, 1); C[..., 2] = (R.random((6, 8)) < .25)*.8; C[..., 1] = 0; L.grid(P, C); L.build('Bit')
bpy.ops.export_scene.gltf(filepath=f'{OUT}/gore.glb', export_format='GLB', export_yup=True, export_materials='EXPORT', export_vertex_color='ACTIVE', export_active_vertex_color_when_no_material=True, export_normals=True)

# ---- blood shapes: 4 x 4 cells of 256. Red = height (cut at .5 it is the shape; a lower cut makes it grow), green = thickness, blue = fine grain
N = 256; R = np.random.default_rng(21); yy, xx = np.mgrid[0:N, 0:N]/(N-1)*2-1
def noise(s, k=1): q = gf(R.standard_normal((N, N)), s, mode='wrap'); return q/np.abs(q).max()*k
def blobs(L):
    """Union of round-ended drops (x0, y0, x1, y1, r0, r1) as a signed distance, positive inside, warped by hand."""
    wx, wy = xx+noise(9, .035)+noise(3, .012), yy+noise(9, .035)+noise(3, .012); D = np.full((N, N), -9.)
    for x0, y0, x1, y1, r0, r1 in L:
        dx, dy = x1-x0, y1-y0; t = np.clip(((wx-x0)*dx+(wy-y0)*dy)/(dx*dx+dy*dy+1e-9), 0, 1); d = r0+(r1-r0)*t-np.hypot(wx-x0-dx*t, wy-y0-dy*t); k = 75; D = np.logaddexp(D*k, d*k)/k
    return D
def splat(core, rays, near, far, thin, drops):
    L = [(R.uniform(-.1, .1), R.uniform(-.1, .1), R.uniform(-.1, .1), R.uniform(-.1, .1), core, core*.8) for _ in range(4)]
    for a in np.sort(R.uniform(0, TAU, rays)):
        r = R.uniform(near, far); L.append((core*.5*math.cos(a), core*.5*math.sin(a), r*math.cos(a), r*math.sin(a), thin*2.2, thin*.5)); q = r+R.uniform(.03, .12)
        if R.random() < .7: L.append((q*math.cos(a), q*math.sin(a), (q+.05)*math.cos(a), (q+.05)*math.sin(a), thin*R.uniform(.8, 1.8), thin*.6))
    for _ in range(drops): a, r = R.uniform(0, TAU), R.uniform(core, .92); s = R.uniform(.008, .03); L.append((r*math.cos(a), r*math.sin(a), (r+s*2)*math.cos(a), (r+s*2)*math.sin(a), s, s*.6))
    return blobs(L)
def spray(n, wide, back=-.85, big=.05):
    """Thrown along +x (right): fat where it lands first, long thin tails to the far side."""
    L = []
    for _ in range(n):
        t = R.random()**.75; x = back+.12+t*1.35; y = R.normal(0, wide)*(.25+t); l = R.uniform(.05, .32)*(.4+t); s = big*R.uniform(.25, 1)*(1.25-t); a = math.atan2(y, x-back+.35); L.append((x, y, min(x+l*math.cos(a), .95), y+l*math.sin(a), s, s*.18))
        if R.random() < .5: q = l+s*1.6; L.append((x+q*math.cos(a), y+q*math.sin(a), x+(q+.03)*math.cos(a), y+(q+.03)*math.sin(a), s*.45, s*.25))
    return blobs([e for e in L if abs(e[1]) < .9 and e[0] < .92])
def runs(n):
    """On a wall: a splash above (+y up in the picture) and runs down to -y."""
    L = [(R.normal(0, .2), .55+R.normal(0, .12), R.normal(0, .2), .55+R.normal(0, .1), R.uniform(.05, .14), .05) for _ in range(14)]
    for _ in range(n): x = R.normal(0, .26); y = .5+R.normal(0, .1); l = R.uniform(.25, 1.25); w = R.uniform(.010, .024); L += [(x, y, x+R.normal(0, .012), y-l, w*1.3, w*.8), (x, y-l, x, y-l-.03, w*1.9, w*1.6)]
    return blobs([e for e in L if e[3] > -.93])
def smear():
    """Dragged along +x: parallel bristle marks, breaking up."""
    s = gf(R.standard_normal((N, N)), (2.2, 60)); s /= np.abs(s).max(); end = gf(R.standard_normal(N), 2.5); end = .55+.5*end/np.abs(end).max(); st = gf(R.standard_normal(N), 4); st = -.72+.16*st/np.abs(st).max(); q = np.minimum((end[:, None]-xx)*.35, (xx-st[:, None])*.6); return np.minimum((s*.8+.20-.42*np.clip(xx, 0, 1)-.9*np.clip(np.abs(yy)-.42, 0, 1))*.35, q)
def pool(): a = np.arctan2(yy, xx); r = np.hypot(xx, yy); w = sum(R.uniform(.03, .10)*np.sin(a*k+R.uniform(0, TAU)) for k in (1, 2, 3, 5)); return (.62+w-r)*.62+noise(12, .06)
def burst(dirx):
    """In the air, for an instant: a ragged fan of drops and sheets thrown to +x."""
    L = [(-.8, 0, -.45, R.normal(0, .05), .10, .13)]
    for _ in range(34):
        a = R.normal(0, .42 if dirx else 2.); r0 = R.uniform(.05, .7); l = R.uniform(.12, .5); r1 = min(r0+l, 1.72); s = R.uniform(.012, .05)*(1.2-r0*.5); L.append((-.8+r0*math.cos(a), r0*math.sin(a), -.8+r1*math.cos(a), r1*math.sin(a), s*.4, s))
    for _ in range(40): a = R.normal(0, .5); r = R.uniform(.5, 1.68); s = R.uniform(.006, .022); L.append((-.8+r*math.cos(a), r*math.sin(a), -.8+(r+s*3)*math.cos(a), (r+s*3)*math.sin(a), s, s*.6))
    return blobs([e for e in L if abs(e[1]) < .92 and abs(e[3]) < .92 and e[2] < .94])
cells = [splat(.30, 17, .45, .88, .022, 26), splat(.22, 13, .4, .8, .020, 40), splat(.15, 9, .3, .7, .016, 60), splat(.10, 22, .3, .9, .012, 30),
    spray(60, .20, big=.065), spray(80, .30, big=.05), spray(34, .11, big=.09), spray(110, .42, big=.03), runs(9), runs(15), smear(), smear(), pool(), pool(), burst(1), burst(1)]
img = np.zeros((4*N, 4*N, 3)); edge = np.clip(np.minimum(1-np.abs(xx), 1-np.abs(yy))*14, 0, 1)
for i, D in enumerate(cells):
    soft = .10 if i < 12 else .30; h = np.clip(.5+D/soft*.5, 0, 1); 
    if i in (12, 13): h = np.clip(.5+D*.9, 0, 1)
    if i > 13: h = np.clip(.5+D/.12*.5, 0, 1)
    h = h*edge; inside = edt(h > .5); t = np.clip(inside/(14 if i < 12 else 30), 0, 1)**.6; t = gf(t, 1.0)*(.78+.3*noise(5)); y, x = i//4, i % 4; img[y*N:(y+1)*N, x*N:(x+1)*N] = np.dstack([h, np.clip(t, 0, 1), np.clip(.5+noise(1.6, .5), 0, 1)])
Image.fromarray((np.clip(img, 0, 1)*255).astype('u1')).save(f'{OUT}/blood.png')
# ---- the same shapes painted, for walls and things (runs, sprays, splashes): transparent pictures
for i, c in enumerate((8, 9, 4, 5, 0, 3)):
    y, x = c//4, c % 4; q = img[y*N:(y+1)*N, x*N:(x+1)*N]; a = np.clip((q[..., 0]-.5)/.10+.5, 0, 1); t = np.clip((q[..., 1]*1.15-.10)/.6, 0, 1)[..., None]; n = .85+.3*q[..., 2:3]
    col = (np.array([.40, .022, .016])*(1-t)+np.array([.15, .006, .007])*t)*n; Image.fromarray((np.clip(np.dstack([col, a*.95]), 0, 1)*255).astype('u1'), 'RGBA').save(f'{OUT}/mark{i}.png')
# ---- fibres: red = light and dark of the strands, green = height, blue = white marbling. Wraps round.
N = 512; f = lambda s: (lambda q: q/np.abs(q).max())(gf(R.standard_normal((N, N)), s, mode='wrap')); y, x = np.mgrid[0:N, 0:N]; w = f(40)*26+f(12)*6
base = gf(R.standard_normal((N, N)), (1.3, 26), mode='wrap'); base /= np.abs(base).max(); fib = base[(y+w).astype(int) % N, x]*.8+f((3, 14))*.5; marb = np.clip(1-np.abs(f((9, 30)))*9, 0, 1)**2*(f(20) > -.1)
Image.fromarray((np.clip(np.dstack([.5+fib*.5, .5+gf(fib, .8)*.5, marb]), 0, 1)*255).astype('u1')).save(f'{OUT}/flesh.png'); print('pictures done')

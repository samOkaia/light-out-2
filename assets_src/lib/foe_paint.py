"""Paints the database characters for Noonday (make_foes.py): the pictures are cut in thousands of scraps, so every scrap first learns
where on the body it lies; then colour, bands, badges and glow are painted by place."""
import json, struct, io, os, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as gf, distance_transform_edt, map_coordinates
from scipy.spatial import cKDTree
N = 2048
def raster(uv, vals, n=N):
    """uv: (tris, 3, 2) in picture points; vals: (tris, 3, k). Gives the value at every point of the picture, spread over the gaps."""
    k = vals.shape[2]; out = np.zeros((n, n, k), 'f4'); have = np.zeros((n, n), bool)
    lo = np.floor(uv.min(1)-.6).astype(int); hi = np.ceil(uv.max(1)+.6).astype(int); size = (hi-lo).max(1)+1; step = 2
    while step < 2*n:
        sel = np.nonzero((size <= step) & (size > (step//2 if step > 2 else 0)))[0]; g = np.arange(step)+.5; gx, gy = np.meshgrid(g, g); chunk = max(1, 6_000_000//(step*step))
        for c in range(0, len(sel), chunk):
            s = sel[c:c+chunk]; a, b, d = uv[s, 0], uv[s, 1], uv[s, 2]; x = lo[s, 0][:, None, None]+gx; y = lo[s, 1][:, None, None]+gy; e = lambda q: q[:, None, None]
            det = (b[:, 1]-d[:, 1])*(a[:, 0]-d[:, 0])+(d[:, 0]-b[:, 0])*(a[:, 1]-d[:, 1]); det = np.where(np.abs(det) < 1e-9, 1e-9, det)
            u = (e(b[:, 1]-d[:, 1])*(x-e(d[:, 0]))+e(d[:, 0]-b[:, 0])*(y-e(d[:, 1])))/e(det); v = (e(d[:, 1]-a[:, 1])*(x-e(d[:, 0]))+e(a[:, 0]-d[:, 0])*(y-e(d[:, 1])))/e(det); w = 1-u-v
            m = (u > -.001) & (v > -.001) & (w > -.001); t, yy, xx = np.nonzero(m); px = x[t, yy, xx].astype(int); py = y[t, yy, xx].astype(int); ok = (px >= 0) & (py >= 0) & (px < n) & (py < n); t, yy, xx, px, py = t[ok], yy[ok], xx[ok], px[ok], py[ok]
            q = vals[s[t]]; out[py, px] = q[:, 0]*u[t, yy, xx][:, None]+q[:, 1]*v[t, yy, xx][:, None]+q[:, 2]*w[t, yy, xx][:, None]; have[py, px] = True
        step *= 2
    i = distance_transform_edt(~have, return_distances=False, return_indices=True); return out[i[0], i[1]]
def images(path):
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20+n]); off = 20+n+8; out = []
    for i in range(3): v = j['bufferViews'][j['images'][i]['bufferView']]; o = off+v.get('byteOffset', 0); out.append(np.asarray(Image.open(io.BytesIO(b[o:o+v['byteLength']])).convert('RGB').resize((N, N), Image.LANCZOS), dtype='f4')/255)
    return out
def noise(P, size, seed=1, octaves=3):
    """Smooth noise in space, 0..1, so it runs on over the picture seams."""
    out = np.zeros(len(P), 'f4'); amp = 1.; tot = 0.
    for o in range(octaves):
        g = np.random.default_rng(seed+o).random((24, 24, 24), dtype='f4'); out += amp*map_coordinates(g, (P/size*2**o+seed*3.7).T, order=1, mode='wrap'); tot += amp; amp *= .5
    return np.clip((out/tot-.5)*1.9+.5, 0, 1)
unit = lambda v: v/np.maximum(np.linalg.norm(v, axis=1, keepdims=True), 1e-9)
sm = lambda a, b, x: (lambda t: t*t*(3-2*t))(np.clip((x-a)/(b-a), 0, 1))
hexa = lambda h: np.array([(int(h[i:i+2], 16)/255) for i in (0, 2, 4)], 'f4')
AMBER = hexa('ff8c16'); WHITE = hexa('b9b2a0'); COAL = hexa('3c3e44'); FIRE = hexa('ffa030'); IRON = hexa('5a5e66')
class Skin:
    """The picture as a cloud of points on the body: p place, n direction, w share of each bone, c colour, ink, rough, lift."""
    def __init__(s, path, high, low, J, B): s.J = J; s.B = B; s.setup(path, high, low)
    def setup(s, path, r, low):
        s.low = low; B = s.B; q = r.reshape(N*N, -1); s.p = q[:, :3]; s.n = unit(q[:, 3:6]); s.t = unit(q[:, 6:9]); s.b = unit(q[:, 9:12]); s.w = {b: q[:, 12+i] for i, b in enumerate(B)}
        c, nm, orm = images(path); s.c = c.reshape(-1, 3).copy(); s.c0 = c.reshape(-1, 3); mx, mn = s.c.max(1), s.c.min(1); s.mx = mx; s.sat = (mx-mn)/np.maximum(mx, 1e-3); s.L = s.c@np.array([.3, .59, .11], 'f4'); L = s.L.reshape(N, N)
        nz = np.maximum(nm[..., 2]*2-1, .25); sx, sy = (nm[..., 0]*2-1)/nz, (nm[..., 1]*2-1)/nz; s.fine = unit(s.n+s.t*sx.reshape(-1, 1)+s.b*sy.reshape(-1, 1)); s.detail = np.clip(L/np.maximum(gf(L, 20), .02), .35, 1.9).ravel(); s.edge = np.clip(gf(L, 1)-gf(L, 7), 0, 1).ravel()
        cav = np.clip((gf(L, 6)-L)*4.5, 0, 1)*np.clip(gf(np.hypot(sx, sy), 1.5)*2.2, 0, 1); s.ink = np.clip(cav*1.3+np.clip((.75-orm[..., 0])*1.6, 0, .8), 0, 1).ravel(); s.rough = np.clip(orm[..., 1], .15, 1).ravel(); s.lift = np.zeros(N*N, 'f4')
        s.x, s.y, s.z = s.p[:, 0], s.p[:, 1], s.p[:, 2]
    def grey(s, mask, k=1.): g = s.c@np.array([.3, .59, .11], 'f4'); s.c += (g[:, None]-s.c)*(mask*k)[:, None]
    def tone(s, mask, rgb, sat=1.): s.c += (s.c*rgb-s.c)*np.asarray(mask)[:, None]
    def coat(s, mask, rgb, lift=0., chips=.45, size=.05, keep=.8, rough=None, seed=3):
        """Paint over what is there: keeps the relief, chipped at the edges and in patches."""
        mask = mask.astype('f4')
        if chips: k = noise(s.p, size, seed, 4)+np.clip(s.edge*5, 0, .35); mask = mask*(1-sm(1-chips*.5-.06, 1-chips*.5+.02, k))
        s.c += (rgb*(s.detail**keep)[:, None]-s.c)*mask[:, None]; s.lift = np.maximum(s.lift*(1-mask), mask*lift)
        if rough is not None: s.rough += (rough-s.rough)*mask
    def disc(s, at, r, axis=1, side=1, rgb=AMBER, lift=.8, rays=12, chips=.35, field=None):
        """Noonday's sun, painted straight on along an axis (1: front or back, 0: on his side)."""
        a, b = (s.x-at[0], s.z-at[1]) if axis == 1 else (s.y-at[0], s.z-at[1]); q = np.hypot(a, b)/r; t = (np.arctan2(a, b)/(2*np.pi)*rays) % 1; seen = (s.n[:, axis]*side > .15) & (s.p[:, axis]*side > (field if field is not None else -9))
        ray = (q > .60) & (q < 1) & (np.abs(t-.5) < .33-.12*(q-.6)/.4); s.coat(((q < .50) | ray) & seen, rgb, lift, chips, .03)
    def band(s, mask, rgb=AMBER, lift=.8, chips=.3): s.coat(mask, rgb, lift, chips, .03)
    def stripes(s, mask, u, wide, a=AMBER, b=hexa('26272b'), lift=.6, chips=.4): k = (u/wide) % 1 < .5; s.coat(mask & k, a, lift, chips, .035); s.coat(mask & ~k, b, 0, chips*.7, .035)
    def grime(s, k=.35, top=.5, rgb=hexa('1c1a18')): m = noise(s.p, .11, 9, 4)*(1-sm(0, top, s.z))*k+sm(.62, .9, noise(s.p, .07, 12, 4))*k*.7; s.c += (rgb-s.c)*np.clip(m, 0, .9)[:, None]
    def save(s, out):
        """From the full scan to the thinned body with its own, clean cut picture: colour and the relief that thinning took away."""
        q = s.low.reshape(N*N, -1); p, n, t, b = q[:, :3], unit(q[:, 3:6]), unit(q[:, 6:9]), unit(q[:, 9:12]); K = .012; tree = cKDTree(np.concatenate([s.p, s.n*K], 1)[::1], balanced_tree=False, compact_nodes=False); d, i = tree.query(np.concatenate([p, n*K], 1), k=3, workers=4); w = 1/(d+.0002)**2; w /= w.sum(1, keepdims=True); w = w.astype('f4')
        mix = lambda v: (v[i]*(w[..., None] if v.ndim > 1 else w)).sum(1); f = unit(mix(s.fine)); z = np.maximum((f*n).sum(1), .3); sx, sy = np.clip((f*t).sum(1)/z, -1.9, 1.9), np.clip((f*b).sum(1)/z, -1.9, 1.9); R = lambda v: v.reshape(N, N, -1)
        A = np.dstack([R(mix(s.c)), R(mix(s.ink))])[::-1]; D = np.dstack([R(.5+sx*.25), R(.5-sy*.25), R(mix(s.rough)), R(mix(s.lift))])[::-1]
        for k, x in (('a', A), ('n', D)): Image.fromarray((np.clip(x, 0, 1)*255).astype('u1'), 'RGBA').save(f'{out}_{k}.png', compress_level=3)
    def proof(s, file, k=420):
        """Front, back, both sides, straight on, with lines every 10 cm: to see where things are."""
        out = []; sh = np.clip(s.n@np.array([.35, .0, .5], 'f4')+.75, .3, 1.3)
        for ax, sd in ((1, 1), (1, -1), (0, 1), (0, -1)):
            o = np.argsort(s.p[:, ax]*sd); h = 0 if ax else 1; u = np.round(s.p[o, h]*k*(-sd if ax else sd)+k*.9).astype(int); v = np.round((2.32-s.z[o])*k).astype(int); W_ = int(k*1.8); H_ = int(2.36*k); ok = (u >= 0) & (u < W_) & (v >= 0) & (v < H_); im = np.full((H_, W_, 3), .45, 'f4')
            e = s.p[o, ax]*sd*0; im[v[ok], u[ok]] = ((s.c[o]*(sh[o]+s.lift[o]*.5)[:, None])*(1-s.ink[o]*.7)[:, None])[ok]
            for i in range(24): r = int((2.32-i*.1)*k); im[r, ::(3 if i % 5 else 1)] = (1, 0, 0) if i % 5 == 0 else (.2, .8, 1)
            for i in range(-8, 9): r = int(k*.9+i*.1*k); im[::(3 if i % 5 else 1), r] = (1, 0, 0) if i % 5 == 0 else (.2, .8, 1)
            out.append(im)
        Image.fromarray((np.clip(np.concatenate(out, 1), 0, 1)*255).astype('u1')).save(file)
def cloud(me, W=None):
    """Every point of the picture: place, direction, the picture's own two directions on the body, and share of each bone."""
    me.calc_loop_triangles(); T = len(me.loop_triangles); tl = np.zeros(T*3, 'i4'); tv = np.zeros(T*3, 'i4'); me.loop_triangles.foreach_get('loops', tl); me.loop_triangles.foreach_get('vertices', tv)
    uv = np.zeros(len(me.loops)*2, 'f4'); me.uv_layers.active.data.foreach_get('uv', uv); uv = uv.reshape(-1, 2)[tl].reshape(T, 3, 2); tv = tv.reshape(T, 3)
    V = np.zeros(len(me.vertices)*3, 'f4'); me.vertices.foreach_get('co', V); V = V.reshape(-1, 3); nn = np.zeros(len(me.vertices)*3, 'f4'); me.vertices.foreach_get('normal', nn); nn = nn.reshape(-1, 3)
    e1, e2 = V[tv[:, 1]]-V[tv[:, 0]], V[tv[:, 2]]-V[tv[:, 0]]; a, b = uv[:, 1]-uv[:, 0], uv[:, 2]-uv[:, 0]; det = a[:, 0]*b[:, 1]-a[:, 1]*b[:, 0]; det = np.where(np.abs(det) < 1e-12, 1e-12, det)[:, None]
    t = unit((e1*b[:, 1:]-e2*a[:, 1:])/det); bt = unit((e2*a[:, :1]-e1*b[:, :1])/det); uv = uv*N; uv[..., 1] = N-uv[..., 1]; flat = np.repeat(np.concatenate([t, bt], 1)[:, None], 3, 1); vals = [V[tv], nn[tv], flat]
    return raster(uv, np.concatenate(vals+([W[tv]] if W is not None else []), 2).astype('f4'))
def paint(kind, path, high, low, J, B, OUT):
    J = {k: np.array(v) for k, v in J.items()}
    if os.environ.get('FOE_KEEP'): np.savez('/tmp/foe/%s.npz' % kind, high=high, low=low, J=np.array(list(J.items()), dtype=object), B=np.array(B))
    s = Skin(path, high, low, J, B); KINDS[kind](s); s.save(f'{OUT}/{kind}')
def again(kind, path, OUT, proof=None):
    """Paint once more from a kept body (FOE_KEEP=1), without Blender."""
    k = np.load('/tmp/foe/%s.npz' % kind, allow_pickle=True); s = Skin(path, k['high'], k['low'], dict(k['J']), list(k['B'])); KINDS[kind](s)
    if OUT: s.save(f'{OUT}/{kind}')
    if proof: s.proof(proof)

# ------------------------------------------------------------------ the seven
PORT = hexa('ffdca0')
def purple(s): return sm(.10, .22, s.sat)*(s.c0[:, 2] > s.c0[:, 1]*1.06)*(s.c0[:, 0] > s.c0[:, 1]*1.02)
def yellow(s): r, g, b = s.c0.T; return sm(.40, .60, s.sat)*sm(.22, .40, s.mx)*(np.minimum(r, g) > b*1.25)*(g > r*.50)
def amber(s, lift=.9): y = yellow(s); s.c += (np.stack([s.mx*1.15, s.mx*.62, s.mx*.09], 1)-s.c)*y[:, None]; s.lift = np.maximum(s.lift, y*lift)
def glowing(s, mask, rgb=FIRE, lift=1.): mask = mask.astype('f4'); s.c += (rgb-s.c)*mask[:, None]; s.ink *= 1-mask; s.lift = np.maximum(s.lift, mask*lift); s.rough += (.3-s.rough)*mask
def glazier(s):
    pu = purple(s); s.grey(np.maximum(pu, sm(.1, .2, s.sat)*(s.c0[:, 0] > s.c0[:, 2]*1.2)*(s.z < 1.5)), .95); s.tone(np.ones(N*N), hexa('fff4de')); ax = np.abs(s.x); s.tone(pu, hexa('d0d4e4'))
    s.coat((pu > .25) & (s.z > 1.44) & (ax > .17) & (ax < .47), AMBER, .45, .35); s.coat((s.z > .36) & (s.z < .61) & (s.n[:, 1] > .35) & (s.y > .06) & (pu > .1), AMBER, .35, .55)
    for a, b in ((.565, .625),): s.band((ax > a) & (ax < b), AMBER, .6)
    s.band((s.z > .275) & (s.z < .325) & (ax < .3), AMBER, .5); lit = (s.p[:, 1] > .075) & (((s.x/.098)**2+((s.z-1.692)/.076)**2) < 1) & (s.n[:, 1] > -.1)
    g = np.clip((s.z-1.61)/.16, 0, 1); glowing(s, lit); s.c[lit] = (PORT[None]*(.62+.45*g[lit])[:, None]*np.where(np.abs((s.x+s.z*.6)[lit]-1.075) < .012, 1.25, 1)[:, None]); s.lift = np.maximum(s.lift, (s.w['head'] > .5)*(s.L > .4)*.12)
    s.disc((0, 1.815), .040, 1, 1, AMBER, .7); s.grime(.45, .75)
def bulwark(s):
    s.grey(np.ones(N*N), .7); s.tone(np.ones(N*N), np.array([1.12, 1.15, 1.25], 'f4')); ax = np.abs(s.x); skin = (s.z > 1.70) & (s.z < 1.80) & (ax < .10) & (s.y > .07) & (((s.c0[:, 0] > s.c0[:, 2]*1.18) & (s.z > 1.715) & (s.z < 1.79)) | ((s.z > 1.737) & (s.z < 1.775) & (ax < .083)))
    s.coat((s.z > 1.40) & (s.z < 1.66) & (ax > .185) & (ax < .345) & (s.n[:, 2] > -.1) & (s.w['head'] < .1), AMBER, .5, .5); s.stripes((s.z > 1.105) & (s.z < 1.165) & (ax < .28) & (s.n[:, 2] < .7), s.x+s.y+s.z, .075, lift=.55)
    s.coat((ax < .030) & (s.z > 1.79) & (s.w['head'] > .5), AMBER, .7, .3); s.coat((s.z > .47) & (s.z < .62) & (s.n[:, 1] > .3) & (s.y > .09), WHITE, .25, .6); s.disc((0, 1.355), .105, 1, 1, AMBER, .75); s.disc((0, 1.36), .11, 1, -1, AMBER, .55)
    s.coat((ax > .60) & (ax < .655) & (s.w['foreL']+s.w['foreR'] > .4), WHITE, .3, .35); glowing(s, skin); tick = (((s.x+.0015)/.0165) % 1 < .16) & (s.z > 1.754); s.c[skin & tick] *= .12; s.lift[skin & tick] = 0; s.grime(.4, .6)
def lineman(s):
    s.grey(sm(.1, .3, s.sat)*(1-yellow(s))*(s.z < 1.6), .8); y = np.maximum(yellow(s), sm(.16, .34, s.sat)*(s.c0[:, 0] > s.c0[:, 2]*1.2)*(s.z < 1.42)*(s.z > .27)*(s.w['foreL']+s.w['foreR']+s.w['handL']+s.w['handR'] < .3)); s.c += (AMBER*.62*(s.detail**1.2*(.55+.9*np.clip(s.mx/.45, 0, 1)))[:, None]-s.c)*(y*.85)[:, None]; s.lift = np.maximum(s.lift, y*.30); ax = np.abs(s.x); s.tone((1-y)*(s.z < 1.6), np.array([.95, 1., 1.1], 'f4')); bib = y > .3
    s.band((s.z > .665) & (s.z < .715) & (ax < .3) & (s.w['handL']+s.w['handR']+s.w['foreL']+s.w['foreR'] < .2), WHITE, .6); s.band((s.z > 1.095) & (s.z < 1.145) & (ax < .26) & (s.w['armL']+s.w['armR']+s.w['foreL']+s.w['foreR'] < .3), WHITE, .6)
    s.disc((0, 1.235), .078, 1, 1, AMBER, .8, field=.1); s.disc((0, 1.27), .085, 1, -1, COAL, .0); d = np.minimum(np.linalg.norm(s.p-s.J['LeftForeArm'], axis=1), np.linalg.norm(s.p-s.J['RightForeArm'], axis=1))
    s.band((d > .055) & (d < .095) & (s.w['foreL']+s.w['foreR'] < .55) & (s.w['armL']+s.w['armR'] > .4), WHITE, .5); s.tone((s.w['head'] > .3).astype('f4'), np.array([.72, .74, .80], 'f4')); s.grime(.4, .7)
def fuseman(s):
    s.grey(np.ones(N*N), .72); ax = np.abs(s.x); head = s.w['head'] > .5; s.tone(np.ones(N*N), np.array([1.12, 1.08, 1.05], 'f4')); port = (((s.x)**2+(s.z-1.742)**2) < .088**2) & (s.y > .09)
    s.coat((s.z > 1.60) & (np.hypot(s.x, s.y-.0) < .165) & ~port & (s.z < 1.835), AMBER, .42, .62, .07); s.coat((s.z >= 1.835) & head, WHITE, .3, .5, .06); hole = port & (((s.x)**2+(s.z-1.742)**2) < .062**2)
    k = np.clip((np.percentile(s.L[hole], 62)-s.L)/.03, 0, 1)*hole; glowing(s, k); s.disc((0, 1.29), .125, 1, -1, AMBER, .6); s.band((s.z > .60) & (s.z < .655) & (ax < .33), WHITE, .5); s.stripes((s.z > .345) & (s.z < .40) & (ax < .33), s.x+s.y+s.z, .07, lift=.5)
    d = np.minimum(np.linalg.norm(s.p-s.J['LeftForeArm'], axis=1), np.linalg.norm(s.p-s.J['RightForeArm'], axis=1)); s.band((d > .06) & (d < .10) & (s.w['armL']+s.w['armR'] > .4) & (s.w['foreL']+s.w['foreR'] < .55), WHITE, .5); s.tone((s.z > 1.44) & (s.z < 1.60) & (ax < .2) & (s.n[:, 1] > -2), hexa('d8b070')*1.5); s.grime(.35, .7)
def ticker(s):
    s.grey(np.ones(N*N), .8); s.c *= 1.25; s.L = s.L*1.25; ax = np.abs(s.x); brass = hexa('c8954a'); arm = s.w['foreL']+s.w['foreR']+s.w['handL']+s.w['handR']
    inner = ((s.z > .98) & (s.z < 1.225) & (ax < .13)) | ((ax < .035) & (s.y < -.02) & (s.z > .95) & (s.z < 1.62)) | ((s.z > 1.50) & (s.z < 1.60) & (ax < .055)) | ((s.z > .52) & (s.z < .63) & (ax < .3) & (arm < .3)) | ((s.z > .09) & (s.z < .17)); s.coat(inner, brass, .10, .5, .04, 1.1); s.coat(arm > 1.05, brass, .1, .4)
    for q in ('Left', 'Right'): d = np.linalg.norm(s.p-s.J[q+'ForeArm'], axis=1); s.coat(d < .052, brass, .12, .4, .04, 1.1)
    up = s.w['armL']+s.w['armR']; s.coat((s.z > 1.30) & (s.z < 1.53) & (ax > .175) & (up > .3) & (s.n[:, 0]*np.sign(s.x) > .0), WHITE, .38, .5); s.coat((s.z > .20) & (s.z < .50) & (ax < .3) & (s.n[:, 1] > .1), AMBER, .42, .5, .06); s.coat((s.w['head'] > .6) & (s.z > 1.665), WHITE, .30, .5)
    s.stripes((s.z > .86) & (s.z < .905) & (ax > .05) & (arm < .2), s.x+s.y+s.z, .05, lift=.5); s.disc((0, 1.385), .072, 1, 1, AMBER, .85); s.grime(.3, .5)
def stoker(s):
    s.grey(1-yellow(s), .7); amber(s, .5); ax = np.abs(s.x); hood = (s.z > 1.95) & (ax < .27) & (s.y > -.32); s.coat((s.z > 2.02) & hood, AMBER, .36, .62, .11); s.stripes((s.z > 1.93) & (s.z < 2.30) & (s.y > .235) & (ax < .28) & (s.n[:, 1] > .1), np.arctan2(s.x, s.z-1.85)*.25, .055, lift=.5)
    up = s.w['armL']+s.w['armR']; s.coat((s.z > 1.545) & (s.z < 1.79) & (ax > .29) & (s.w['foreL']+s.w['foreR'] < .2) & (s.n[:, 2] > -.35), WHITE, .28, .6, .08); [s.disc((s.J[q+'Arm'][1], 1.665), .085, 0, d, AMBER, .7, chips=.4, field=.30) for q, d in (('Left', -1), ('Right', 1))]
    s.coat((s.z > .50) & (s.z < .67) & (s.n[:, 1] > .3) & (ax < .33), AMBER, .3, .6); s.stripes((s.z > .28) & (s.z < .34) & (ax < .36), s.x+s.y+s.z, .08, lift=.4)
    q = np.exp(-(((s.x)/.26)**2+((s.z-1.5)/.24)**2))*(s.y > .1); s.tone(q*.55, np.array([.45, .40, .38], 'f4')); s.c *= .88; s.grime(.45, 1.1)
def foreman(s):
    face = (s.w['head'] > .5) & (s.z < 1.945) & (s.y > -.02); lamp = yellow(s)*(s.z > 1.60)*(s.z < 1.80); s.grey((1-face)*(1-np.clip(lamp*2, 0, 1)), .8); s.tone((1-face).astype('f4'), np.array([1.05, 1.08, 1.18], 'f4')); amber(s, 1.); ax = np.abs(s.x)
    helm = (s.w['head'] > .5) & ((s.z > 1.955) | ((s.z > 1.83+.30*(s.y+.19)) & (s.mx < .75) & (s.sat < .25) & (np.hypot(s.x, s.y+.02) > .118))); s.coat(helm, WHITE, .42, .4, .05); s.lift = np.maximum(s.lift, face*.22)
    sh = (s.z > 1.50) & (s.z < 1.735) & (ax > .235) & (ax < .42) & (s.n[:, 2] > -.2) & (s.w['foreL']+s.w['foreR'] < .1); s.coat(sh, WHITE, .32, .45); u = ax-.35*(s.z-1.6); [s.coat(sh & (u > a) & (u < a+.014), AMBER, .8, .25) for a in (.29, .315, .34)]
    s.disc((0, 1.565), .105, 1, 1, AMBER, .85); s.disc((0, 1.56), .11, 1, -1, AMBER, .7); s.band((s.z > .735) & (s.z < .785) & (ax < .35) & (s.w['handL']+s.w['handR'] < .1), AMBER, .6); s.band((s.z > .795) & (s.z < .815) & (ax < .35) & (s.w['handL']+s.w['handR'] < .1), WHITE, .5)
    s.coat((s.z > .49) & (s.z < .625) & (s.n[:, 1] > .3) & (ax < .35), WHITE, .25, .6); s.grime(.3, .6)
KINDS = dict(glazier=glazier, bulwark=bulwark, lineman=lineman, fuseman=fuseman, ticker=ticker, stoker=stoker, foreman=foreman)

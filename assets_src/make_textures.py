"""Real surfaces, drawn from nothing: height first, then colour, wear and ink all follow from that height.
Each set: <name>_a.png = colour (rgb) + ink (a);  <name>_n.png = slope x,y (rg) + roughness (b) + height (a). Tile = TILE metres.
Brick, plaster, stone, wood, metal, shutters, cobbles and paving are photographs: see fetch_surfaces.py, which this script calls at the end."""
import numpy as np, os, sys
from PIL import Image
from scipy.ndimage import gaussian_filter as gf, map_coordinates
from scipy.spatial import cKDTree
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'game', 'assets', 'tex'); os.makedirs(OUT, exist_ok=True)
N = 2048; F = np.float32
Y, X = np.mgrid[0:N, 0:N].astype(F)/N
class Mk:
    def __init__(s, seed): s.r = np.random.default_rng(seed)
    def n(s, scale, sy=None, amp=None):
        """Smooth tiling noise, 0..1, feature size in pixels."""
        sy = sy or scale; k = max(1, int(min(scale, sy)//4)); M = N//k if N % k == 0 else N; k = N//M
        a = gf(s.r.standard_normal((M, M)).astype(F), (sy/k, scale/k), mode='wrap')
        if k > 1: 
            g = np.arange(N, dtype=F)/k; a = map_coordinates(a, np.meshgrid(g, g, indexing='ij'), order=1, mode='grid-wrap')
        lo, hi = np.percentile(a[::8, ::8], [.5, 99.5]); return np.clip((a-lo)/(hi-lo), 0, 1).astype(F)
    def fbm(s, scale, o=5): 
        a = 0; w = 0
        for i in range(o): 
            k = .55**i; a = a+s.n(max(.7, scale/2**i))*k; w += k
        a = a/w; lo, hi = np.percentile(a[::8, ::8], [.5, 99.5]); return np.clip((a-lo)/(hi-lo), 0, 1)
    def cracks(s, cells, warp=.02, w=.0016):
        p = s.r.random((cells, 2)); P = np.concatenate([p+[i, j] for i in (-1,0,1) for j in (-1,0,1)]); t = cKDTree(P)
        q = np.stack([X+(s.fbm(40,5)-.5)*warp*2, Y+(s.fbm(40,5)-.5)*warp*2], -1)[::2, ::2]
        d = t.query(q.reshape(-1, 2), k=2, workers=-1)[0]; e = (d[:, 1]-d[:, 0]).reshape(N//2, N//2).astype(F); e = np.repeat(np.repeat(e, 2, 0), 2, 1); e = gf(e, .8, mode='wrap')
        return np.clip(1-e/w, 0, 1)*(s.fbm(150, 3) > .5)
sm = lambda a, b, x: (lambda t: t*t*(3-2*t))(np.clip((x-a)/(b-a), 0, 1))
mix = lambda a, b, t: a+(b-a)*t
def rgb(h): return np.array([int(h[i:i+2], 16) for i in (0, 2, 4)], F)/255
def col(c, *layers):
    """Paint: start colour, then (colour, mask) on top."""
    a = np.broadcast_to(rgb(c), (N, N, 3)).copy()
    for h, m in layers: a += (rgb(h)-a)*m[..., None]
    return a
def bricks(m, nx, ny, gap, rnd, wob=.004, shift=.5):
    """Laid stones: returns height profile 0..1, joint mask, id noise a, b."""
    wx = (m.fbm(26,4)-.5)*wob; wy = (m.fbm(26,4)-.5)*wob; u = (X+wx)*nx; v = (Y+wy)*ny
    row = np.floor(v); off = np.where(row % 2 == 0, 0, shift)+0*row; u = u+off; c = np.floor(u) % nx; row = row % ny
    fx = np.abs(u-np.floor(u)-.5); fy = np.abs(v-np.floor(v)-.5); dx = (.5-fx)/nx; dy = (.5-fy)/ny
    r = gap*rnd; qx = np.maximum(gap+r-dx, 0); qy = np.maximum(gap+r-dy, 0); d = r-np.sqrt(qx*qx+qy*qy)   # rounded box
    t = m.r.random((ny, nx, 4)).astype(F)[row.astype(int), c.astype(int)]; return d, r, t, (u-np.floor(u), v-np.floor(v))
def save(name, h, c, rough, depth, tile, ink_gain=1.0, extra_ink=None):
    """depth: metres between height 0 and 1. Ink and dirt gather where the surface is lower than its surroundings."""
    px = tile/N; gx = (np.roll(h, -1, 1)-np.roll(h, 1, 1))*depth/(2*px); gy = (np.roll(h, -1, 0)-np.roll(h, 1, 0))*depth/(2*px)
    cav = np.clip((gf(h, 5, mode='wrap')-h)*2.4, 0, 1)+np.clip((gf(h, 18, mode='wrap')-h)*1.3, 0, 1)*.7
    c = c*(1-np.clip(cav, 0, 1)*.55)[..., None]*(1+np.clip((h-gf(h, 6, mode='wrap'))*2.2, 0, .35))[..., None]
    steep = np.hypot(gx, gy); ink = sm(.45, .95, cav*1.25*ink_gain)+sm(1.1, 2.6, steep*ink_gain)*sm(0, .3, cav)*.8
    if extra_ink is not None: ink = np.maximum(ink, extra_ink)
    A = np.dstack([np.clip(c, 0, 1), np.clip(ink, 0, 1)]); B = np.dstack([.5-gx*.25, .5+gy*.25, rough, h])
    Image.fromarray((np.clip(A, 0, 1)*255).astype('u1'), 'RGBA').save(f'{OUT}/{name}_a.png', compress_level=3); Image.fromarray((np.clip(B, 0, 1)*255).astype('u1'), 'RGBA').save(f'{OUT}/{name}_n.png', compress_level=3); print(name, flush=True)

def t_clean():
    m = Mk(9); f = m.fbm(90,6); scr = sm(.90,.97,m.n(90,.9))*.5+sm(.92,.98,m.n(.9,60))*.35; sp = sm(.80,.92,m.n(5))*.5; run = sm(.6,.92,m.n(6,260))*sm(.4,.8,m.n(60,160))
    h = .6+.03*f-.08*scr; c = col('b8b8b6', ('9c9c9a', f*.5), ('77756f', run*.5), ('8a867c', sp*.4), ('e4e4e2', scr*.4)); save('clean', h, c, np.clip(.26+.10*f+.22*sp+.16*run,0,1), .0015, 1.2, .5)
def t_cloth():
    m = Mk(6); u, v = X*256*np.pi*2, Y*256*np.pi*2; tw = .5+.5*np.sin(u+v+ (m.n(8)-.5)*1.2); fz = m.n(1.1); wr = m.fbm(60,4); worn = sm(.6,.85,m.fbm(110,6)); st = sm(.58,.8,m.fbm(45,6))
    h = .45+.10*tw+.10*fz+.35*wr; c = col('b0aca6', ('8a8680', tw*.45), ('ccc6bc', worn*.45), ('5a5450', st*.55), ('6e5e4c', sm(.7,.9,m.fbm(30,5))*.35)); save('cloth', h, c, .82+.12*fz-.22*st, .0035, .9, .8)
if __name__ == '__main__':
    from concurrent.futures import ProcessPoolExecutor
    f = [v for k, v in list(globals().items()) if k.startswith('t_') and (len(sys.argv) < 2 or k[2:] in sys.argv[1:])]
    with ProcessPoolExecutor(3) as ex: [r.result() for r in [ex.submit(q) for q in f]]
    import fetch_surfaces
    if len(sys.argv) < 2: fetch_surfaces.main([])

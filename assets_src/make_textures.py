"""Real surfaces, drawn from nothing: height first, then colour, wear and ink all follow from that height.
Each set: <name>_a.png = colour (rgb) + ink (a);  <name>_n.png = slope x,y (rg) + roughness (b) + height (a). Tile = TILE metres."""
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

def t_brick():
    m = Mk(1); g = .0022; d, r, t, uv = bricks(m, 10, 30, g, 1.6, .0045)
    chip = m.fbm(14,5); d = d-sm(.66,.95,chip)*r*1.6-sm(.9,1,t[...,3])*.0015; face = sm(0, r*1.1, d); gr = m.fbm(5,4); big = m.fbm(120,5)
    pit = sm(.70,.86,m.n(2.4))*.10+sm(.74,.9,m.n(6))*.20
    h = face*(.62+.22*t[...,0]+.10*(uv[0]-.5)*(t[...,1]-.5)*2+.12*gr-pit)+(1-face)*(.12+.18*m.fbm(4,3))
    c = col('b4a49a', ('8a6e62', sm(.2,.9,t[...,1])*.9), ('5c4a48', sm(.72,.95,t[...,2])*.9), ('d8c4b0', sm(.80,1,t[...,0])*.6), ('6a5a56', sm(.45,.8,gr)*.45), ('e0d0c0', sm(.70,.9,chip)*face*.5))
    c = mix(c, col('9a938c', ('5e5a58', m.fbm(9,4))), (1-face)[...,None]); soot = sm(.45,.85,big)*.55+sm(.5,.9,m.n(34,260))*.35
    c = mix(c, rgb('2c2a30'), np.clip(soot,0,.8)[...,None]*.75); salt = sm(.72,.9,m.fbm(60,6))*sm(.35,.7,m.n(3)); c = mix(c, rgb('d9d6d0'), salt[...,None]*.45)
    save('brick', h, c, .78+.16*gr-.12*soot, .011, 2.4)
def t_plaster():
    m = Mk(2); big = m.fbm(170,6); peel = sm(.655,.668,big+(m.fbm(12,4)-.5)*.07); peel2 = sm(.60,.61,big+(m.fbm(9,4)-.5)*.09)
    d, r, t, _ = bricks(m, 10, 30, .0022, 1.6); face = sm(0, r*1.1, d); cr = m.cracks(16, .035, .0016)*(1-peel); cr2 = m.cracks(60, .03, .0010)*(1-peel)*.5; trowel = m.n(60,16); fine = m.n(1.4)
    h = mix(.74+.07*trowel+.05*fine-.35*np.maximum(cr,cr2)-.05*peel2, .10+.32*face*(.7+.3*t[...,0]), peel); rim = np.clip(gf(peel,7,mode='wrap')-peel,0,1)*(1-peel); h += rim*.12
    streak = sm(.52,.9,m.n(9,340))*.8*sm(.3,.7,m.n(60,200)); dirt = sm(.5,.95,m.fbm(90,6))
    c = col('c9c4b8', ('a8a296', trowel*.6), ('8f897c', peel2*.7), ('5a5650', streak*.62), ('4a4646', dirt*.5), ('e6e2d8', sm(.6,.9,m.fbm(30,5))*.3))
    bc = col('8a6e62', ('5c4a48', t[...,2]), ('a89a8c', 1-face)); c = mix(c, bc, peel[...,None]); save('plaster', h, c, .74+.12*fine-.18*streak, .013, 2.4, 1.0, sm(.3,.8,np.maximum(cr,cr2)))
def t_stone():
    m = Mk(3); f = m.fbm(26,6); pit = sm(.68,.85,m.n(3.2))*.35+sm(.76,.9,m.n(8))*.5; cr = m.cracks(9,.05,.0016); chis = m.n(3,40)
    h = .6+.22*f-pit*.4-.3*cr+.07*chis; streak = sm(.5,.85,m.n(12,300)); moss = sm(.62,.85,m.fbm(70,6))
    c = col('bdb8ac', ('8f8a80', f*.7), ('5c5852', streak*.7), ('6e6a52', moss*.35), ('d8d4c8', sm(.7,.95,m.fbm(12,4))*.4), ('4a4848', sm(.55,.95,m.fbm(110,5))*.5)); save('stone', h, c, .70+.18*f-.2*streak, .007, 1.6, 1.0, sm(.4,.9,cr))
def t_wood():
    m = Mk(4); k = 12; v = Y*k; row = np.floor(v); fy = np.abs(v-row-.5); t = m.r.random((k,4)).astype(F)[row.astype(int)%k]; edge = sm(0,.045,.5-fy)
    warp = (m.fbm(90,3)-.5)*.05; grain = map_coordinates(m.n(150,1.6), [((Y+warp)*N+t[...,0]*700)%N, (X*N+t[...,1]*900)%N], order=1, mode='grid-wrap').astype(F); g2 = map_coordinates(m.n(260,5), [((Y+warp)*N+t[...,2]*500)%N, (X*N)%N], order=1, mode='grid-wrap').astype(F)
    worn = sm(.50,.60,.55*m.fbm(70,6)+.45*m.n(60,5)); h = edge*(.60+.12*t[...,3]+.10*(1-worn)+.18*grain*(.35+.65*worn)+.08*g2)+(1-edge)*.05
    c = col('b8b0a4', ('8c8478', g2*.5), ('d0c8bc', sm(.7,.95,m.fbm(40,5))*.4)); w = col('7a6450', ('4a3a30', grain*.8), ('9a8670', g2*.5)); c = mix(c, w, worn[...,None]*.92)
    c = c*(.82+.3*t[...,0])[...,None]; c = mix(c, rgb('2a2626'), (sm(.5,.95,m.n(40,220))*.45)[...,None]); save('wood', h, c, .52+.34*worn, .006, 1.6)
def t_metal():
    m = Mk(5); f = m.fbm(80,7); rust = sm(.60,.67,f+(m.n(3)-.5)*.10); edge = sm(.565,.60,f)*(1-rust); scr = sm(.86,.95,m.n(120,1.0))*.6+sm(.88,.96,m.n(1.0,70))*.4; orange = m.n(5); drip = sm(.60,.9,m.n(7,240))*sm(.45,.7,f)
    h = .66+.05*orange+.05*m.n(1.2)-.12*scr+rust*(.10*m.fbm(6,5)-.16); c = col('b4b4b2', ('8e8e8e', m.fbm(40,5)*.6), ('dcdad4', edge*.5), ('6e4630', drip*.55)); rc = col('7a4628', ('3a2620', m.fbm(12,5)), ('b0683a', sm(.6,.9,m.n(5))*.7)); c = mix(c, rc, rust[...,None]); c = mix(c, rgb('e8e8e8'), (scr*(1-rust)*.35)[...,None])
    save('metal', h, c, np.clip(.36+.5*rust+.14*orange-.1*scr,0,1), .004, 1.2)
def t_clean():
    m = Mk(9); f = m.fbm(90,6); scr = sm(.90,.97,m.n(90,.9))*.5+sm(.92,.98,m.n(.9,60))*.35; sp = sm(.80,.92,m.n(5))*.5; run = sm(.6,.92,m.n(6,260))*sm(.4,.8,m.n(60,160))
    h = .6+.03*f-.08*scr; c = col('b8b8b6', ('9c9c9a', f*.5), ('77756f', run*.5), ('8a867c', sp*.4), ('e4e4e2', scr*.4)); save('clean', h, c, np.clip(.26+.10*f+.22*sp+.16*run,0,1), .0015, 1.2, .5)
def t_cloth():
    m = Mk(6); u, v = X*256*np.pi*2, Y*256*np.pi*2; tw = .5+.5*np.sin(u+v+ (m.n(8)-.5)*1.2); fz = m.n(1.1); wr = m.fbm(60,4); worn = sm(.6,.85,m.fbm(110,6)); st = sm(.58,.8,m.fbm(45,6))
    h = .45+.10*tw+.10*fz+.35*wr; c = col('b0aca6', ('8a8680', tw*.45), ('ccc6bc', worn*.45), ('5a5450', st*.55), ('6e5e4c', sm(.7,.9,m.fbm(30,5))*.35)); save('cloth', h, c, .82+.12*fz-.22*st, .0035, .9, .8)
def t_sett():
    m = Mk(7); d, r, t, uv = bricks(m, 10, 16, .0040, 2.6, .010); d = d-(m.fbm(18,4)-.5)*.004; face = sm(0, r*1.4, d); dome = 1-((uv[0]-.5)**2+(uv[1]-.5)**2)*1.1; f = m.fbm(8,5)
    h = face*(.50+.20*t[...,0]+.16*dome+.12*(uv[0]-.5)*(t[...,1]-.5)*2+.14*f-.10*sm(.72,.9,m.n(4)))+(1-face)*(.10+.14*m.fbm(4,3))
    c = col('8c8a88', ('5e5c60', sm(.2,.9,t[...,1])), ('a89e94', sm(.75,1,t[...,2])*.7), ('6a6866', f*.5)); c = mix(c, col('3c3834', ('57503f', m.fbm(20,4))), (1-face)[...,None]); c = mix(c, rgb('2a2a2e'), (sm(.5,.9,m.fbm(130,5))*.45)[...,None]); save('sett', h, c, .55+.25*f, .020, 2.4)
def t_slab():
    m = Mk(8); d, r, t, uv = bricks(m, 3, 4, .0022, 2.0, .003); face = sm(0, r*1.2, d); f = m.fbm(24,6); cr = m.cracks(20,.03,.0018)*face; gum = sm(.93,.96,m.n(9))*face
    h = face*(.60+.16*t[...,0]+.10*(uv[0]-.5)*(t[...,1]-.5)*2+.10*f-.10*sm(.7,.9,m.n(3))-.4*cr)+(1-face)*.12; c = col('a09c96', ('7c7a78', f*.8), ('b8b0a4', t[...,2]*.4), ('5a5856', sm(.55,.9,m.fbm(90,6))*.6), ('3e3c3c', gum*.7)); c = mix(c, rgb('38352f'), (1-face)[...,None]*.9); save('slab', h, c, .58+.24*f, .010, 2.4, 1.0, sm(.4,.9,cr))
if __name__ == '__main__':
    from concurrent.futures import ProcessPoolExecutor
    f = [v for k, v in list(globals().items()) if k.startswith('t_') and (len(sys.argv) < 2 or k[2:] in sys.argv[1:])]
    with ProcessPoolExecutor(3) as ex: [r.result() for r in [ex.submit(q) for q in f]]

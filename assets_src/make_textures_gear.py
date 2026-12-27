"""Picture sets for gun, hands, limbs and loose things. Same rules as make_textures.py, smaller pictures at a finer scale."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np, make_textures as mt
from make_textures import Mk, sm, mix, col, rgb, gf, map_coordinates
N = 1024; F = np.float32; mt.N = N; mt.Y, mt.X = np.mgrid[0:N, 0:N].astype(F)/N; X, Y = mt.X, mt.Y; 
def save(name, *a, **k):
    """As in make_textures.py, plus import settings: 'fix alpha border' off, because the ink lives in the alpha channel."""
    mt.save(name, *a, **k)
    for q in 'an':
        i = f'{mt.OUT}/{name}_{q}.png.import'
        if not os.path.exists(i) or 'fix_alpha_border=false' not in open(i).read(): open(i, 'w').write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=2\ncompress/high_quality=false\nmipmaps/generate=true\nprocess/fix_alpha_border=false\ndetect_3d/compress_to=0\n')

def t_leather():   # .25 m
    m = Mk(21); from scipy.spatial import cKDTree
    p = m.r.random((9000, 2)); P = np.concatenate([p+[i, j] for i in (-1,0,1) for j in (-1,0,1)]); d = cKDTree(P).query(np.stack([X+(m.fbm(40)-.5)*.02, Y+(m.fbm(40)-.5)*.02], -1).reshape(-1, 2), k=2, workers=2)[0]
    e = (d[:, 1]-d[:, 0]).reshape(N, N).astype(F); peb = sm(0, .0045, e); cr = np.maximum(m.cracks(60, .05, .004), m.cracks(160, .04, .003)*.6); big = m.fbm(120, 5); worn = sm(.55, .8, m.fbm(60, 6)); st = sm(.6, .85, m.fbm(90, 5))
    h = .5+.22*peb*(1-worn*.6)-.30*cr+.20*m.fbm(50, 4); c = col('b8a48e', ('8a7460', m.fbm(30, 5)*.7), ('d8c6ae', worn*.6), ('5a4a40', st*.6), ('3c322c', cr*.7)); save('leather', h, c, .56+.18*m.n(3)-.20*worn+.12*cr, .0016, .25, .8, sm(.4, .9, cr)*.7)
def t_wool():      # .4 m, heavy wet coat cloth
    m = Mk(22); k = 110*np.pi*2; w = (m.fbm(30, 3)-.5)*2.5; tw = .5+.5*np.sin((X+Y)*k+w); tw2 = .5+.5*np.sin((X-Y)*k*.5+w); fz = m.n(1.0); pill = sm(.80, .92, m.n(3.5)); wr = m.fbm(80, 4); wet = sm(.45, .75, m.fbm(110, 6))
    h = .45+.10*tw+.04*tw2+.13*fz+.10*pill+.22*wr; c = col('b2aeaa', ('8c8884', tw*.5), ('c8c4be', pill*.4), ('645f5e', wet*.65), ('7a6e62', sm(.7, .9, m.fbm(40, 5))*.35)); save('wool', h, c, .86-.34*wet+.08*fz, .0022, .4, .7)
def t_glaze():     # .3 m, old porcelain
    m = Mk(23); cr = np.maximum(m.cracks(70, .03, .0016), m.cracks(260, .03, .0016)*.6); run = sm(.55, .9, m.n(8, 160)); chip = sm(.965, .98, m.fbm(16, 4)); rust = sm(.7, .9, m.fbm(70, 5)); spot = sm(.95, .99, m.n(3))
    h = .7+.05*m.fbm(120, 3)-.10*cr-.55*chip; c = col('dedcd2', ('b8b09c', run*.55), ('8a7a62', rust*.5), ('55504a', spot*.7), ('6a6256', cr*.7)); c = mix(c, rgb('b09a7e'), chip[..., None]*.8); save('glaze', h, c, np.clip(.16+.5*chip+.25*rust*run+.2*spot, 0, 1), .0014, .3, .7, sm(.45, .95, cr)*.4)
def t_lacquer():   # .5 m, folded black paper under many coats of lacquer
    m = Mk(24); cr = np.maximum(m.cracks(26, .015, .0020), m.cracks(110, .02, .0015)*.7); fib = m.n(1.2, 40)*.5+m.n(40, 1.2)*.5; cloud = m.fbm(150, 5); lay = sm(.50, .53, cloud+(m.fbm(12, 4)-.5)*.05); scr = sm(.90, .97, m.n(130, .8))+sm(.92, .98, m.n(.8, 90))*.7; dust = sm(.80, .94, m.n(2.5))
    h = .6+.05*fib+.10*lay-.40*cr-.08*scr+.10*m.fbm(90, 3); c = col('6e7280', ('3c404e', lay*.7), ('a2a8bc', scr*.5), ('b8c0d8', cr*.55), ('8890a4', dust*.35), ('4a4e5e', fib*.3)); save('lacquer', h, c, np.clip(.20+.16*lay+.22*dust+.14*fib+.25*cr, 0, 1), .0016, .5, .5)
def t_timber():    # .8 m, one sawn board, grain along u
    m = Mk(25); warp = (m.fbm(110, 3)-.5)*.10; kn = m.r.random((7, 2)).astype(F); wy = warp.copy(); ring = np.zeros((N, N), F); core = np.zeros((N, N), F)
    for q in kn: dx = (X-q[0]+.5) % 1-.5; dy = (Y-q[1]+.5) % 1-.5; e = np.sqrt((dx*.55)**2+dy**2); wy += np.sign(dy)*.020*np.exp(-(e/.030)**2); core = np.maximum(core, sm(.013, .009, e)); ring = np.maximum(ring, sm(.022, .012, e))
    yy = (Y+wy)*N; g = map_coordinates(m.n(170, 1.8), [yy % N, X*N], order=1, mode='grid-wrap').astype(F); g2 = map_coordinates(m.n(260, 6), [yy % N, X*N], order=1, mode='grid-wrap').astype(F); split = map_coordinates(sm(.90, .97, m.n(210, 1.5)), [yy % N, X*N], order=1, mode='grid-wrap').astype(F)*sm(.4, .7, m.fbm(90, 4))
    saw = .5+.5*np.sin((X+.06*np.sin(Y*np.pi*2)+(m.fbm(60, 3)-.5)*.02)*np.pi*2*70); saw = saw*sm(.4, .8, m.fbm(110, 4)); grey = sm(.35, .75, m.fbm(120, 6)); stain = sm(.55, .85, m.fbm(100, 5)); dent = sm(.84, .93, m.n(9))
    h = .6+.18*g+.10*g2-.45*split+.08*saw-.18*dent-.10*core; c = col('a68a68', ('6e5238', g*.75), ('c4aa84', g2*.4), ('8e8a84', grey*.6), ('4a3a2c', stain*.55), ('3a281c', core*.85), ('5a3e28', ring*.5), ('3a3430', dent*.4)); save('timber', h, c, .70+.18*g-.15*stain, .0035, .8, 1.0, sm(.4, .9, split))
def t_paintwood():  # .8 m, painted board: the paint lifts along the grain
    m = Mk(31); warp = (m.fbm(110, 3)-.5)*.06; yy = (Y+warp)*N; g = map_coordinates(m.n(170, 1.8), [yy % N, X*N], order=1, mode='grid-wrap').astype(F); fl = map_coordinates(m.n(60, 6), [yy % N, X*N], order=1, mode='grid-wrap').astype(F)
    fl2 = map_coordinates(m.n(26, 2.2), [yy % N, X*N], order=1, mode='grid-wrap').astype(F); f = .40*m.fbm(46, 7)+.32*fl+.28*fl2; bare = sm(.60, .615, f); rim = sm(.575, .60, f)*(1-bare); dirt = sm(.45, .9, m.fbm(110, 6)); dent = sm(.86, .94, m.n(7)); scr = sm(.92, .98, m.n(120, 1.1))
    h = .62+.05*g+.04*m.n(3)-bare*(.16-.10*g)+.05*rim-.12*dent-.08*scr; c = col('c8c6be', ('a4a29a', m.fbm(40, 5)*.6), ('e2e0d8', rim*.7), ('8a8880', g*.25), ('5a564e', dirt*.45), ('6a665c', scr*.4)); w = col('7c7468', ('4c443a', g*.8), ('948c80', m.fbm(20, 4)*.4)); c = mix(c, w, bare[..., None]); c = mix(c, rgb('3c3832'), dent[..., None]*.5); save('paintwood', h, c, .52+.30*bare+.06*g, .0030, .8)
def t_enamel():    # .8 m, thick old paint on sheet steel: chips, runs, rust blooms, handling scratches
    m = Mk(26); f = m.fbm(60, 7)+(m.n(4)-.5)*.06; bare = sm(.735, .745, f); rim = sm(.71, .735, f)*(1-bare); sc = sm(.90, .96, m.n(150, .9))+sm(.92, .97, m.n(.9, 110)); sc = np.clip(sc, 0, 1)*sm(.35, .7, m.fbm(70, 4)); drip = sm(.55, .9, m.n(6, 170))*sm(.55, .76, gf(f, (40, 2), mode='wrap')); or_ = m.n(4); dent = m.fbm(130, 2); spk = sm(.82, .92, m.n(3))*sm(.4, .7, m.fbm(80, 4))
    h = .66+.05*or_+.30*(dent-.5)-.16*bare*(1-.5*m.fbm(5, 4))+.05*rim-.10*sc-.10*spk; c = col('b8b8b4', ('94948e', m.fbm(60, 5)*.6), ('d4d4cc', rim*.7), ('6a4a34', drip*.65), ('d8d8d4', sc*.45), ('57402f', spk*.7)); r = col('5a3a2a', ('2e2422', m.fbm(10, 5)), ('9a5c34', sm(.6, .9, m.n(5))*.6), ('8a8a8a', sm(.55, .75, m.fbm(30, 5))*.5)); c = mix(c, r, bare[..., None]); c = mix(c, rgb('4a4844'), (sm(.55, .9, m.fbm(120, 5))*.45)[..., None])
    save('enamel', h, c, np.clip(.34+.10*or_+.42*bare+.15*drip, 0, 1), .0040, .8, 1.0, bare*sm(.9, .6, gf(bare, 3, mode='wrap'))*.7)
def t_zinc():      # .8 m, galvanised sheet: crystal flowers, white rust, dents
    m = Mk(27); from scipy.spatial import cKDTree
    p = m.r.random((900, 2)); t = m.r.random(900).astype(F); P = np.concatenate([p+[i, j] for i in (-1,0,1) for j in (-1,0,1)]); i = cKDTree(P).query(np.stack([X+(m.fbm(12)-.5)*.02, Y+(m.fbm(12)-.5)*.02], -1).reshape(-1, 2), workers=2)[1] % 900; cry = t[i].reshape(N, N)
    f = m.fbm(90, 7); rust = sm(.68, .73, f+(m.n(3)-.5)*.1); wh = sm(.55, .85, m.fbm(50, 6)); drip = sm(.6, .9, m.n(6, 200))*sm(.45, .7, f); sc = np.clip(sm(.90, .97, m.n(140, .9))+sm(.9, .97, m.n(.9, 120)), 0, 1); dent = m.fbm(120, 2); h = .6+.03*cry+.34*(dent-.5)-.10*sc+rust*(.12*m.fbm(6, 4)-.10)+.04*wh
    c = col('a8acae', ('80868c', cry*.6), ('c8c8c2', wh*.45), ('6a5240', drip*.6), ('dcdcd8', sc*.35), ('4a4a4c', sm(.5, .9, m.fbm(100, 5))*.5)); c = mix(c, col('6e4228', ('33241e', m.fbm(12, 5)), ('a4683c', sm(.6, .9, m.n(5))*.6)), rust[..., None]); save('zinc', h, c, np.clip(.30+.14*cry+.22*wh+.4*rust, 0, 1), .0045, .8)
def t_canvas():    # .8 m, awning duck: weave, water marks, mildew
    m = Mk(28); k = 200*np.pi*2; w = (.5+.5*np.sin(X*k))*(.5+.5*np.sin(Y*k)); run = sm(.5, .9, m.n(14, 260)); tide = m.fbm(130, 4); ring = np.exp(-((tide-.55)/.012)**2)+np.exp(-((tide-.68)/.010)**2)*.7; mil = sm(.78, .9, m.n(4))*sm(.5, .75, m.fbm(80, 4)); cre = m.cracks(14, .03, .006); fold = m.fbm(90, 3)
    h = .5+.05*w+.30*(fold-.5)+.16*cre+.05*m.n(1.2); c = col('c2beb4', ('9a968c', w*.12), ('8a8478', run*.55), ('6e6658', ring*.45), ('4a4a40', mil*.65), ('dcd8cc', cre*.3), ('6a665e', sm(.55, .9, m.fbm(110, 5))*.5)); save('canvas', h, c, .80-.2*run, .0050, .8, .8)
def t_paper():     # .3 m, printed label, wrinkled and wet
    m = Mk(29); cre = np.maximum(m.cracks(30, .03, .004), m.cracks(90, .03, .003)*.6); st = m.fbm(90, 5); fib = m.n(1.1, 6); ring = np.exp(-((st-.6)/.015)**2); tear = sm(.80, .82, m.fbm(40, 5)); h = .5+.2*cre+.10*fib+.25*(m.fbm(60, 3)-.5); c = col('d8ceb4', ('b09c78', sm(.5, .8, st)*.6), ('7a6448', ring*.5), ('8e846e', cre*.5), ('9a927e', fib*.25), ('7c7466', tear*.7)); save('paper', h, c, .82-.25*st, .0014, .3, .7)
def t_blackglass(): # .5 m, dark glass: swirls inside, chipped flakes, fine scratches
    m = Mk(30); sw = m.fbm(140, 3); band = .5+.5*np.sin(sw*26+X*np.pi*4); seed = sm(.93, .97, m.n(3)); sc = np.clip(sm(.92, .98, m.n(150, .8))+sm(.93, .98, m.n(.8, 80)), 0, 1); con = .5+.5*np.sin(m.fbm(60, 3)*60); con *= sm(.62, .75, m.fbm(90, 4)); h = .6+.08*band*.5-.06*sc+.10*con; c = col('5a6070', ('9098b0', band*.35), ('c0c8dc', sc*.5), ('c8d0e8', seed*.6), ('323644', sw*.5)); save('blackglass', h, c, np.clip(.10+.05*band+.25*sc+.08*con, 0, 1), .0010, .5, .3)
if __name__ == '__main__':
    from concurrent.futures import ProcessPoolExecutor
    f = [v for k, v in list(globals().items()) if k.startswith('t_') and (len(sys.argv) < 2 or k[2:] in sys.argv[1:])]
    with ProcessPoolExecutor(3) as ex: [r.result() for r in [ex.submit(q) for q in f]]

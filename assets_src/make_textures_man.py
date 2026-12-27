"""The Clockman's own pictures. Run alone it makes the tiling rubber/leather and the dial.
The cloth picture (man_coat) is painted by make_clockman.py, because it is measured from the draped cloth:
paint_coat() gets the dense cloth and the game mesh, and stores the folds the game mesh cannot hold, seams, stitches, wear, mud and ink."""
import numpy as np, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_textures import Mk, N, F, X, Y, sm, mix, rgb, col, save, gf, OUT
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import map_coordinates
IMP = '''[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://assets/tex/%s"

[params]

compress/mode=2
compress/high_quality=true
compress/normal_map=0
mipmaps/generate=true
process/fix_alpha_border=false
detect_3d/compress_to=0
'''
def imp(name):
    """Import settings: packed for the graphics card, with mipmaps, and colours under zero ink left alone."""
    for k in 'an':
        p = f'{OUT}/{name}_{k}.png.import'
        if not os.path.exists(p): open(p, 'w').write(IMP % f'{name}_{k}.png')
def store(name, A, B):
    Image.fromarray((np.clip(A, 0, 1)*255).astype('u1'), 'RGBA').save(f'{OUT}/{name}_a.png', compress_level=1); Image.fromarray((np.clip(B, 0, 1)*255).astype('u1'), 'RGBA').save(f'{OUT}/{name}_n.png', compress_level=1); imp(name); print(name, flush=True)

def t_rub():
    """Leather and rubber: fine grain, creases, scuffs down to paler hide."""
    m = Mk(21); g = m.n(3.2); g2 = m.n(7); cr = m.cracks(38, .03, .0022); cr2 = m.cracks(90, .02, .0014)*.6; big = m.fbm(120, 6); sc = sm(.62, .85, m.fbm(60, 6))*sm(.35, .7, m.n(2)); ln = sm(.90, .97, m.n(60, 1.2))*.7+sm(.92, .98, m.n(1.2, 50))*.5
    h = .5+.12*g+.10*g2-.30*np.maximum(cr, cr2)+.10*big-.10*ln
    c = col('a8a29a', ('7c766e', g*.4), ('d6cab8', sc*.55), ('5a544c', sm(.5, .9, big)*.5), ('e4dccc', ln*.5)); save('man_rub', h, c, np.clip(.50+.18*g+.20*sc-.12*big, 0, 1), .0016, .6, .7, sm(.4, .9, cr)*.8); imp('man_rub')

def t_dial():
    """Enamel gauge face, 14 cm across the picture."""
    S = 1024; T = .14; ss = 2; im = Image.new('L', (S*ss, S*ss), 0); d = ImageDraw.Draw(im); amb = Image.new('L', im.size, 0); da = ImageDraw.Draw(amb); c = S*ss/2; k = S*ss/T
    p = lambda a, r: (c+np.sin(a)*r*k, c-np.cos(a)*r*k)
    for i in range(60):
        a = i*np.pi/30; five = i % 5 == 0; d.line([p(a, .0555), p(a, .0475 if five else .0520)], fill=255, width=int((.0026 if i % 15 == 0 else .0019 if five else .0007)*k))
    d.ellipse([c-.0560*k, c-.0560*k, c+.0560*k, c+.0560*k], outline=255, width=int(.0009*k)); d.ellipse([c-.0466*k, c-.0466*k, c+.0466*k, c+.0466*k], outline=255, width=int(.0004*k))
    f = ImageFont.load_default(int(.0088*k)); f2 = ImageFont.load_default(int(.0036*k)); f3 = ImageFont.load_default(int(.0030*k))
    for i in range(12):
        a = (i or 12)*np.pi/6; q = p(a, .0400); d.text(q, str(i or 12), font=f, fill=255, anchor='mm', stroke_width=int(.0003*k), stroke_fill=255)
    d.text((c, c+.0195*k), 'NOONDAY', font=f2, fill=255, anchor='mm', stroke_width=2, stroke_fill=255); d.text((c, c+.0238*k), 'LIGHT & POWER', font=f3, fill=255, anchor='mm')
    da.arc([c-.0512*k, c-.0512*k, c+.0512*k, c+.0512*k], -120, -60, fill=255, width=int(.0040*k))
    P = np.asarray(im.resize((S, S), Image.LANCZOS), F)/255; Am = np.asarray(amb.resize((S, S), Image.LANCZOS), F)/255
    m = Mk(31); q = lambda a: a[::2, ::2]; y, x = np.mgrid[0:S, 0:S].astype(F)/S-.5; r = np.hypot(x, y)*T
    craze = q(m.cracks(46, .02, .0012)); st = q(m.fbm(110, 6)); fine = q(m.fbm(20, 5)); rust = sm(.050, .0615, r+(fine-.5)*.012); P = P*(1-.55*sm(.62, .8, q(m.fbm(12, 5)))); run = q(sm(.62, .9, m.n(7, 200)))*sm(-.01, .05, -y*T+.02)
    c = np.broadcast_to(rgb('efe6d0'), (S, S, 3)).copy()
    for h, w in (('c9b68c', sm(.4, .9, st)*.65), ('8a6a40', rust*.75), ('a08a60', run*.45), ('8c7a58', craze*.5), ('d88a20', Am*.85), ('14120f', P*.96), ('5a3c20', sm(.74, .9, fine)*sm(.03, .055, r)*.6)): c += (rgb(h)-c)*w[..., None]
    hgt = .5+.02*fine-.06*craze; gx = np.gradient(hgt, axis=1)*S*.0016/T; gy = np.gradient(hgt, axis=0)*S*.0016/T
    store('man_dial', np.dstack([c, craze*.35+sm(.0585, .063, r)*.8]), np.dstack([.5-gx*.25, .5+gy*.25, np.clip(.22+.35*rust+.15*st, 0, 1), hgt]))

def paint_coat(jobs, tile):
    """jobs: dicts with P (dense rows x cols x 3), low (game mesh rows x cols x 3), rows/cols (dense index of the game rows/cols), at (u, v), size (w, h) in metres,
    regions [(r0, r1, c0, c1, kind)] in dense index, seams [('r'|'c', index, r0, r1)], text, mud(v)->0..1."""
    m = Mk(41); S = N; pm = S/tile; A = np.zeros((S, S, 4), F); A[..., :3] = .6; B = np.zeros((S, S, 4), F); B[...] = (.5, .5, .85, .5)
    import make_textures as MT; MT.N = S//2; big = lambda t: np.tile(t, (2, 2))          # noise at half the size, laid twice: four times faster
    fuzz = big(m.n(1.1)); tw = .5+.5*np.sin((X+Y)*S*2*np.pi/4.0+(big(m.n(9))-.5)*1.6); f12 = big(m.fbm(14, 5)); f40 = big(m.fbm(45, 5)); f120 = big(m.fbm(120, 5)); fold = big(m.fbm(34, 4)); rid = big(1-np.abs(2*m.n(26, 11)-1)); rid2 = big(1-np.abs(2*m.n(9, 22)-1)); drip = big(m.n(7, 120)); crack = big(sm(.955, .985, 1-np.abs(2*m.fbm(16, 4)-1))*sm(.45, .6, m.fbm(60, 3))); MT.N = S
    for J in jobs:
        P = J['P']; mr, mc = P.shape[:2]; w, h = (int(round(q*pm)) for q in J['size']); u0, v0 = (int(round(q*pm)) for q in J['at']); pad = 5
        yy = (np.arange(-pad, h+pad)+.5)/h*(mr-1); xx = (np.arange(-pad, w+pad)+.5)/w*(mc-1); G = np.meshgrid(np.clip(yy, 0, mr-1), np.clip(xx, 0, mc-1), indexing='ij'); sl = np.s_[max(0, v0-pad):v0+h+pad, max(0, u0-pad):u0+w+pad]; cut = np.s_[max(0, pad-v0):, max(0, pad-u0):]
        E = np.concatenate([P[:, -5:-1], P, P[:, 1:5]], 1); up = np.stack([map_coordinates(E[..., i], [G[0], G[1]+4], order=3, mode='nearest') for i in range(3)], -1)
        px = lambda a: np.gradient(a, axis=1); py = lambda a: np.gradient(a, axis=0); nr = lambda v: v/(np.linalg.norm(v, axis=-1, keepdims=True)+1e-12)
        out = -1 if J.get('inside') else 1; NH = nr(np.cross(px(up), py(up)))*out
        L = J['low']; lu = np.concatenate([L[:, -2:-1], L, L[:, 1:2]], 1); LN = nr(np.cross(np.gradient(lu, axis=1), np.gradient(lu, axis=0)))[:, 1:-1]*out
        ri = np.interp(G[0][:, 0], J['rows'], np.arange(len(J['rows']))); ci = np.interp(G[1][0], J['cols'], np.arange(len(J['cols']))); GL = np.meshgrid(ri, ci, indexing='ij'); bl = lambda Q: np.stack([map_coordinates(Q[..., i], GL, order=1, mode='nearest') for i in range(3)], -1)
        NL = nr(bl(LN)); low = bl(L); T = px(gf(low, (2, 2, 0))); T = nr(T-NL*(T*NL).sum(-1, keepdims=True)); Bt = np.cross(NL, T); Bt *= np.sign((Bt*py(low)).sum(-1, keepdims=True).mean())
        a = np.clip((NH*NL).sum(-1), .25, 1); sx = np.clip(-(NH*T).sum(-1)/a, -1.6, 1.6); sy = np.clip(-(NH*Bt).sum(-1)/a, -1.6, 1.6)          # slope the game mesh is missing
        # creases: where the dense cloth lies below its own smooth shape
        sp = [gf(up, (q, q, 0), mode='nearest') for q in (9, 22)]; val = [((s_-up)*NH).sum(-1) for s_ in sp]; deep = sm(.0012, .0050, val[0])*.8+sm(.004, .013, val[1])*.6; ridge = sm(.0010, .0040, -val[0])
        n = lambda t, dy=0, dx=0: np.roll(t, (dy-v0, dx-u0), (0, 1))[:h+2*pad, :w+2*pad]
        busy = np.clip(gf(np.abs(val[0]), 12)*400, 0, 1); H = .00022*n(tw)+.00025*n(fuzz)+(.0008+.0022*busy)*n(rid)**3+(.0005+.0010*busy)*n(rid2)**4+.0012*n(fold)     # metres
        fz, fa, fb, fc = n(fuzz), n(f12), n(f40), n(f120); ink = sm(.30, .85, deep+(fa-.5)*.35)*.95
        c = np.broadcast_to(rgb('a9a5a0'), H.shape+(3,)).copy(); rough = .84+.1*fz-.10*sm(.5, .9, fb); lay = lambda hx, k: c.__iadd__((rgb(hx)-c)*np.clip(k, 0, 1)[..., None])
        lay('7e7a76', n(tw)*.35); lay('cfc8bc', sm(.55, .85, fc)*.35); lay('4e4a48', sm(.55, .85, fb)*.55); lay('6e5c48', sm(.68, .9, fa)*.35)
        lay('ddd6ca', ridge*(.25+.75*fa)*.85); lay('3a3634', np.clip(deep, 0, 1)*.65)
        R = G[0]; C = G[1]; kr = (mr-1)/h; kc = (mc-1)/w                      # dense rows/cols per pixel
        for r0, r1, c0, c1, kind in J['regions']:
            dr = np.minimum(R-r0, r1-R)/kr; dc = np.minimum(C-c0, c1-C)/kc if c1-c0 < mc-2 else np.full_like(R, 99.); e = np.minimum(dr, dc); M = sm(-.5, .8, e)          # pixels inside the edge
            if kind in ('hivis', 'reflect'):
                tone = col0(R.shape, 'c9c4ba'); wear = sm(.60, .80, fb*.6+fa*.4); g = .5+.5*np.sin(C/kc*2*np.pi/5)*np.sin(R/kr*2*np.pi/5)
                if kind == 'reflect': tone += (rgb('8f9092')-tone)*(g*.35)[..., None]; H = H*(1-.6*M)+M*g*.00012; tone += (rgb('6c665c')-tone)*(n(crack)*.8)[..., None]
                else: tone += (rgb('a8a298')-tone)*(n(tw)*.4)[..., None]
                for hx, k in (('8a7c66', wear*.75), ('57504a', sm(.58, .85, n(drip))*.55), ('4c463e', np.clip(deep, 0, 1)*.75), ('6a5e4c', sm(5, 0, e)*.6)): tone += (rgb(hx)-tone)*np.clip(k, 0, 1)[..., None]
                c = c*(1-M[..., None])+tone*M[..., None]; rough = mix(rough, (.42 if kind == 'reflect' else .66)+.25*wear, M); H = H+M*.0011
            elif kind in ('yoke', 'cuff'): c = mix(c, mix(c, rgb('6e6a68'), .5), M[..., None]); rough = mix(rough, .50+.2*fa, M); H = H+M*.0012
            edge = np.exp(-(e/1.1)**2)*(1-.6*sm(.55, .7, fa)); ink = np.maximum(ink, edge*.95)
            if min(r1-r0, c1-c0) > 1:
                along = np.where(dr < dc, C/kc, R/kr); st = np.exp(-((e-4.0)/.75)**2)*(np.mod(along, 6) < 4); c += (rgb('d8cfbc' if kind not in ('hivis',) else '5c4a34')-c)*(st*.55)[..., None]; H = H-np.exp(-((e-4.0)/1.4)**2)*.0005
        for s in J['seams']:
            e = np.abs((R-s[1])/kr) if s[0] == 'r' else np.abs((C-s[1])/kc); on = sm(s[2]-.5, s[2]+.5, C if s[0] == 'r' else R)*(1-sm(s[3]-.5, s[3]+.5, C if s[0] == 'r' else R)); al = C/kc if s[0] == 'r' else R/kr
            ink = np.maximum(ink, np.exp(-(e/1.0)**2)*on*.9*(1-.5*sm(.6, .8, fa))); st = np.exp(-((e-5)/.8)**2)*(np.mod(al, 6) < 4)*on; c += (rgb('c8c0b0')-c)*(st*.45)[..., None]; H = H-np.exp(-(e/2.2)**2)*.0014*on+np.exp(-((e-6)/4)**2)*on*(.0010+.0012*np.sin(al*2*np.pi/23+fa*6))
        if 'text' in J:
            t, r, cc, hh = J['text']; s4 = 4; ph = hh*pm; im = Image.new('L', (int(w*s4), int(ph*1.6*s4)), 0); ImageDraw.Draw(im).text((im.width/2, im.height/2), t, font=ImageFont.load_default(int(ph*s4*1.25)), fill=255, anchor='mm', stroke_width=s4, stroke_fill=255)
            t = np.asarray(im.resize((w, im.height//s4), Image.LANCZOS), F)[::-1, ::-1]/255; y = int(r/kr)-t.shape[0]//2+pad; x = int(cc/kc-w/2)+pad; M = np.zeros_like(R); M[y:y+t.shape[0], max(x, 0):x+w] = t[:, max(0, -x):][:, :M.shape[1]-max(x, 0)]
            M *= 1-sm(.60, .75, fa)*.7; c += (rgb('fffaf0')-c)*(M*1.0)[..., None]*(1-.4*np.clip(deep, 0, 1))[..., None]
        mud = J['mud'](R/(mr-1)); lay('6a5a48', sm(.45, .9, mud+(fa-.5)*.9+(fb-.5)*.6)*.75); lay('2e2a28', sm(.75, 1.1, mud+(fb-.5)*.7)*.6); wet = sm(.55, .85, n(drip))*sm(.3, .7, fc); lay('4a4848', wet*.35); rough = rough-.15*wet
        gx = np.gradient(H, axis=1)*pm; gy = np.gradient(H, axis=0)*pm
        A[sl] = np.dstack([c*(1-.35*np.clip(gf(deep, 3), 0, 1))[..., None], ink])[cut]; B[sl] = np.dstack([.5-(sx+gx)*.25, .5+(sy+gy)*.25, np.clip(rough, 0, 1), np.full_like(ink, .5)])[cut]
    store('man_coat', A, B)
def col0(shape, hx): return np.broadcast_to(rgb(hx), shape+(3,)).copy()
if __name__ == '__main__': t_rub(); t_dial()

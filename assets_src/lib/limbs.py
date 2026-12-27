"""The Clasp and the Fan: black paper folded into hard diamonds, stiffened with umbrella ribs, stretchers and hinge pins; thin blue seams in the folds.
Every piece starts at the origin and points along +Y; lengths must match LEN in limbs.gd and the finger lengths there."""
import math, numpy as np
from mathutils import Matrix, Vector
from gearkit import *
import gearkit as gk
WEAR.update({'paper_black': 'crease', 'rib': 'rib_hi', 'glass_black': 'glass_edge'})
T3 = [(math.cos(2*pi*k/3+pi/2), math.sin(2*pi*k/3+pi/2)) for k in range(3)]; XR = (0, pi/2, 0); Y = (-pi/2, 0, 0)
def folded(g, m, st, n=6, phase=0., seam=(), lift=.0014, seam_r=.0021, squash=1.):
    """Tube folded like a paper lantern: every ring is turned half a step, so the skin breaks into flat diamonds. st: (y, r, (x, z) offset)."""
    R_ = []
    for i, q in enumerate(st):
        y, r = q[:2]; ox, oz = q[2] if len(q) > 2 else (0, 0); a0 = phase+(pi/n if i % 2 else 0); R_.append([Vector((ox+r*math.cos(a0+2*pi*k/n), y, oz+r*squash*math.sin(a0+2*pi*k/n))) for k in range(n)])
    V = [v for r in R_ for v in r]; Fc = []
    for i in range(len(st)-1):
        for k in range(n):
            j = (k+1) % n; a, b = i*n, (i+1)*n
            if i % 2: Fc += [(a+k, a+j, b+j), (a+k, b+j, b+k)]        # this ring is ahead by half a step
            else: Fc += [(a+k, a+j, b+k), (a+j, b+j, b+k)]
    Fc += [tuple(range(n))[::-1], tuple(range((len(st)-1)*n, len(st)*n))]
    c = sum(V, Vector((0,0,0)))/len(V); vol = sum((V[f[0]]-c).dot((V[f[i]]-c).cross(V[f[i+1]]-c)) for f in Fc for i in range(1, len(f)-1)); Fc = [f[::-1] for f in Fc] if vol < 0 else Fc
    g.put(V, Fc, m, [[(V[i].y, V[i].x+V[i].z) for i in f] for f in Fc])
    for k in seam:            # glowing thread in the folds, running zigzag from ring to ring
        P = [R_[i][k % n] for i in range(1, len(st)-1)]; P = [p+Vector((p.x-q[2][0] if len(q) > 2 else p.x, 0, p.z-q[2][1] if len(q) > 2 else p.z)).normalized()*lift for p, q in zip(P, st[1:-1])]
        g.pipe('glow_hush', P, seam_r, 3, 1, (0, 0, 1), line=False)
    return R_
def bar(g, m, P, w, h, up=(0,0,1), sub=1, line=None):
    """Flat rib with a rounded back. w, h: half sizes, may be lists."""
    g.pipe(m, P, h, 4, sub, up, sect=[(-w, -1), (w, -1), (w*.75, .8), (0, 1.25), (-w*.75, .8)], line=line)
def fork(g, m, y, z, w, l, r, t=.0045, back=True):
    """Two cheek plates round a hinge pin across X."""
    for s in (-1, 1): g.plate(m, [(y-l, z-r*.55), (y-l*.3, z-r*.95), (y+r*.45, z-r*.9), (y+r, z), (y+r*.45, z+r*.9), (y-l*.3, z+r*.95), (y-l, z+r*.55)], t, s*w, .0010)
def pin(g, r, w, n=8):
    """Hinge across X at the origin: barrel, washers, pin heads with a slot."""
    g.cyl('rib', r, w*1.30, (0,0,0), XR, n, .0014)
    for s in (-1, 1): g.cyl('rib', r*.62, .0070, (s*(w+.0045),0,0), XR, 6, line=False); g.lathe('glow_hush', [(r*1.05,-.0011), (r*1.05,.0011)], n, (s*w*.42,0,0), XR, line=False, caps=False)
def seg(name, L, r0, r1):
    g = G(name); g.sm = .25; R = lambda t: r0+(r1-r0)*t
    st = [(L*.045, r0*.42), (L*.10, r0*.78)]+[(L*t, R(t)*k) for t, k in ((.20,.98), (.31,.86), (.42,.90), (.53,.78), (.64,.82), (.75,.70), (.85,.74), (.925,.52))]+[(L*.965, r1*.40)]
    folded(g, 'paper_black', st, 6, pi/6, seam=(0, 2, 4))
    g.sm = .9
    # crown ring, runner ring, three ribs with stretchers; the ribs end in thorns that overlap the next joint
    g.lathe('rib', [(r0*.60,-.006),(r0*.86,-.0045),(r0*.86,.0045),(r0*.60,.006)][::1], 8, (0,L*.085,0), Y, line=False, caps=False); g.lathe('rib', [(R(.5)*.84,-.007),(R(.5)*1.0,-.005),(R(.5)*1.0,.005),(R(.5)*.84,.007)], 8, (0,L*.475,0), Y, line=False, caps=False)
    for x, z in T3:
        p = lambda t, k: (x*R(t)*k, L*t, z*R(t)*k); up = (z, 0, -x)
        g.pipe('rib', [p(.08,.80), p(.17,1.26), p(.36,1.44), p(.62,1.36), p(.84,1.16), p(.955,1.04), p(1.015,1.30)], [.0040,.0046,.0044,.0040,.0036,.0030,.0006], 4, 1, (x,0,z), sect=[(-.6,-1), (.6,-1), (.55,.9), (-.55,.9)])
        bar(g, 'rib', [p(.475,.98), p(.68,1.30)], .8, .0026, (x,0,z), line=False); g.box('rib', (.0085,.012,.0085), p(.68,1.31), (0,-math.atan2(z,x),0), 0, line=False)
    pin(g, r0*.40, r0*.74); fork(g, 'rib', L-.004, 0, r1*.36, r1*1.7, r1*.62, .0040)
def limbs():
    for i, (L, a, b) in enumerate(((.62,.060,.052), (.62,.052,.045), (.58,.045,.038), (.50,.038,.032))): seg('Seg%d' % i, L, a, b)
    # palm: a folded bud with three forks for the fingers and a slit of light in the middle
    p = G('Palm'); p.sm = .25; folded(p, 'paper_black', [(-.022,.026), (.004,.050), (.034,.058), (.062,.047), (.082,.040), (.098,.024)], 6, pi/6, seam=(1, 3, 5)); p.sm = .9
    p.lathe('rib', [(.030,-.006), (.040,-.004), (.040,.004), (.030,.006)], 8, (0,-.012,0), Y, line=False)
    for k, (x, z) in enumerate(T3):
        M = Matrix((( -z, 0, x, x*.055), (0, 1, 0, .075), (x, 0, z, z*.055), (0, 0, 0, 1))); p.frame = M
        for s in (-1, 1): p.plate('rib', [(-.060,-.020), (-.012,.012), (.006,.015), (.013,.004), (.008,-.013), (-.012,-.020)], .0042, s*.0190, .0010)
        p.plate('paper_black', [(-.078,-.020), (-.040,.004), (-.022,.026), (-.026,-.004), (-.030,-.022)], .0060, 0., .0012); p.frame = Matrix()
        a = 2*pi*k/3-pi/6; c, s = math.cos(a), math.sin(a); p.put([(c*.030,.074,s*.030), (c*.050-s*.013,.066,s*.050+c*.013), (c*.050+s*.013,.066,s*.050-c*.013), (c*.026,.138,s*.026), (c*.040,.060,s*.040)], [(0,1,3), (0,3,2), (1,4,3), (4,2,3)], 'paper_black', [[(0,0),(.03,0),(0,.06)]]*4)     # three thorns between the fingers
    for q in (0, 1, 2): a = q*pi/3+pi/6; p.box('glow_hush', (.026,.0025,.0030), (0,.0985,0), (0,a,0), 0, line=False)
    # finger bones: three-edged, a tendon rod below, the last one a sickle
    for n, L, r, hook in (('Finger0',.20,.022,0), ('Finger1',.17,.018,0), ('Finger2',.19,.015,1)):
        g = G(n); g.sm = .25; Q = []
        S = ((.05,.50,0), (.16,1.12,.003), (.34,1.0,.005), (.62,.82,.003), (.86,.66,0), (.95,.36,0)) if not hook else ((.05,.55,0), (.16,1.25,.004), (.38,1.12,.006), (.60,.90,.001), (.80,.58,-.011), (.93,.27,-.024), (1.,.03,-.035))
        for t, k, z in S: q = r*k; Q.append([Vector(v) for v in ((0,L*t,z+q*1.15), (q*.80,L*t,z+q*.10), (q*.30,L*t,z-q*.85), (-q*.30,L*t,z-q*.85), (-q*.80,L*t,z+q*.10))])
        g.grid('paper_black', Q); g.sm = .9
        for s in (-1, 1): g.pipe('glow_hush', [Q[i][1 if s > 0 else 4]+Vector((s*.0007,0,.0003)) for i in range(1, len(Q)-1-hook)], .0015, 3, 1, line=False)
        zz = -r*1.05; bar(g, 'rib', [(0,L*.03,zz*.4), (0,L*.14,zz*1.25), (0,L*.55,zz*1.15), (0,L*.80,zz*(.80 if not hook else 1.35))], .55, .0026, line=False)
        g.box('rib', (r*.70,.010,.008), (0,L*.15,zz*1.12), bevel=0, line=False); pin(g, r*.62, r*.80, 8)
        if not hook: fork(g, 'rib', L-.002, 0, r*.52, r*1.6, r*.66, .0034)
        g.plate('rib', [(L*.10,r*.9), (L*.20,r*1.45), (L*.34,r*1.25), (L*.46,r*1.05), (L*.30,r*.95)], .0036, 0., .0008)       # small crest over the knuckle
    h = G('FanHub')
    for s in (-1, 1):
        g = h; g.frame = Matrix.Translation((0,.02,0)) @ (Matrix() if s > 0 else Matrix.Rotation(pi, 4, 'Y'))
        g.sm = .3; g.lathe('paper_black', [(.052,.0215), (.062,.0260), (.050,.0345), (.026,.0395)], 9, tags=['crease','paper_black','paper_black']); g.sm = .9
        g.lathe('rib', [(.024,.0385), (.024,.0440), (.020,.0455)], 10, line=False); g.cyl('rib', .0125, .010, (0,0,.0480), n=6, bevel=.0016); g.lathe('glow_hush', [(.0245,.0398), (.0275,.0398), (.0275,.0406), (.0245,.0406)], 10, line=False, caps=False)
        for k in range(5): a = 2*pi*(k+.5)/5; g.screw('rib', (.0400*math.cos(a), .0400*math.sin(a), .0368), (math.cos(a)*.35, math.sin(a)*.35, 1), .0036, .0018, False, 6)
    h.frame = Matrix(); h.cyl('rib', .022, .044, (0,.02,0), n=10); fork(h, 'rib', .004, 0, .0360, .030, .020, .0050); h.cyl('glow_hush', .0236, .0030, (0,.02,0), n=12, line=False)
    # one blade: knapped black glass on a black rib, flat in XY, turning round Z at the origin
    b = G('Blade'); b.sm = .22; W = [(.045,.012,.012), (.13,.017,.015), (.26,.031,.024), (.39,.046,.032), (.50,.059,.039), (.60,.069,.046), (.68,.074,.050), (.76,.066,.045), (.83,.051,.036), (.90,.029,.020), (.955,.004,.003)]; R_ = random.Random(8); top = []; bot = []; E = [[], []]
    for i, (y, r, l) in enumerate(W):
        j = (.0045 if i % 2 else -.0030) if 1 < i < 10 else 0; r += j; l += j*.7; th = .0042*(1-.75*i/10); yy = y+R_.uniform(-.008, .008)*(1 < i < 10); m1 = r*(.50+.12*(i % 2)); m2 = l*(.52-.10*(i % 2))
        top.append([Vector(v) for v in ((r,yy,0), (m1,y+.012*(i % 2),th*.72), (0,y,th), (-m2,y-.010*(i % 2),th*.72), (-l,yy,0))]); bot.append([Vector((v.x, v.y, -v.z)) for v in top[-1]]); E[0].append(top[-1][0]); E[1].append(top[-1][4])
    b.grid('glass_black', [t+q[-2:0:-1] for t, q in zip(top, bot)])
    for e, s in ((E[0], 1),):       # the thin bright cutting edge
        k = 2 if s > 0 else 4; b.pipe('glow_hush' if s > 0 else 'glass_edge', e[k:]+([] if s < 0 else []), .0015 if s > 0 else .0008, 3, 1, line=False)
    b.sm = .9; b.pipe('rib', [(0,-.010,0), (0,.06,0), (0,.35,0), (0,.62,0), (0,.80,0)], [.0062,.0066,.0058,.0050,.0030], 4, 1, (0,0,1), line=False, sect=[(-.7,-1), (.7,-1), (1.,0), (.7,1), (-.7,1), (-1.,0)])
    for y, x in ((.33,.030), (.56,.046)):
        for s in (-1, 1): bar(b, 'rib', [(0,y-.10,.0040), (s*x*(1 if s > 0 else .7),y,.0036)], .9, .0014, line=False)
        b.box('rib', (.013,.012,.0125), (0,y-.10,0), bevel=0, line=False)
    return ['Seg0','Seg1','Seg2','Seg3','Palm','Finger0','Finger1','Finger2','FanHub','Blade']
TAGS = ['paper_black','crease','rib','rib_hi','glass_black','glass_edge']
def paint(names):
    a = Atlas('limbs', [(n, (i*3.,0,0)) for i, n in enumerate(names)], TAGS, 2048, margin=.0012, ao=.05, step=.0008); on = a.on; p = a.p[on]; t = a.t[on]; n = a.n[on]; N = len(p); is_ = lambda *k: np.isin(t, [TAGS.index(q) for q in k]); mx = lambda c, h, m: c+(rgb(h)-c)*np.asarray(m)[:, None]
    fi = a.fi[on]; r = np.random.default_rng(3); D = r.standard_normal((len(a.fc), 3)).astype(F); D /= np.linalg.norm(D, axis=1, keepdims=True); tone = r.random(len(a.fc)).astype(F); g = np.einsum('ij,ij->i', p-a.fc[fi], D[fi])/a.fr[fi]*.5+.5
    big = fbm(p, .09, 4, 1); mid = fbm(p, .020, 4, 2); fib = fbm(p*np.array([1,.12,1], F), .0040, 2, 3); fine = noise(p, .0016, 4); ed = a.edge[on]; ao = a.ao[on]; dirt = np.clip(1-ao, 0, 1); crack = np.exp(-((noise(p, .030, 9)+.25*noise(p, .009, 8)-.62)/.0055)**2)*sm(.5, .75, fbm(p, .08, 3, 12))
    wav = .5+.5*np.sin((g*2.2+big*1.6+tone[fi]*6)*pi*2); sheen = sm(.50, .92, g+(mid-.5)*.25)*(.35+.65*tone[fi]); wear = np.exp(-(ed/(.0005+.0020*mid**2))**2)*(.35+.65*sm(.35, .65, mid)); C = np.zeros((N, 3), F); H = np.zeros(N, F); Ro = np.full(N, .3, F)
    # paper under lacquer: near black, each fold with its own slow sheen, brown-red showing through old coats, creases rubbed to grey fibre
    m = is_('paper_black','crease'); c = np.broadcast_to(rgb('141620'), (N, 3)).copy(); c = mx(c, '0c0d15', big*.7); c = mx(c, '2c3657', sheen*.9); c = mx(c, '4a2f38', sm(.60, .85, fbm(p, .05, 4, 31))*.35); c = c*(1+.35*(fib-.5))[:, None]; c = mx(c, '6c789c', np.clip(wear*.75+is_('crease')*.3, 0, 1)); c = mx(c, '4a5fae', crack*.6); C[m] = c[m]; Ro[m] = (.16+.10*fib+.14*sm(.4, .8, mid)+.25*wear)[m]; H += (.00016*fib-.00035*crack-.0002*wear*fine)*m
    m = is_('rib','rib_hi'); c = np.broadcast_to(rgb('262a35'), (N, 3)).copy(); c = mx(c, '12141c', big*.7); c = mx(c, '4a3a34', sm(.55, .85, mid)*.45); c = mx(c, '7c8498', np.clip(wear*.8+is_('rib_hi')*.15, 0, 1)); C[m] = c[m]; Ro[m] = (.24+.16*fine+.12*mid)[m]; H += .00006*fine*m
    # glass: smoke inside, shell-shaped ripples where flakes came off, edge thin and pale
    m = is_('glass_black','glass_edge'); rip = .5+.5*np.sin(np.linalg.norm(p-a.fc[fi]-D[fi]*a.fr[fi][:, None]*1.1, axis=1)/.0042*2*pi*(.6+.4*tone[fi])); rm = sm(.45, .8, g)*sm(.4, .7, tone[fi]); c = np.broadcast_to(rgb('0b0d16'), (N, 3)).copy(); c = mx(c, '1c2440', wav*.45*big); c = mx(c, '3d4f8c', sm(.62, 1., g+(mid-.5)*.2)*(.3+.6*tone[fi])); c = mx(c, '6375b4', rip*rm*.22); c = mx(c, '05060a', sm(.55, .8, fbm(p, .07, 3, 44))*.6); c = mx(c, 'b8c4ec', np.clip(np.exp(-(ed/.0022)**2)*.75*(.4+.6*mid)+is_('glass_edge')*.8, 0, 1)); C[m] = c[m]; Ro[m] = (.08+.06*rip*rm+.10*sm(.6, .9, mid))[m]; H += .00022*rip*rm*m
    C = mx(C, '030408', sm(.25, .8, dirt)*.75); full = lambda v, z=0.: (lambda b: (b.__setitem__(on, v), b)[1])(np.full((a.N, a.N)+v.shape[1:], z, F)); a.write(full(C), full(H), full(Ro, .3), full(sm(.5, .95, dirt)*.5), .7)
RENAME = {k: 'limb_black' for k in TAGS}
def make():
    ns = limbs()
    for k in ns: normals(PARTS[k])
    paint(ns); finish([([(k, (0,0,0))], .09) for k in ns], rename=RENAME); c = {k: sum(gk.COUNT[k]) for k in ns}
    print('limbs:', {k: gk.COUNT[k] for k in ns}, 'whole set:', 2*sum(c['Seg%d' % i] for i in range(4))+c['Palm']+3*sum(c['Finger%d' % i] for i in range(3))+c['FanHub']+9*c['Blade'])

"""The Clockman: Noonday's standard gunman. Faces +Y, 1.88 m. A man in a heavy work coat with an old pressure gauge for a face.
Coat, sleeves and trousers are draped with Blender's cloth simulation over a mannequin and frozen; the fine folds that
the game mesh cannot hold are measured from the dense cloth and painted into its own picture set (make_textures_man.py)."""
import sys, os, math; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), 'lib')); sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit, bpy, bmesh, random, time
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from scipy.interpolate import PchipInterpolator, CubicSpline
from scipy.ndimage import gaussian_filter1d, gaussian_filter
T0 = time.time(); kit.reset(); pi = math.pi; rnd = random.Random(7)
B = {'hips': ((0,0,.98),(0,0,1.10),None), 'spine': ((0,0,1.10),(0,0,1.32),'hips'), 'chest': ((0,0,1.32),(0,0,1.56),'spine'), 'head': ((0,.01,1.60),(0,.01,1.86),'chest')}
for s, x in (('L',-1),('R',1)):
    B['arm'+s] = ((x*.25,0,1.50),(x*.33,0,1.21),'chest'); B['fore'+s] = ((x*.33,0,1.21),(x*.37,.03,.93),'arm'+s); B['hand'+s] = ((x*.37,.03,.93),(x*.38,.04,.80),'fore'+s)
    B['thigh'+s] = ((x*.12,0,.96),(x*.13,.015,.52),'hips'); B['shin'+s] = ((x*.13,.015,.52),(x*.135,-.02,.10),'thigh'+s); B['foot'+s] = ((x*.135,-.02,.10),(x*.14,.14,.03),'shin'+s)
sm = lambda a, b, x: max(0, min(1, (x-a)/(b-a)))
sm3 = lambda a, b, x: (lambda t: t*t*(3-2*t))(sm(a, b, x))
TILE = 2.0   # the cloth picture covers 2 x 2 m of cloth

# ------------------------------------------------------------------ cloth: rings -> grid -> simulation
def rings(keys, step, n):
    """keys: (z, cx, cy, rx, ry). Even rows along the outline of the garment. Returns rows (m, n+1, 3) and row heights."""
    K = np.array(keys, float); L = np.r_[0, np.cumsum(np.hypot(np.diff(K[:,0]), .5*np.diff(K[:,3])+.5*np.diff(K[:,4])))]
    m = int(round(L[-1]/step/2))*2+1; f = PchipInterpolator(L, K)(np.linspace(0, L[-1], m)); return f, L[-1]
def tube(f, n, sq=1.0):
    a = np.linspace(0, 2*pi, n+1); se = lambda c: np.sign(c)*np.abs(c)**sq
    return np.stack([f[:,1:2]+f[:,3:4]*se(np.sin(a))[None], f[:,2:3]+f[:,4:5]*se(np.cos(a))[None], np.repeat(f[:,0:1], n+1, 1)], -1)
def along(P, r, m, n, cap=0):
    """Tube round a bent path of points; r: radii per point. Angle 0 = front (+Y)."""
    P = np.array(P, float); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; t = np.linspace(0, L[-1], m)
    C = PchipInterpolator(L, P)(t); R = PchipInterpolator(L, np.array(r, float))(t); D = np.gradient(gaussian_filter1d(C, 3, axis=0, mode='nearest'), axis=0); D /= np.linalg.norm(D, axis=1)[:,None]
    a = np.linspace(0, 2*pi, n+1); F = np.array([0,1,0])-D*D[:,1:2]; F /= np.linalg.norm(F, axis=1)[:,None]; S = np.cross(F, D); S *= np.sign(S[:,:1]+1e-9)
    return C[:,None]+R[:,None,None]*(S[:,None]*np.sin(a)[None,:,None]+F[:,None]*np.cos(a)[None,:,None]), L[-1]
def indexer(m, n, cut=0):
    """Closed tube, but the first `cut` rows are open at the front."""
    I = np.arange(m*(n+1)).reshape(m, n+1); I[cut:, n] = I[cut:, 0]; return I
def mesh_ob(name, V, F):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in V], [], [tuple(map(int, f)) for f in F]); me.update(); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o
def grid_faces(I): return np.stack([I[:-1,:-1], I[:-1,1:], I[1:,1:], I[1:,:-1]], -1).reshape(-1, 4)
def drape(name, P, I, pin, long, wide, stiff=2.0, seed=1, amp=.004, bodies=(), frames=34, mass=.35, gravity=1.0, tight=18, grain=(3.0,3.0), skew=0.0):
    m, n1 = I.shape; r = np.random.default_rng(seed); N = gaussian_filter(r.standard_normal((m, n1)), grain, mode=('nearest','wrap')); N /= np.abs(N).max(); N = np.stack([np.roll(N[j], int(j*skew)) for j in range(m)])
    Q = P.copy(); d = P-P.mean(1, keepdims=True); d[...,2] = 0; d /= np.linalg.norm(d, axis=-1, keepdims=True)+1e-9; Q += d*(N*amp*(1-pin))[...,None]
    V = Q.reshape(-1, 3); used = np.unique(I); remap = np.zeros(V.shape[0], int); remap[used] = np.arange(len(used))
    o = mesh_ob(name, V[used], remap[grid_faces(I)]); g = o.vertex_groups.new(name='pin'); w = pin.reshape(-1)[used]
    for k in np.unique(w):
        if k > 0: g.add([int(i) for i in np.nonzero(w == k)[0]], float(k), 'REPLACE')
    C = P.mean(1, keepdims=True); R = (C[:1]+(C-C[:1])*(1+long)+(P-C)*np.array([1+wide, 1+wide, 1+long])).reshape(-1, 3)[used]   # the cut of the cloth: longer and wider than the man
    o.shape_key_add(name='Basis'); k = o.shape_key_add(name='cut'); k.data.foreach_set('co', R.reshape(-1).astype('f4')); k.value = 0
    q = o.modifiers.new('cloth', 'CLOTH'); q.settings.rest_shape_key = k; s = q.settings; s.vertex_group_mass = 'pin'; s.quality = 5; s.mass = mass; s.effector_weights.gravity = gravity
    s.tension_stiffness = s.compression_stiffness = tight; s.shear_stiffness = 8; s.bending_stiffness = stiff; s.tension_damping = s.compression_damping = 10 if tight < 50 else 2; s.bending_damping = 1.0 if tight < 50 else .2; s.air_damping = 2.5 if tight < 50 else 1.0
    q.collision_settings.distance_min = .004; q.collision_settings.collision_quality = 1; q.point_cache.frame_end = frames+2
    c = bpy.data.collections.new('col_'+name); [c.objects.link(bpy.data.objects[b]) for b in bodies]; q.collision_settings.collection = c
    def read():
        me = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).data; c = np.empty(len(me.vertices)*3, 'f4'); me.vertices.foreach_get('co', c); return c.reshape(-1, 3).astype(float)[remap][I]
    return o, read
def body(name, P):
    m, n1 = P.shape[:2]; I = np.arange(m*n1).reshape(m, n1); I[:, -1] = I[:, 0]; F = [tuple(map(int, f)) for f in grid_faces(I)]+[tuple(int(i) for i in I[0,:-1][::-1]), tuple(int(i) for i in I[-1,:-1])]
    o = mesh_ob(name, P.reshape(-1, 3), F); bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free()
    o.modifiers.new('c', 'COLLISION'); o.collision.thickness_outer = .004; o.collision.cloth_friction = 12; return o

BANDS = []
NC, NS, NT = 112, 44, 44
COAT = [(.455,0,-.012,.268,.222),(.70,0,-.008,.236,.190),(.92,0,-.004,.205,.160),(1.03,0,0,.180,.136),(1.09,0,0,.180,.137),(1.20,0,.004,.206,.156),(1.33,0,.006,.232,.168),(1.42,0,.0,.250,.162),(1.470,0,-.004,.252,.146),(1.505,0,-.008,.232,.122),(1.540,0,-.010,.176,.106),(1.580,0,-.010,.106,.094),(1.605,0,-.008,.088,.088)]
def coat():
    f, L = rings(COAT, .0105, NC); P = tube(f, NC, .86); z = f[:,0]; cut = int(np.argmax(z > 1.03)); I = indexer(len(z), NC, cut)
    # the front edges start a little apart
    a = np.linspace(0, 1, NC+1); op = np.clip((1.03-z)/.5, 0, 1)[:,None]; P[...,0] += op*.022*np.where(a < .5, np.clip(1-a*9, 0, 1), -np.clip(1-(1-a)*9, 0, 1))
    pin = np.zeros((len(z), NC+1)); pin[(z > 1.032) & (z < 1.088)] = 1; pin[-3:] = 1; up = z > 1.03; pin[np.ix_(up, [0,1,NC-1,NC])] = 1
    return P, I, pin, z, L, cut
def sleeve(x):
    P, L = along([(.214,0,1.503),(.220,0,1.500),(.235,0,1.472),(.255,0,1.42),(.285,0,1.345),(.326,0,1.215),(.350,.012,1.08),(.366,.025,.975),(.369,.028,.945)], [.004,.040,.064,.071,.070,.066,.065,.060,.058], 62+1, NS)
    P = P*np.array([x,1,1]); P = P if x > 0 else P[:, ::-1]; I = indexer(P.shape[0], NS); pin = np.zeros(P.shape[:2]); pin[:9] = 1; pin[-4:] = 1; return P, I, pin, L
def trouser(x):
    P, L = along([(.112,0,.90),(.116,.003,.80),(.124,.012,.62),(.130,.016,.52),(.133,0,.40),(.135,-.012,.31),(.135,-.012,.285)], [.066,.066,.068,.071,.080,.074,.064], 60+1, NT)
    P = P*np.array([x,1,1]); P = P if x > 0 else P[:, ::-1]; I = indexer(P.shape[0], NT); pin = np.zeros(P.shape[:2]); pin[:3] = 1; pin[-3:] = 1; return P, I, pin, L
def simulate():
    shrink = lambda k, d: [(z, a, b, max(.03, rx-d), max(.03, ry-d)) for z, a, b, rx, ry in k]
    body('b_torso', tube(rings(shrink(COAT[2:], .024), .03, 40)[0], 40, .86))
    for x in (-1, 1):
        body(f'b_arm{x}', along([(x*.232,0,1.50),(x*.240,0,1.475),(x*.285,0,1.35),(x*.33,0,1.21),(x*.352,.014,1.07),(x*.37,.03,.92)], [.03,.044,.050,.043,.046,.036], 24, 20)[0])
        body(f'b_hip{x}', along([(x*.105,0,1.02),(x*.115,.003,.80),(x*.124,.012,.62),(x*.13,.016,.52),(x*.133,-.004,.38)], [.088,.092,.090,.086,.080], 24, 20)[0])     # legs with their trousers on: what the coat falls over
        body(f'b_leg{x}', along([(x*.105,0,1.02),(x*.115,.003,.80),(x*.124,.012,.62),(x*.13,.016,.52),(x*.133,-.004,.38),(x*.135,-.015,.25)], [.062,.060,.058,.056,.060,.050], 24, 20)[0])
    out = {}; jobs = []
    P, I, pin, z, L, cut = coat(); jobs.append(('coat', P, I, *drape('coat', P, I, pin, .07, .06, 6.0, seed=3, amp=.007, bodies=('b_torso','b_hip-1','b_hip1'))))
    for s, x in (('L',-1),('R',1)):
        P, I, pin, L2 = sleeve(x); jobs.append(('sleeve'+s, P, I, *drape('sleeve'+s, P, I, pin, .38, .03, .25, seed=5+x, amp=.016, tight=80, skew=.35*x, grain=(1.7,4.0), mass=.2, bodies=(f'b_arm{x}',))))
        P, I, pin, L3 = trouser(x); jobs.append(('trouser'+s, P, I, *drape('trouser'+s, P, I, pin, .28, .05, .4, seed=9+x, amp=.014, tight=80, skew=.3*x, grain=(2.0,4.0), mass=.2, bodies=(f'b_leg{x}',))))
    for f in range(1, 35): bpy.context.scene.frame_set(f)
    for n, P, I, o, read in jobs: out[n] = read(); out[n+'0'] = P; out[n+'I'] = I
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    print('cloth done', round(time.time()-T0, 1), {k: v.shape for k, v in out.items() if k[-1] not in '0I'}); return out

# ------------------------------------------------------------------ mesh collector: kit.Part plus own UVs and a choice of which pieces get an ink line
class Man(kit.Part):
    def __init__(s, name):
        super().__init__(name); s.uv = s.bm.loops.layers.uv.new('UVMap'); s.own = s.bm.faces.layers.int.new('own'); s.inkl = s.bm.faces.layers.int.new('ink'); s.layer = s.bm.verts.layers.int['piece']; s.ink = True; s.uvf = None; s.tags = []
    def put(s, V, F, m, uv=None, ink=None, smooth=True):
        """V: points; F: faces; m: name or list per face; uv: list per face corner."""
        s.pieces.append(s.bone); s.tags.append((m if isinstance(m, str) else m[0])+'/'+('ink' if (s.ink if ink is None else ink) else '-')); bi = len(s.pieces)-1; vs = [s.bm.verts.new(s.frame @ Vector(v)) for v in V]
        for v in vs: v[s.layer] = bi
        for k, f in enumerate(F):
            if len(set(f)) < len(f):
                o = [i for i in range(len(f)) if f[i] != f[i-1]]
                if len(o) < 3: continue
                f = [f[i] for i in o]; uv = uv and {**(uv if isinstance(uv, dict) else dict(enumerate(uv))), k: [uv[k][i] for i in o]}
            try: nf = s.bm.faces.new([vs[i] for i in f])
            except ValueError: continue
            nf.material_index = s._mi(m if isinstance(m, str) else m[k]); nf[s.inkl] = int(s.ink if ink is None else ink)
            if uv is not None:
                nf[s.own] = 1
                for l, q in zip(nf.loops, uv[k]): l[s.uv].uv = q
    def _add(s, bm, m, M=None, bevel=0.0, seg=1, fix=True):
        if bevel:
            es = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > 0.5]; bmesh.ops.bevel(bm, geom=es, offset=bevel, segments=seg, affect='EDGES', clamp_overlap=True)
        if fix: bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if M: bm.transform(M)
        bm.verts.index_update(); V = [v.co.copy() for v in bm.verts]; F = [[v.index for v in f.verts] for f in bm.faces]; s.put(V, F, m, [[s.uvf(V[i]) for i in f] for f in F] if s.uvf else None); bm.free()
    def grid(s, m, P, I=None, uv=None, ink=None, flip=False, d=None):
        """P: rows x cols x 3; m: name or function(row, col) -> name (None = hole)."""
        P = np.asarray(P, float); r, c = P.shape[:2]; I = np.arange(r*c).reshape(r, c) if I is None else I; u = np.unique(I); mp = np.zeros(r*c, int); mp[u] = np.arange(len(u)); F, M, U = [], [], []
        if uv is None:
            a = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=1), axis=-1).mean(0))]; b = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=-1).mean(1))]; uv = lambda j, i: (a[i], b[j])
        for j in range(r-1):
            for i in range(c-1):
                n = m if isinstance(m, str) else m(j, i)
                if n is None: continue
                q = [(j,i),(j,i+1),(j+1,i+1),(j+1,i)]; q = q[::-1] if flip else q; F.append([int(mp[I[x]]) for x in q]); M.append(n); U.append([uv(*x) for x in q])
        if d is not None:      # d: direction looking at the surface, or 'axis' = seen from around the upright axis of the piece
            Q = P.reshape(-1, 3)[u]; t = 0
            for f in F:
                a = np.cross(Q[f[1]]-Q[f[0]], Q[f[2]]-Q[f[0]])+np.cross(Q[f[2]]-Q[f[0]], Q[f[3]]-Q[f[0]]); t += a.dot(d if not isinstance(d, str) else (P.reshape(-1, 3).mean(0)-Q[f].mean(0))*np.array([1,1,0]))
            if t > 0: F = [f[::-1] for f in F]; U = [q[::-1] for q in U]
        s.put(P.reshape(-1, 3)[u], F, M, U, ink)
    def box(s, m, size, at=(0,0,0), rot=(0,0,0), bevel=0.01, taper=1.0, seg=1): super().box(m, size, at, rot, 0 if not s.ink and min(size) < .0085 else bevel, taper, 1 if not s.ink else seg)
    def cyl(s, m, r, h, at=(0,0,0), rot=(0,0,0), n=12, r2=None, bevel=0.0): super().cyl(m, r, h, at, rot, min(n, 6) if not s.ink and r < .009 else n, r2, 0 if not s.ink else bevel)
    def sweep(s, m, pts, r, n=7, k=None, flat=1.0, up=(0,1,0), caps=True, ink=None):
        """Smooth tube through points. r: number or list of radii; k: rings; flat: thickness against width (width lies along `up`)."""
        P = np.array(pts, float); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; k = k or len(P); t = np.linspace(0, L[-1], k)
        C = CubicSpline(L, P)(t) if len(P) > 2 else P[0]+(P[1]-P[0])*(t/L[-1])[:,None]; R = np.full(k, r) if np.isscalar(r) else np.interp(t, np.linspace(0, L[-1], len(r)), r); fl = np.full(k, flat) if np.isscalar(flat) else np.interp(t, np.linspace(0, L[-1], len(flat)), flat)
        D = np.gradient(C, axis=0); D /= np.linalg.norm(D, axis=1)[:,None]; u = np.array(up, float); u = np.array([1.,0,0]) if abs(D[0].dot(u)) > .9 else u; V = []
        for i in range(k):
            u = u-D[i]*D[i].dot(u); u /= np.linalg.norm(u); w = np.cross(D[i], u)
            V += [C[i]+R[i]*(u*math.cos(2*pi*(j+.5)/n)+w*fl[i]*math.sin(2*pi*(j+.5)/n)) for j in range(n)]
        F = [[i*n+j, i*n+(j+1)%n, (i+1)*n+(j+1)%n, (i+1)*n+j] for i in range(k-1) for j in range(n)]
        if caps: F += [list(range(n))[::-1], [(k-1)*n+j for j in range(n)]]
        a = 2*pi*float(np.mean(R))/n; uvs = [[(j*a, t[i]), ((j+1)*a, t[i]), ((j+1)*a, t[i+1]), (j*a, t[i+1])] for i in range(k-1) for j in range(n)]
        if caps: uvs += [[(V[q][0], V[q][2]) for q in f] for f in F[-2:]]
        s.put(V, F, m, uvs, ink)
    def finish(s, arm):
        obs = []
        for shell in (False, True):
            bm = s.bm.copy(); ink = bm.faces.layers.int['ink']; own = bm.faces.layers.int['own']; lay = bm.verts.layers.int['piece']; uv = bm.loops.layers.uv['UVMap']
            if shell:
                bmesh.ops.delete(bm, geom=[f for f in bm.faces if not f[ink] or s.mats[f.material_index].startswith('glow')], context='FACES'); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
            else: bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[ink] == 2], context='FACES')
            bm.verts.ensure_lookup_table(); bm.verts.index_update(); groups = [v[lay] for v in bm.verts]
            for f in bm.faces:
                f.smooth = True
                if shell: f.material_index = 0
                elif not f[own]:
                    n = f.normal; ax = max(range(3), key=lambda i: abs(n[i]))
                    for l in f.loops: c = l.vert.co; l[uv].uv = (c.y, c.z) if ax == 0 else ((c.x, c.z) if ax == 1 else (c.x, c.y))
            if not shell:
                for e in bm.edges: e.smooth = len(e.link_faces) == 2 and (e.calc_face_angle(0) < .62 or bool(e.link_faces[0][own] and e.link_faces[1][own] and e.calc_face_angle(0) < 1.6))
            me = bpy.data.meshes.new(s.name+('_line' if shell else '')); bm.to_mesh(me); bm.free()
            for m in (['outline'] if shell else s.mats): me.materials.append(kit.mat(m))
            ob = bpy.data.objects.new(me.name, me); bpy.context.scene.collection.objects.link(ob); vg = {}
            for i, k in enumerate(groups):
                b = s.pieces[k]; ws = b(me.vertices[i].co) if callable(b) else {b: 1.0}
                for n, w in ws.items():
                    if w < .004: continue
                    if n not in vg: vg[n] = ob.vertex_groups.new(name=n)
                    vg[n].add([i], w, 'REPLACE')
            ob.parent = arm; ob.modifiers.new('arm', 'ARMATURE').object = arm; obs.append(ob); print(me.name, sum(len(q.vertices)-2 for q in me.polygons), 'triangles')
            if os.environ.get('MAN_COUNT') and not shell:
                import collections; C = collections.Counter(); own = [groups[q.vertices[0]] for q in me.polygons]
                for q, k in zip(me.polygons, own): C[s.tags[k]] += len(q.vertices)-2
                print(C.most_common())
        kit.ALL.append(obs[0]); s.bm.free(); return obs

# ------------------------------------------------------------------ which bone moves what
def torso(c):
    k = sm3(1.02,1.18,c.z); q = sm3(1.24,1.42,c.z); a = sm3(.165,.27,abs(c.x))*sm3(1.36,1.46,c.z)*.45; s = 'L' if c.x < 0 else 'R'
    return {'hips': 1-k, 'spine': k*(1-q), 'chest': k*q*(1-a), 'arm'+s: k*q*a}
def skirt(c):
    k = sm(1.03,.74,c.z)*.93; r = sm3(-.085,.085,c.x); return {'hips': 1-k, 'thighL': k*(1-r), 'thighR': k*r}
def coat_w(c): return torso(c) if c.z > 1.03 else skirt(c)
def two(a, b, z, w=.05): return lambda c: (lambda k: {a: k, b: 1-k})(sm3(z-w, z+w, c.z))
def sleeve_w(s):
    def f(c): t = sm3(1.525,1.445,c.z)*.75+.25; e = sm3(1.275,1.145,c.z); return {'chest': 1-t, 'arm'+s: t*(1-e), 'fore'+s: t*e}
    return f
def trouser_w(s): return lambda c: (lambda e, h: {'hips': h, 'thigh'+s: (1-h)*(1-e), 'shin'+s: (1-h)*e})(sm3(.60,.45,c.z), sm3(.80,.96,c.z)*.6)

# ------------------------------------------------------------------ cloth onto the game mesh and into the picture
def garments(p, S, paint=True):
    P0 = S['coat0']; z = P0[:,0,2]; ev = lambda h: int(round(np.argmin(np.abs(z-h))/2))*2; nr, nc = P0.shape[0], NC; cut = int(np.argmax(z > 1.03)); jobs = []
    hem, wst, chs, yk = ev(.505), ev(1.165), ev(1.350), ev(1.462); top = nr-9
    bands = [(r+2*k, r+2*k+2, 0, nc, ('hivis','reflect','hivis')[k]) for r in (hem, wst, chs) for k in range(3)]
    BANDS[:] = [(float(z[a]), float(z[b]), k) for a, b, _, _, k in bands]
    brace = [(chs+6, top, c, c+4, 'hivis') for c in (8, 100, 44, 64)]
    def coat_m(j, i):
        for r0, r1, c0, c1, k in bands+brace:
            if r0 <= j < r1 and c0 <= i < c1: return k
        return 'coat_yoke' if j >= yk else 'coat'
    def lowres(P, I, rs, cs, at, size, mf, bone, name, ink=0):        # ink 2: a coarser copy that only draws the ink line
        L = P[np.ix_(rs, cs)]; J = I[np.ix_(rs, cs)]; _, J2 = np.unique(J, return_inverse=True); J2 = J2.reshape(J.shape); full = np.zeros((J2.max()+1, 3)); full[J2] = L
        r, c = len(rs), len(cs); F, M, U = [], [], []; mr, mc = P.shape[0]-1, P.shape[1]-1
        uv = lambda j, i: (at[0]+cs[i]/mc*size[0], 1+at[1]+rs[j]/mr*size[1])
        for j in range(r-1):
            for i in range(c-1):
                q = [(j,i),(j+1,i),(j+1,i+1),(j,i+1)]; F.append([int(J2[x]) for x in q]); M.append(mf(rs[j], cs[i])); U.append([uv(*x) for x in q])
        # outward?
        a, b, d = (Vector(full[F[len(F)//2][k]]) for k in (0,1,2)); ctr = Vector(L[r//2].mean(0)); n = (b-a).cross(d-a)
        if n.dot(a-ctr) < 0: F = [f[::-1] for f in F]; U = [u[::-1] for u in U]
        p.bone = bone; p.put(full, F, M, U, ink); return L
    P, I = S['coat'].copy(), S['coatI']; P[cut:, -1] = P[cut:, 0]
    rs = [r for r in range(0, nr, 2) if r <= hem+6 or r >= cut-2 or (r-hem-6) % 4 == 0]; cs = list(range(0, nc+1, 2)); arc = 1.255
    L = lowres(P, I, rs, cs, (0,0), (1.30, arc), coat_m, coat_w, 'coat'); lowres(P, I, sorted({*range(0, nr, 5), nr-1, cut}), list(range(0, nc+1, 4)), (0,0), (1.30, arc), coat_m, coat_w, 'coat', 2)
    seams = [('c', 28, 0, nr), ('c', 84, 0, nr), ('c', 56, 0, ev(.80)-6), ('c', 56, ev(.80)+6, wst), ('c', 56, yk, nr), ('r', 4, 0, nc), ('r', yk, 0, nc)]
    jobs.append(dict(name='coat', P=P, low=L, rows=rs, cols=cs, at=(0,0), size=(1.30, arc), regions=[(yk, nr, 0, nc, 'yoke')]+bands+brace, seams=seams, text=('NOONDAY', ev(.80), 56, .062), mud=lambda t: np.clip(1-t/.30, 0, 1)*.85))
    # lining and hem edge of the open skirt
    nrm = lambda Q: (lambda n: n/(np.linalg.norm(n, axis=-1, keepdims=True)+1e-9))(np.cross(np.gradient(gaussian_filter(Q, (2,2,0), mode='nearest'), axis=1), np.gradient(gaussian_filter(Q, (2,2,0), mode='nearest'), axis=0)))
    N = nrm(P); N *= np.sign((N*(P-P.mean(1, keepdims=True))).sum(-1).mean()); rl = [0, 12, 28, cut-2]; IN = (P-N*.009)[np.ix_(rl, cs)]; p.ink = False
    p.grid('coat_in', IN, flip=True); p.grid('coat_edge', np.stack([IN[0], P[0, cs]])[::-1], flip=True); re = [r for r in rs if r < cut]
    for c in (0, nc): p.grid('coat_edge', np.stack([(P-N*.009)[re, c], P[re, c]]), flip=c != 0)
    p.ink = True
    for k, (s, x) in enumerate((('L',-1),('R',1))):
        Q = S['sleeve'+s].copy(); M0 = gaussian_filter(Q, (4, 6, 0), mode=('nearest','wrap','nearest')); w = np.clip((np.arange(len(Q))-8)/6, 0, 1)*np.clip((len(Q)-5-np.arange(len(Q)))/4, 0, 1); Q = Q+(Q-M0)*(.55*w)[:,None,None]; Q[:, -1] = Q[:, 0]
        b0 = 22; f0 = 46; reg = [(b0,b0+2,0,NS,'hivis'),(b0+2,b0+4,0,NS,'reflect'),(b0+4,b0+6,0,NS,'hivis'),(f0,f0+2,0,NS,'hivis'),(f0+2,f0+4,0,NS,'reflect'),(58,62,0,NS,'cuff')]
        rs2 = list(range(0, 63, 2)); cs2 = list(range(0, NS+1, 2)); mf = lambda j, i: next((q[4] for q in reg if q[0] <= j < q[1]), 'coat').replace('cuff', 'coat_yoke'); at = (1.34, .70*k)
        L = lowres(Q, S['sleeve%sI' % s], rs2, cs2, at, (.44, .66), mf, sleeve_w(s), 'sleeve'); lowres(Q, S['sleeve%sI' % s], list(range(0, 60, 4))+[62], list(range(0, NS+1, 4)), at, (.44, .66), mf, sleeve_w(s), 'sleeve', 2); jobs.append(dict(name='sleeve'+s, P=Q, low=L, rows=rs2, cols=cs2, at=at, size=(.44, .66), regions=reg, seams=[('c', NS//2+(6 if x > 0 else -6), 0, 63), ('r', 6, 0, NS)], mud=lambda t: np.clip((t-.6)/.4, 0, 1)*.45))
        Q = S['trouser'+s].copy(); M0 = gaussian_filter(Q, (5, 6, 0), mode=('nearest','wrap','nearest')); w = np.clip((np.arange(len(Q))-4)/6, 0, 1)*np.clip((len(Q)-3-np.arange(len(Q)))/4, 0, 1); Q = Q+(Q-M0)*(.6*w*np.clip((np.arange(len(Q))-24)/10, 0, 1))[:,None,None]; Q[:, -1] = Q[:, 0]
        rs3 = [0,8,16,22,28]+list(range(32, 61, 2)); reg = [(48,50,0,NT,'reflect')]; mf = lambda j, i: 'reflect' if 48 <= j < 50 else 'trousers'; at = (.58*k, 1.31)
        L = lowres(Q, S['trouser%sI' % s], rs3, cs2, at, (.54, .62), mf, trouser_w(s), 'trouser'); lowres(Q, S['trouser%sI' % s], [0,12,24,30,36,40,44,48,52,56,60], list(range(0, NT+1, 4)), at, (.54, .62), mf, trouser_w(s), 'trouser', 2); jobs.append(dict(name='trouser'+s, P=Q, low=L, rows=rs3, cols=cs2, at=at, size=(.54, .62), regions=reg, seams=[('c', 11, 0, 61), ('c', 33, 0, 61)], mud=lambda t: np.clip((t-.35)/.5, 0, 1)*1.05))
    # the game mesh runs v upward in dense rows; hi and low must agree on "outside"
    for J in jobs:
        n = np.cross(np.gradient(J['P'], axis=1), np.gradient(J['P'], axis=0)); 
        if (n*(J['P']-J['P'].mean(1, keepdims=True))).sum(-1).mean() < 0: J['inside'] = True
    if paint:
        import make_textures_man as T; T.paint_coat(jobs, TILE)
    return P, I

# ------------------------------------------------------------------ things that lie on the cloth
class Skin:
    def __init__(s, P, I): s.t = BVHTree.FromPolygons([tuple(v) for v in P.reshape(-1, 3)], [tuple(map(int, f)) for f in grid_faces(I)])
    def hit(s, o, d): h = s.t.ray_cast(Vector(o), Vector(d).normalized(), .6); return (np.array(h[0]) if h[0] is not None else None)
    def lay(s, O, D, lift, soft=1.0):
        """Drop a net of points O along directions D on the cloth, tauten it, lift it. A net bridges narrow folds as leather would."""
        O = np.asarray(O, float); D = np.broadcast_to(np.asarray(D, float), O.shape); D = D/np.linalg.norm(D, axis=-1, keepdims=True); H = np.array([[(lambda h: h if h is not None else o+d*.1)(s.hit(o, d)) for o, d in zip(a, b)] for a, b in zip(O, D)])
        t = ((H-O)*D).sum(-1); q = gaussian_filter(t, soft, mode='nearest'); t = q-gaussian_filter(np.maximum(0, q-t), soft*.7, mode='nearest')*1.2; return O+D*(t-lift)[...,None]
def ribbon(p, skin, m, path, w, th=.004, k=None, side=None, soft=1.3, out=None, hop=0.0):
    """Strap over the cloth. path: points outside the body; side: across direction; out: direction toward the body (default: to the axis)."""
    A = np.array(path, float); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(A, axis=0), axis=1))]; k = k or max(4, int(L[-1]/.028)); C = PchipInterpolator(L, A)(np.linspace(0, L[-1], k)); T = np.gradient(C, axis=0); T /= np.linalg.norm(T, axis=1)[:,None]
    D = (np.array([0,0,1])*C[:,2:]-C*np.array([1,1,0])*1.0-np.array([0,0,1])*C[:,2:]) if out is None else np.broadcast_to(np.array(out, float), C.shape).copy(); D /= np.linalg.norm(D, axis=1)[:,None]; S = np.cross(T, D); S /= np.linalg.norm(S, axis=1)[:,None]
    O = np.stack([C+S*q for q in (-w/2, -w/2, 0, w/2, w/2)], 1); G = skin.lay(O[:,1:4], np.repeat(D[:,None], 3, 1), th, soft); G = G-np.repeat(D[:,None], 3, 1)*(gaussian_filter1d(((np.abs(C[:,0]) < .075) & (C[:,1] > .1)).astype(float), 1.2, mode='nearest')*hop)[:,None,None]; B0 = G+np.repeat(D[:,None], 3, 1)*(th+.006); G = np.concatenate([B0[:,:1], G, B0[:,2:]], 1)
    p.grid(m, G, d=D.mean(0))
    return G, D
def patch(p, skin, m, O, d, th, edge=.006, **q):
    """Pocket, flap, badge: a net laid on the cloth whose rim turns down to it."""
    G = skin.lay(O, d, th, 1.2); r, c = G.shape[:2]; E = np.pad(G, ((1,1),(1,1),(0,0)), mode='edge'); D = np.pad(np.broadcast_to(np.asarray(d, float)/np.linalg.norm(d), G.shape), ((1,1),(1,1),(0,0)), mode='edge'); rim = np.ones(E.shape[:2]); rim[1:-1,1:-1] = 0; E = E+D*(rim*(th+edge))[...,None]
    p.grid(m, E, d=np.asarray(d, float), **q)
    return G

def kit_on_coat(p, sk, S, P, I):
    # storm flap down the front, with the bands running across it
    xs = [-.040,-.022,.022,.040]; p.bone = coat_w; ZR = tube(rings(COAT, .0105, NC)[0], 4)[:,0,2]; arc = lambda z: float(np.interp(z, ZR, np.linspace(0, 1.255, len(ZR))))      # same height in the picture: the tapes run on
    bz = lambda z: next((k for a, b, k in BANDS if a <= z < b), 'coat_plain'); zs = np.array(sorted({*np.round(np.linspace(1.085, 1.560, 12), 3), *[q for a, b, _ in BANDS if a > 1.05 for q in (a, b)]})); O = np.array([[(x+.006, .30, z) for x in xs] for z in zs]); G = sk.lay(O, (0,-1,0), .008, 1.0); G[:, [0,-1], 1] -= .010
    p.grid(lambda j, i: bz((zs[j]+zs[j+1])/2), G, uv=lambda j, i: (.23+xs[i], 1+arc(zs[j])), d=np.array([0,-1.,0]))
    for z in (1.135, 1.265, 1.330, 1.445, 1.515):       # spring clasps
        q = sk.hit((.006, .3, z), (0,-1,0)); y = q[1]+.011; p.ink = False
        p.box('buckle', (.058,.006,.016), (.004,y,z), bevel=.002); p.box('buckle', (.013,.012,.024), (.020,y+.003,z), bevel=.003); p.sweep('buckle', [(-.012,y+.004,z-.012),(-.028,y+.006,z-.010),(-.028,y+.006,z+.010),(-.012,y+.004,z+.012)], .0022, 4); p.ink = True
    # shoulder guards: a thick patch over the seam where the sleeve is set in
    for x, sl in ((-1, S['sleeveL']), (1, S['sleeveR'])):
        A = P.reshape(-1, 3); fs = np.concatenate([grid_faces(I), grid_faces(S['sleeve%sI' % ('L' if x < 0 else 'R')])+len(A)]); both = Skin.__new__(Skin); both.t = BVHTree.FromPolygons([tuple(v) for v in np.concatenate([A, sl.reshape(-1, 3)])], [tuple(map(int, f)) for f in fs])
        p.bone = lambda c, x=x: (lambda k: {'chest': 1-k, 'arm'+('L' if x < 0 else 'R'): k})(sm3(.165,.285,abs(c.x))*.95)
        O = []; D = []
        for t in np.linspace(-.42, 1.28, 9):
            w = .078-.020*abs((t-.4)/.9)**3; o = [(x*(.185+.4*math.sin(t)), v*w*1.25-.004, 1.405+.4*math.cos(t)) for v in np.linspace(-1, 1, 6)]; O.append(o); D.append([(x*.185-q[0], -q[1]*.62, 1.405-q[2]) for q in o])
        D = np.array(D); D /= np.linalg.norm(D, axis=-1, keepdims=True); G = both.lay(np.array(O), D, .007, 1.3); E = np.pad(G, ((1,1),(1,1),(0,0)), mode='edge'); DE = np.pad(D, ((1,1),(1,1),(0,0)), mode='edge'); rim = np.ones(E.shape[:2]); rim[1:-1,1:-1] = 0; E = E+DE*(rim*.013)[...,None]; p.grid('coat_yoke', E, d='axis', uv=lambda j, i: (.40+i*.024, 1+1.150+j*.0045))
        p.ink = False
        for q in (G[1,1], G[1,4], G[7,1], G[7,4]): p.cyl('buckle', .0055, .006, tuple(q), (0,0,0), 6)
        p.ink = True
    p.bone = coat_w
    # carrying strap: left shoulder to right hip, front and back
    front = [(-.108,.02,1.70),(-.100,.16,1.60),(-.070,.30,1.45),(.02,.32,1.30),(.115,.28,1.16),(.165,.22,1.08)]; G, D = ribbon(p, sk, 'leather', front, .036, .007, 22, soft=1.6, hop=.013)
    back = [(-.108,.02,1.70),(-.105,-.14,1.60),(-.085,-.30,1.46),(.0,-.32,1.31),(.10,-.28,1.17),(.155,-.22,1.08)]; ribbon(p, sk, 'leather', back, .036, .007, 22, soft=1.6)
    def plate(G, i, kind):
        c = Vector((G[i,1]+G[i,3])/2); X = Vector(G[i,3]-G[i,1]).normalized(); Yv = Vector(G[i+1,2]-G[i-1,2]).normalized(); Z = X.cross(Yv).normalized(); Z = Z if Z.dot(c-Vector((0,0,c.z))) > 0 else -Z; M = Matrix.Translation(c+Z*.004) @ Matrix((X, Yv, Z)).transposed().to_4x4(); p.frame = M
        if kind == 'buckle':
            for a in (-1, 1): p.box('buckle', (.050,.006,.007), (0,a*.017,0), bevel=.0015); p.box('buckle', (.006,.040,.007), (a*.023,0,0), bevel=.0015)
            p.box('buckle', (.005,.036,.005), (0,.002,.004), bevel=0)
        else: p.box('leather', (.046,.018,.008), (0,0,0), bevel=.002)
        p.frame = Matrix()
    plate(G, 6, 'buckle'); p.ink = False; plate(G, 9, 'loop'); p.ink = True
    # sun-disc: sewn badge on the back, enamel pin on the breast
    def sun(c, d, r, na, th, mats):
        ra = [0, .50, .57, .63, .98, 1.05]; O = []
        for i, q in enumerate(ra):
            row = []
            for a in range(na+1):
                k = a % 4; t = (a+(-.30 if k == 1 else .30 if k == 3 else 0))*2*pi/na; row.append((c[0]+math.sin(t)*q*r, c[1], c[2]+math.cos(t)*q*r))
            O.append(row)
        G = sk.lay(np.array(O), d, th, .8); G[-1] += np.array(d)*(th+.004); I = np.arange(G.shape[0]*G.shape[1]).reshape(G.shape[:2]); I[:,-1] = I[:,0]; I[0,:] = I[0,0]
        def m(j, i): return mats[0] if j == 0 else mats[1] if j == 3 and i % 4 in (0, 3) else mats[2]
        p.grid(m, G, I, d=np.array(d, float), ink=False)
    sun((0,-.40,1.445), (0,1,0), .112, 48, .005, ('sun','sun','patch')); sun((-.128,.40,1.440), (0,-1,0), .040, 32, .006, ('emblem','emblem','patch'))
    # radio on the right breast, with its coiled lead to the shoulder
    q = sk.hit((.122,.4,1.41), (0,-1,0)); p.frame = Matrix.Translation((.124, q[1]+.020, 1.405)) @ Matrix.Rotation(-.06, 4, 'Y') @ Matrix.Rotation(.10, 4, 'X')
    p.box('casing', (.066,.036,.118), bevel=.008, seg=2); p.box('leather', (.072,.040,.050), (0,-.001,-.038), bevel=.004); p.cyl('casing', .0065, .030, (.022,0,.070), n=8); p.cyl('casing', .0045, .150, (.022,0,.150), n=6, r2=.003); p.cyl('casing', .009, .014, (-.016,0,.065), n=10, bevel=.002)
    p.ink = False; p.box('slit', (.044,.003,.030), (0,.0175,.030), bevel=0)
    for k in range(4): p.box('casing', (.042,.004,.003), (0,.0185,.0205+k*.0065), bevel=0)
    p.box('glow_lens', (.007,.004,.005), (-.020,.0185,.052), bevel=0); p.box('buckle', (.030,.004,.012), (0,.021,-.030), bevel=.001); p.frame = Matrix()
    a = np.linspace(0, 1, 56); base = np.stack([.106-.03*a, q[1]+.022+.02*np.sin(a*pi)-a*.05, 1.468+.095*a], -1)
    ph = a*2*pi*8; r = .0065; p.sweep('casing', base+np.stack([np.cos(ph)*r, np.sin(ph)*r, 0*a], -1), .0024, 3, 56); p.ink = True
    # pockets on the skirts
    for x in (-1, 1):
        p.bone = skirt; a = x*.92; d = np.array([-math.sin(a), -math.cos(a), 0]); s = np.array([math.cos(a), -math.sin(a), 0]); c = np.array([math.sin(a)*.42, math.cos(a)*.42, 0])
        net = lambda w, z0, z1, n, m, dip=0: np.array([[c+s*(u*w/2)+np.array([0,0,z0+(z1-z0)*v-dip*(1-abs(u))*(1-v)]) for u in np.linspace(-1, 1, n)] for v in np.linspace(0, 1, m)])
        patch(p, sk, 'coat_plain', net(.155, .665, .835, 5, 5), d, .007, uv=lambda j, i: (.38+i*.026, 1.20+j*.028)); G = patch(p, sk, 'coat_plain', net(.168, .800, .862, 5, 3, .016), d, .016, uv=lambda j, i: (.70+i*.028, 1.40+j*.018))
        p.ink = False; g = G[0,2]; p.cyl('buckle', .0075, .007, tuple(g-d*.002+np.array([0,0,.012])), (pi/2,0,-a), 8, bevel=.002); p.ink = True

def belt(p, sk):
    p.bone = lambda c: (lambda k: {'hips': 1-k, 'spine': k})(sm(1.00,1.14,c.z)); n = 48
    def ring(z0, z1, d, m, t=.005):
        A = np.linspace(0, 2*pi, n+1); pr = [(z0,-.008),(z0,d-.001),(z0+.002,d),(z1-.002,d),(z1,d-.001),(z1,-.008)]; rx, ry = .180, .1365; se = lambda c: np.sign(c)*np.abs(c)**.86
        G = np.array([[((rx+q)*se(math.sin(a)), (ry+q)*se(math.cos(a)), z+.004*math.sin(2*a+1)) for a in A] for z, q in pr]); I = np.arange(G.shape[0]*(n+1)).reshape(-1, n+1); I[:,-1] = I[:,0]; p.grid(m, G, I, d='axis')
    ring(1.036, 1.086, .008, 'leather')
    y = .1365+.012; p.box('buckle', (.078,.008,.060), (0,y,1.061), bevel=.004); p.box('leather', (.056,.010,.042), (0,y+.001,1.061), bevel=.002); p.box('buckle', (.007,.010,.050), (.006,y+.005,1.061), bevel=.002); p.ink = False; p.box('buckle', (.050,.006,.008), (.004,y+.006,1.061), bevel=.002)
    for k in range(5): p.cyl('buckle', .0035, .006, (-.075-k*.02,.1365+.006-(.075+k*.02)**2*2.2,1.061), (pi/2,0,0), 6)
    p.ink = True
    def pouch(a, w, h, t, z=1.045, flap=.4, m='leather'):
        se = lambda c: math.copysign(abs(c)**.86, c); x, y_ = (.180+.008)*se(math.sin(a)), (.1365+.008)*se(math.cos(a)); nx, ny = math.sin(a)/.18, math.cos(a)/.1365; yaw = math.atan2(-nx, ny)
        p.frame = Matrix.Translation((x, y_, z)) @ Matrix.Rotation(yaw, 4, 'Z')
        p.box(m, (w,t,h), (0,t/2,-h/2+.01), bevel=min(.012, t*.3)); p.ink = False; p.box(m, (w*1.06,t*1.10,h*flap), (0,t/2+.002,.012-h*flap/2+.004), bevel=.006); p.box(m, (w*.24,.006,h*.34), (0,t+.004,-h*flap-.0), bevel=.002); p.cyl('buckle', .006, .006, (0,t+.008,-h*flap-h*.08), (pi/2,0,0), 8, bevel=.0015); p.box(m, (w*.4,.010,.066), (0,.004,.014), bevel=.002); p.ink = True
    pouch(.62, .072, .105, .040); pouch(1.02, .060, .120, .036); pouch(-.66, .098, .098, .046); pouch(2.35, .085, .11, .050); pouch(-2.45, .080, .10, .045); p.frame = Matrix()
    # tools: pliers and driver in a holster on the left hip
    a = -1.25; p.frame = Matrix.Translation((.190*math.sin(a), .146*math.cos(a), 1.045)) @ Matrix.Rotation(math.atan2(-math.sin(a)/.18, math.cos(a)/.1365), 4, 'Z')
    p.box('leather', (.074,.032,.115), (0,.014,-.052), bevel=.008, taper=1.1); p.ink = False
    for q in (-1, 1): p.sweep('sun', [(q*.006-.014,.018,0),(q*.015-.014,.018,.03),(q*.013-.014,.018,.068),(q*.008-.014,.018,.082)], .0062, 6, 6)
    p.cyl('sun', .0095, .062, (.024,.018,.042), n=8, bevel=.003); p.cyl('buckle', .004, .03, (.024,.018,.005), n=6); p.ink = True; p.frame = Matrix()
    # coil of line on the right hip, hung on a hook, and a lamp-lighter's battery at the small of the back
    p.frame = Matrix.Translation((.222,-.052,.955)) @ Matrix.Rotation(1.30, 4, 'Z') @ Matrix.Rotation(pi/2, 4, 'X') @ Matrix.Rotation(-.05, 4, 'Y'); p.ink = False
    for k in range(3):
        r = .066-.005*(k%2); t = np.linspace(0, 2*pi, 17); p.sweep('rope', [(math.cos(q)*r+rnd.uniform(-.002,.002), math.sin(q)*r*1.18+rnd.uniform(-.002,.002), (k-1.5)*.0095+rnd.uniform(-.002,.002)) for q in t], .0062, 5, 16, caps=False)
    p.ink = True; p.box('leather', (.022,.05,.055), (0,.070,0), bevel=.004); p.frame = Matrix()
    p.frame = Matrix.Translation((0,-.178,1.035)); p.box('casing', (.150,.062,.105), (0,0,0), bevel=.010); p.box('casing', (.158,.068,.020), (0,0,.036), bevel=.004); p.ink = False
    for x in (-.045, .045): p.box('leather', (.022,.070,.112), (x,0,0), bevel=.003); p.box('buckle', (.028,.006,.016), (x,-.036,.004), bevel=.002)
    p.box('patch', (.046,.004,.034), (0,-.0315,-.018), bevel=0); p.ink = True; p.frame = Matrix()

def head(p):
    p.bone = lambda c: (lambda k: {'head': k, 'chest': 1-k})(sm3(1.575,1.645,c.z))
    # collar: stands up and folds over, open at the throat
    pr = [(1.558,.092,.092),(1.590,.096,.094),(1.628,.094,.090),(1.650,.098,.093),(1.657,.105,.100),(1.650,.113,.108),(1.625,.120,.116),(1.598,.127,.123),(1.592,.124,.120)]; n = 34; r = np.random.default_rng(4); wob = gaussian_filter(r.standard_normal((len(pr), n+1)), (1, 2)); wob /= abs(wob).max(); G = []
    for j, (z, rx, ry) in enumerate(pr):
        row = []
        for i in range(n+1):
            t = i/n*2-1; a = pi+t*(pi-.30); f = abs(t)**3; o = wob[j,i]*.004; tip = max(0, j-5)/3*max(0, abs(t)-.8)*5; row.append(((rx+o+f*.004)*math.sin(a), (ry+o+f*.016)*math.cos(a)-.010, z-(z-1.56)*f*.34-tip*.018+wob[j,i]*.003))
        G.append(row)
    p.bone = lambda c: {'chest': 1.0}; p.grid('coat_plain', np.array(G), d='axis', uv=lambda j, i: (.36+i*.017, 1.145+j*.016))
    p.bone = lambda c: (lambda k: {'head': k, 'chest': 1-k})(sm3(1.575,1.645,c.z)); p.loft('mask', [(0,-.008,1.54,.070,.074),(0,-.006,1.60,.062,.068),(0,-.004,1.66,.064,.072)], 14)
    p.bone = 'head'   # hood of rubberised cloth over the skull
    sec = [(1.618,.006,.036,.048),(1.632,.008,.056,.070),(1.665,.006,.069,.088),(1.700,.000,.076,.096),(1.740,-.004,.080,.101),(1.785,-.006,.080,.102),(1.830,-.006,.070,.092)]; m = 18; w2 = gaussian_filter(r.standard_normal((11, m+1)), (1, 1.4), mode=('nearest','wrap')); w2 /= abs(w2).max(); K = PchipInterpolator([s[0] for s in sec], np.array(sec))(np.linspace(1.618, 1.83, 11)); Gh = np.array([[((k[2]+w2[j,i%m]*.0035)*math.sin(i*2*pi/m), k[1]+(k[3]+w2[j,i%m]*.0035)*math.cos(i*2*pi/m), k[0]) for i in range(m+1)] for j, k in enumerate(K)]); I = np.arange(11*(m+1)).reshape(11, m+1); I[:,-1] = I[:,0]; p.grid('mask', Gh, I, d='axis')
    # ---- the gauge, tipped a little down. Frame: x across, y out of the face, z up
    face = Matrix.Translation((0,.092,1.712)) @ Matrix.Rotation(-.09, 4, 'X'); p.frame = face; out = (-pi/2, 0, 0)
    p.lathe('mask', [(.088,-.050),(.086,-.030),(.080,-.012),(.0785,.002),(.077,.004)], 32, (0,0,0), out)                       # rubber cone from the hood
    p.lathe('bezel', [(.0800,-.004),(.0815,-.001),(.0815,.005),(.0790,.008),(.0735,.008),(.0735,.020),(.0715,.0235),(.0660,.0245),(.0630,.0225),(.0605,.0150),(.0600,.0140)], 30, (0,0,0), out)
    p.uvf = lambda v: (.07-v.x, 1+.07-v.z) ; bm = bmesh.new(); R = [0, .02, .04, .0605]; V = [[bm.verts.new((q*math.sin(k*pi/18), .0150+.0035*(1-(q/.0605)**2), q*math.cos(k*pi/18))) for k in range(36)] if q else [bm.verts.new((0,.0185,0))] for q in R]
    for a, b in zip(V, V[1:]):
        for k in range(36): bm.faces.new((a[0], b[k], b[(k+1)%36]) if len(a) == 1 else (a[k], b[k], b[(k+1)%36], a[(k+1)%36]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); 
    if sum(f.normal.y for f in bm.faces) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
    p.ink = False; p._add(bm, 'dial', fix=False); p.uvf = None
    # two viewing slits cut in the enamel, slanting to the middle, with a raised lip; one stopped hand
    for x in (-1, 1):
        pts = [(x*.0070,-.0010),(x*.0100,-.0062),(x*.0330,.0010),(x*.0345,.0095),(x*.0310,.0112)]; big = [(x*.0050,-.0010),(x*.0088,-.0085),(x*.0345,-.0006),(x*.0366,.0100),(x*.0318,.0134)]
        p.poly('bezel', big if x > 0 else big[::-1], .0030, (0,.0180,.004)); p.poly('slit', pts if x > 0 else pts[::-1], .0030, (0,.0188,.004))
    p.poly('slit', [(-.0016,-.012),(.0016,-.012),(.0022,.030),(.0040,.031),(0,.0425),(-.0040,.031),(-.0022,.030)], .0016, (0,.0212,0), (0,-.035,0)); p.poly('slit', [(-.0022,-.006),(.0022,-.006),(.0030,.020),(0,.027),(-.0030,.020)], .0016, (0,.0205,0), (0,-.13,0)); p.cyl('bezel', .0058, .007, (0,.0215,0), out, 12, bevel=.0015)
    for k in range(10): a = (k+.5)*pi/5; p.cyl('buckle', .0042, .006, (math.sin(a)*.0768,.009,math.cos(a)*.0768), out, 6, bevel=.001)
    p.ink = True
    for k in range(4): a = pi/4+k*pi/2; p.box('bezel', (.013,.015,.011), (math.sin(a)*.0755,.013,math.cos(a)*.0755), (0,a,0), .002)
    # breathing valve under the glass, hose ports at the jaw
    p.frame = face @ Matrix.Translation((0,-.004,-.083)) @ Matrix.Rotation(-.55, 4, 'X'); p.lathe('casing', [(.027,-.030),(.027,.004),(.0245,.007),(.0245,.015),(.022,.018),(.017,.018),(.016,.014)], 18, (0,0,0), out); p.ink = False
    for k in range(3): p.box('bezel', (.031,.004,.003), (0,.017,(k-1)*.0085), bevel=0)
    p.ink = True; p.frame = Matrix()
    hose_w = lambda c: (lambda k: {'head': k, 'chest': 1-k})(sm3(1.565,1.665,c.z))
    for x in (-1, 1):
        p.bone = 'head'; p.frame = Matrix.Translation((x*.058,.078,1.655)) @ Matrix.Rotation(x*-.75, 4, 'Z') @ Matrix.Rotation(-.45, 4, 'X'); p.lathe('bezel', [(.0190,-.024),(.0190,.002),(.0215,.003),(.0215,.010),(.0180,.012)], 14, (0,0,0), out); p.frame = Matrix(); p.bone = hose_w
        path = [(x*.066,.087,1.650),(x*.080,.100,1.640),(x*.090,.104,1.618),(x*.088,.094,1.590),(x*.072,.070,1.555)]; p.sweep('casing', path, [.0158,.0128]*10, 7, 20)
        p.bone = 'head'
        for z0, z1, zb in ((1.752,1.775,1.79),(1.700,1.700,1.70),(1.652,1.655,1.665)):   # harness of the mask
            q = [(x*.064,.080,z0),(x*.080,.045,(z0+z1)/2),(x*.086,.0,z1),(x*.066,-.065,zb),(0,-.108,zb)]; p.sweep('strap_man', q, .0095, 4, 8, flat=.32, up=(0,0,1), ink=False)
        p.box('buckle', (.006,.026,.028), (x*.0865,.028,1.700), (0,0,x*.10), .002); p.box('buckle', (.006,.020,.024), (x*.080,.036,1.768), (0,0,x*.2), .002)
        p.ink = False; p.cyl('bezel', .0235, .016, (x*.083,-.012,1.728), (0,pi/2,0), 14); p.cyl('casing', .0155, .022, (x*.083,-.012,1.728), (0,pi/2,0), 12, bevel=.002); p.ink = True
    # hard hat
    n = 36; prof = [(.996,1.7895,1),(1.0,1.7925,1),(.985,1.7965,1),(.91,1.8005,.6),(.862,1.8055,.2),(.848,1.815,0),(.838,1.835,0),(.795,1.860,0),(.685,1.882,0),(.48,1.8965,0),(.22,1.902,0)]; G = []
    for k, z, br in prof:
        row = []
        for i in range(n+1):
            a = i*2*pi/n; c, s = math.cos(a), math.sin(a); rib = 0
            if br == 0 and k < .84:
                X = k*.140*s; rib = .0065*max(0, 1-(X/.030)**2)
                rib *= sm(.84,.76,k)
            fr = max(0, c)**2; row.append((k*.140*s*(1+rib*3), -.006+k*(.162+.026*fr*br)*c*(1+rib*2), z+rib-br*.012*fr+(-.004*br*abs(s))))
        G.append(row)
    G = np.array(G); I = np.arange(len(prof)*(n+1)).reshape(-1, n+1); I[:,-1] = I[:,0]; p.grid('helmet', G, I, d='axis'); p.put([tuple(q) for q in G[-1,:-1]], [list(range(n))[::-1] if np.cross(G[-1,1]-G[-1,0], G[-1,5]-G[-1,0])[2] < 0 else list(range(n))], 'helmet')
    a, b = G[0], G[4].copy(); b[:,2] -= .004; p.grid('casing', np.stack([a, b]), np.stack([np.r_[0:n,0], np.r_[n+1:2*n+1,n+1]]), ink=False)          # underside
    p.ink = False; p.lathe('sun', [(.1215,1.8085),(.1225,1.8100),(.1225,1.8250),(.1205,1.8265)], 32, (0,-.006,0)); 
    for v in list(p.bm.verts)[-128:]: v.co.y = -.006+(v.co.y+.006)*1.137
    p.ink = False; p.box('reflect_b', (.062,.004,.010), (0,.1325,1.8175), bevel=0); p.box('reflect_b', (.062,.004,.010), (0,-.1445,1.8175), bevel=0)
    for x in (-1, 1): p.box('reflect_b', (.004,.062,.010), (x*.1215,-.006,1.8175), bevel=0); p.sweep('strap_man', [(x*.108,.010,1.800),(x*.090,.018,1.745),(x*.078,.040,1.680),(x*.045,.055,1.632),(0,.052,1.618)], .0075, 5, 9, flat=.3, up=(0,1,0))
    p.cyl('emblem', .0165, .008, (0,.1290,1.847), (-pi/2+.22,0,0), 14); p.cyl('slit', .0115, .010, (0,.1290,1.847), (-pi/2+.22,0,0), 12); p.cyl('reflect_b', .0075, .012, (0,.1290,1.847), (-pi/2+.22,0,0), 10); p.ink = True

def boot(p, s, x):
    p.bone = 'foot'+s; ox = x*.137; n = 16
    sec = [(-.092,.026,.060),(-.086,.036,.085),(-.070,.042,.112),(-.040,.045,.128),(.000,.045,.130),(.035,.045,.118),(.065,.047,.102),(.095,.050,.088),(.125,.0515,.080),(.150,.049,.074),(.170,.042,.064),(.183,.028,.050)]; G = []
    for y, w, t in sec:
        row = []
        for i in range(n+1):
            a = i*pi/n; c = math.cos(a); q = math.sin(a); row.append((ox+x*.006*sm(0,.15,y)+math.copysign(abs(c)**.55, c)*w, y+.004, .026+(t-.026)*abs(q)**.62))
        G.append(row)
    G = np.array(G); toe = lambda j, i: 'steel_toe' if j >= 8 else 'boot'; p.grid(toe, G, d=np.array([0,0,-1.])); p.put([tuple(v) for v in G[0]], [list(range(n+1))], 'boot'); p.put([tuple(v) for v in G[-1]], [list(range(n+1)), list(range(n+1))[::-1]][1:], 'steel_toe')
    p.ink = False; p.sweep('boot', [tuple(v+np.array([0,.002,.001])) for v in G[8][1:-1]], .0032, 4, 12); p.ink = True                        # seam of the toe cap
    ol = [(w+.005, y+.004) for y, w, t in sec]; ol[0] = (ol[0][0], ol[0][1]-.004); ol[-1] = (ol[-1][0], ol[-1][1]+.005); pts = [(ox+x*.006*sm(0,.15,y)+w, y) for w, y in ol]+[(ox+x*.006*sm(0,.15,y)-w, y) for w, y in ol[::-1]]; k = len(pts)
    V = [(a, b, .010) for a, b in pts]+[(a, b, .031) for a, b in pts]; p.put(V, [list(range(k)), list(range(k, 2*k))[::-1]]+[[i, i+k, (i+1)%k+k, (i+1)%k] for i in range(k)], 'sole'); p.ink = False
    for j in range(8):
        y = -.078+j*.0335
        if j == 3: continue
        w = float(np.interp(y, [q[0] for q in sec], [q[1] for q in sec]))+.006
        for q in (-1, 1): p.box('sole', (w*.72,.021,.020), (ox+x*.006*sm(0,.15,y)+q*w*.64, y+.004, .010), (0,0,q*.12), 0)
    # shaft, tongue, laces
    p.ink = True; p.bone = lambda c: (lambda k: {'foot'+s: k, 'shin'+s: 1-k})(sm3(.165,.085,c.z))
    sh = [(.085,-.022,.043,.056),(.120,-.024,.044,.052),(.150,-.024,.045,.052),(.200,-.022,.050,.057),(.260,-.018,.055,.063),(.300,-.016,.058,.066),(.314,-.016,.061,.069),(.322,-.016,.059,.067),(.316,-.016,.053,.061)]; r = np.random.default_rng(8+x); m = 18; w2 = gaussian_filter(r.standard_normal((len(sh), m)), (.7,1.3), mode=('nearest','wrap')); w2 /= abs(w2).max()
    G = np.array([[(x*.1355+(rx+.004*w2[j,i%m]*(j<6))*math.sin(i*2*pi/m), cy+(ry+.004*w2[j,i%m]*(j<6))*math.cos(i*2*pi/m), z) for i in range(m+1)] for j, (z, cy, rx, ry) in enumerate(sh)]); I = np.arange(len(sh)*(m+1)).reshape(-1, m+1); I[:,-1] = I[:,0]; p.grid(lambda j, i: 'leather' if j >= 5 else 'boot', G, I, d='axis')
    fy = lambda z: float(np.interp(z, [.075,.10,.120,.150,.200,.260,.300], [.075,.052,.034,.032,.038,.048,.053])); zs = [.098,.122,.148,.176,.204,.232,.260,.286]; p.ink = False; cx = x*.1365
    p.sweep('leather', [(cx, fy(z)-.004, z) for z in np.linspace(.090,.318,7)], .024, 6, 9, flat=.38, up=(1,0,0))
    for j, z in enumerate(zs):
        for q in (-1, 1): p.cyl('buckle', .0042, .005, (cx+q*.026, fy(z)-.006, z), (-pi/2,0,q*-.5), 4)
        if j: 
            for q in (-1, 1): p.sweep('lace', [(cx-q*.025, fy(zs[j-1])-.001, zs[j-1]),(cx, fy((z+zs[j-1])/2)+.007+q*.001, (z+zs[j-1])/2),(cx+q*.025, fy(z)-.001, z)], .0026, 3, 4)
    p.bone = 'shin'+s
    for q in (-1, 1): p.sweep('lace', [(cx,.062,.288),(cx+q*.014,.074,.296),(cx+q*.026,.070,.284),(cx+q*.016,.064,.270),(cx,.062,.288)], .0024, 3, 7); p.sweep('lace', [(cx,.062,.288),(cx+q*.010,.070,.270),(cx+q*.018,.066,.244)], .0024, 3, 4)
    p.sweep('leather', [(cx-.060,-.010,.215),(cx-.038,.028,.217),(cx,.044,.218),(cx+.038,.028,.217),(cx+.060,-.010,.215),(cx+.040,-.060,.213),(cx,-.082,.212),(cx-.040,-.060,.213),(cx-.060,-.010,.215)], .0105, 6, 20, flat=.42, up=(0,0,1)); p.box('buckle', (.010,.026,.030), (cx+x*.058,-.002,.215), (0,0,x*.25), .003); p.ink = True
    # knee guard, also keeps the knee full when it bends
    p.bone = lambda c: {'thigh'+s: .5, 'shin'+s: .5}; G = np.array([[(x*.128+.058*math.sin(a)*math.cos(b), .006+.080*math.cos(a)*math.cos(b)**.6, .525+.085*math.sin(b)) for a in np.linspace(-1.1, 1.1, 8)] for b in np.linspace(-1.1, 1.1, 6)]); p.grid('casing', G, d=np.array([0,-1.,0]))

def hand(p, s, x):
    p.bone = 'fore'+s; p.sweep('glove_man', [(x*.3655,.0265,.975),(x*.3685,.0285,.950),(x*.3700,.0295,.925),(x*.3720,.0300,.912)], [.052,.050,.040,.036], 14, 6, flat=.86)       # gauntlet
    p.bone = lambda c: (lambda k: {'fore'+s: k, 'hand'+s: 1-k})(sm3(.905,.945,c.z)); p.sweep('strap_man', [(x*.370,.0295,.934),(x*.3712,.030,.921)], .0415, 14, 2, flat=.88, ink=False)
    p.bone = 'hand'+s; R = x > 0
    if R: palm = [(.3720,.030,.918),(.3860,.031,.900),(.3990,.030,.872),(.4035,.028,.842),(.4040,.027,.828)]
    else: palm = [(-.3720,.030,.918),(-.3860,.033,.900),(-.3990,.034,.872),(-.4055,.034,.842),(-.4075,.034,.826)]
    p.sweep('glove_man', palm, [.0360,.0400,.0445,.0455,.0415], 12, 9, flat=[.80,.62,.44,.38,.34])
    f = [.0118,.0112,.0124,.0110,.0120,.0106,.0086]
    if R:
        idx = [(.4045,.060,.838),(.4060,.061,.808),(.4035,.060,.782),(.3950,.055,.768),(.3830,.050,.764)]
        rest = [[(.4040,y,.838),(.4075,y,.814),(.3990,y-.001,.7965),(.3790,y-.002,.7920),(.3590,y-.002,.7990),(.3500,y-.002,.8140),(.3510,y-.002,.8290)] for y in (.036,.013,-.0095)]; th = [(.392,.050,.900),(.380,.062,.888),(.362,.062,.876),(.3500,.052,.862),(.3460,.038,.848)]
    else:
        idx = [(-.4080,.066,.836),(-.4135,.068,.806),(-.4060,.069,.780),(-.3900,.070,.762),(-.3700,.070,.756)]
        rest = [[(-.4080,y,.836),(-.4140,y,.806),(-.4040,y,.778),(-.3840,y,.7635),(-.3600,y,.7660),(-.3450,y-.001,.7830)] for y in (.0425,.0190,-.0040)]; rest[1] = [(a, b, c-.004) for a, b, c in rest[1]]; th = [(-.390,.054,.902),(-.376,.070,.886),(-.358,.074,.866),(-.343,.068,.846),(-.338,.056,.829)]
    for i, q in enumerate([idx]+rest): p.sweep('glove_man', q, [a*(.92 if i == 3 else 1) for a in f], 6, 8, up=(0,1,0))
    p.sweep('glove_man', th, [.0165,.0150,.0140,.0128,.0136,.0120,.0095], 6, 8)
    ys = [.060,.036,.013,-.0095] if R else [.066,.0425,.019,-.004]; o = .417 if R else .4195; p.ink = False
    p.box('casing', (.009,.084,.028), (x*(o+.002),sum(ys)/4,.842), (0,x*-.06,0), .003)       # knuckle guard
    for y in ys: p.box('casing', (.010,.018,.020), (x*(o+.005),y,.842), bevel=.004); p.box('casing', (.006,.0145,.018), (x*(o+.0015),y,.812), (0,x*.10,0), .002)
    p.box('hivis_b', (.004,.040,.026), (x*.4115,.030,.880), (0,x*.42,0), .001); p.ink = True

def carbine(p):
    """In rest it points down along the hand; the game's arm pose aims it. Frame: y = muzzle, z = up, x = right."""
    p.bone = 'handR'; p.frame = Matrix.Translation((.376,.034,.83)) @ Matrix.Rotation(-pi/2, 4, 'X')
    side = lambda m, pts, w, at=(0,0,0), bev=.003: p.poly(m, pts, w, at, (0,0,pi/2), bev)      # outline in (y, z)
    side('gunmetal_man', [(-.060,.034),(-.055,.076),(-.035,.088),(.165,.088),(.182,.080),(.182,.036),(.150,.030)], .042, bev=.004)          # receiver
    side('gunmetal_man', [(-.050,.036),(.150,.034),(.150,.010),(.085,.006),(.078,.014),(-.040,.016)], .034, bev=.003)                       # trigger housing
    side('gunwood', [(-.050,.074),(-.050,.026),(-.100,.020),(-.200,-.012),(-.325,-.040),(-.332,.058),(-.300,.066),(-.120,.062)], .036, bev=.008); side('casing', [(-.326,-.044),(-.343,-.040),(-.350,.056),(-.332,.062)], .040, bev=.004)                # stock, rubber butt
    p.sweep('gunwood', [(0,.006,.016),(0,-.006,-.018),(0,-.016,-.052),(0,-.026,-.084)], [.021,.0195,.0205,.0225], 10, 7, flat=.72)
    side('gunmetal_man', [(.092,.010),(.140,.010),(.150,-.055),(.172,-.125),(.128,-.142),(.105,-.070)], .024, bev=.003); p.ink = False                    # curved magazine with ribs
    for k in range(3): side('gunmetal_man', [(.1015+k*.0128,.000),(.1065+k*.0128,.000),(.1160+k*.0128,-.062),(.1390+k*.0118,-.126+k*.004),(.1330+k*.0118,-.128+k*.004),(.1100+k*.0128,-.064)], .0275, bev=0)
    p.sweep('gunmetal_man', [(0,.014,.012),(0,.022,-.016),(0,.045,-.024),(0,.074,-.018),(0,.086,.008)], .0032, 5, 12, flat=1.0); p.sweep('gunmetal_man', [(0,.044,.014),(0,.050,.000),(0,.046,-.014)], .0034, 5, 5)
    p.ink = True
    hg = [(.182,.021,.024),(.190,.0265,.029),(.300,.0260,.0285),(.405,.0225,.0250),(.412,.0190,.0210)]; V = [(rx*math.cos((k+.5)*pi/5), y, .058+rz*math.sin((k+.5)*pi/5)) for y, rx, rz in hg for k in range(10)]; F = [[i*10+k, i*10+(k+1)%10, i*10+10+(k+1)%10, i*10+10+k] for i in range(4) for k in range(10)]; F = [f[::-1] for f in F]+[list(range(10)), list(range(40,50))[::-1]]
    a = Vector(V[F[0][1]])-Vector(V[F[0][0]]); b = Vector(V[F[0][2]])-Vector(V[F[0][0]]); c = Vector(V[F[0][0]])-Vector((0,.186,.058)); F = F if a.cross(b).dot(c) > 0 else [f[::-1] for f in F]; p.put(V, F, 'gunwood', [[(V[i][1], V[i][0]+V[i][2]) for i in f] for f in F]); p.ink = False
    for y in (.225,.262,.299,.336,.373):
        for x in (-1, 1): p.box('slit', (.004,.020,.007), (x*.0252*(1 if y < .32 else .93),y,.066), bevel=0)
    p.ink = True; p.cyl('gunmetal_man', .0230, .012, (0,.412,.060), (pi/2,0,0), 12, bevel=.002)
    p.sweep('gunmetal_man', [(0,.40,.068),(0,.50,.068),(0,.575,.068)], [.0125,.0110,.0110], 10, 3); p.sweep('gunmetal_man', [(0,.41,.047),(0,.45,.047),(0,.497,.047)], .0065, 7, 3)
    p.lathe('gunmetal_man', [(.0110,.540),(.0165,.543),(.0165,.553),(.0135,.555),(.0135,.561),(.0165,.563),(.0165,.573),(.0135,.575),(.0135,.581),(.0165,.583),(.0165,.602),(.0150,.605),(.0075,.605),(.0070,.590)], 12, (0,0,.068), (-pi/2,0,0))
    side('gunmetal_man', [(.484,.042),(.512,.042),(.508,.084),(.503,.112),(.497,.112),(.490,.084)], .014, bev=.002); p.ink = False
    for x in (-1, 1): side('gunmetal_man', [(.490,.090),(.508,.090),(.505,.118),(.495,.118)], .003, (x*.0085,0,0), 0)
    for k in range(9): p.box('gunmetal_man', (.021,.0085,.006), (0,-.018+k*.0165,.0905), bevel=.001)                                                   # rail
    p.box('gunmetal_man', (.026,.022,.012), (0,-.036,.094), bevel=.002)
    for x in (-1, 1): p.box('gunmetal_man', (.0045,.018,.022), (x*.0105,-.036,.107), bevel=.001)
    p.box('slit', (.003,.062,.018), (.0208,.085,.068), bevel=0); p.box('steel_toe', (.004,.040,.013), (.0212,.080,.068), bevel=.001); p.cyl('steel_toe', .0045, .024, (.032,.108,.068), (0,pi/2,0), 8); p.cyl('steel_toe', .0075, .010, (.045,.108,.068), (0,pi/2,0), 8, bevel=.002)
    for y, z in ((-.030,.050),(.030,.026),(.130,.024),(.160,.050)):
        for x in (-1, 1): p.cyl('steel_toe', .0035, .003, (x*(.0215 if z > .035 else .0175),y,z), (0,pi/2,0), 6)
    p.cyl('gunmetal_man', .0055, .008, (-.021,-.010,.032), (0,pi/2,0), 8); p.box('gunmetal_man', (.004,.024,.006), (-.0215,.000,.034), (.3,0,0), .001)
    p.ink = True; p.sweep('casing', [(0,.235,.012),(0,.330,.012)], .0185, 12, 2); p.lathe('casing', [(.0185,.325),(.0235,.338),(.0235,.352),(.0215,.355),(.0205,.352)], 14, (0,0,.012), (-pi/2,0,0)); p.ink = False                       # lamp
    p.cyl('glow_lens', .0205, .003, (0,.3515,.012), (pi/2,0,0), 14)
    for y in (.250,.310): p.lathe('gunmetal_man', [(.0192,y-.006),(.0212,y-.005),(.0212,y+.005),(.0192,y+.006)], 12, (0,0,.012), (-pi/2,0,0)); p.box('gunmetal_man', (.012,.010,.016), (0,y,.030), bevel=0)
    p.sweep('casing', [(0,.235,.012),(-.014,.215,.006),(-.024,.190,.022),(-.0235,.150,.044),(-.0225,.120,.050)], .0028, 5, 14)
    p.ink = True; p.sweep('hivis_b', [(0,-.135,.0355),(0,-.175,.0290)], .0385, 12, 2, flat=.56, up=(0,0,1), ink=False); p.ink = False
    for y, z in ((-.290,-.040),(.395,.030)): p.sweep('steel_toe', [(-.010,y,z),(-.010,y,z-.018),(.010,y,z-.018),(.010,y,z)], .0022, 4, 8)
    p.sweep('strap_man', [(0,-.290,-.058),(.004,-.262,-.090),(.010,-.215,-.094),(.021,-.180,-.050),(.0225,-.160,.000),(.0215,-.150,.040)], .011, 5, 12, flat=.2, up=(1,0,0)); p.ink = True; p.frame = Matrix()

if __name__ == '__main__':
    dev = os.environ.get('MAN_CACHE')      # while working on the hard parts: keep the draped cloth between runs
    if dev and os.path.exists(dev): S = dict(np.load(dev))
    else:
        S = simulate()
        if dev: np.savez(dev, **S)
    arm = kit.armature('rig', B); p = Man('Clockman'); P, I = garments(p, S, 'nopaint' not in sys.argv); sk = Skin(P, I); print('cloth on', round(time.time()-T0, 1))
    kit_on_coat(p, sk, S, P, I); belt(p, sk); head(p)
    for s, x in (('L',-1),('R',1)):
        boot(p, s, x); hand(p, s, x)
        p.bone = lambda c, s=s: {'arm'+s: .5, 'fore'+s: .5}; G = [(x*.330,-.004,1.268),(x*.331,-.006,1.25),(x*.333,-.004,1.212),(x*.337,-.002,1.172),(x*.338,0,1.155)]; p.sweep('coat_plain', G, [.012,.040,.058,.040,.012], 8, 5, ink=False)       # fills the elbow when it bends
    carbine(p); p.finish(arm); kit.bake_ao(.24, 20); kit.ALL.clear(); kit.export('clockman'); print('seconds', round(time.time()-T0, 1))

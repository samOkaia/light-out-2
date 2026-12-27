"""Finer modelling tools for the gear: pieces with proper picture directions and worn edges, soft bodies made from distance fields
(hands, sleeves), and a unique picture ("atlas") per object group in which wear, dirt, stitching and ink follow the real shape."""
import bpy, bmesh, math, os, sys, random
import numpy as np
from mathutils import Vector, Matrix, Euler
from mathutils.bvhtree import BVHTree
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter as gf, distance_transform_edt, zoom
import kit
F = np.float32; pi = math.pi
sm = lambda a, b, x: (lambda t: t*t*(3-2*t))(np.clip((x-a)/(b-a), 0, 1))
rgb = lambda h: np.array([int(h[i:i+2], 16) for i in (0, 2, 4)], F)/255
LOG = {}; SOFT = {}
WEAR = {}                      # material name -> material of its worn edges
PARTS = {}

class G:
    """A named object, gathered from pieces. Every piece keeps its own picture directions."""
    def __init__(s, name, seed=1):
        s.name = name; s.V = []; s.F = []; s.T = []; s.U = []; s.line = []; s.CN = {}; s.nv = 0; s.R = random.Random(name+str(seed)); s.pc = []; s.np = 0
        s.frame = Matrix(); s.L = True; s.shells = []; s.sm = .95; s.ang = []; s.own = set(); PARTS[name] = s
    # ---- raw input
    def put(s, V, F_, tags, U, M=None, line=None, normals=None):
        """V: points, F_: faces, tags: material per face (or one), U: uv per face corner (metres)."""
        M = s.frame @ M if M is not None else s.frame; b = s.nv; line = s.L if line is None else line
        flip = M.to_3x3().determinant() < 0
        for v in V: s.V.append(M @ Vector(v))
        if normals is not None:
            R3 = M.to_3x3()
            for i, n in enumerate(normals): s.CN[b+i] = (R3 @ Vector(n)).normalized()
        for i, f in enumerate(F_):
            f = [b+k for k in f]; u = U[i]
            if flip: f = f[::-1]; u = u[::-1]
            s.F.append(f); s.U.append(u); s.T.append(tags if isinstance(tags, str) else tags[i]); s.line.append(line); s.pc.append(s.np); s.ang.append(s.sm)
        s.nv += len(V); s.np += 1; fr = sys._getframe(1)
        while fr.f_code.co_filename.endswith('gearkit.py'): fr = fr.f_back
        fr = fr.f_lineno; t = sum(len(f)-2 for f in F_); LOG.setdefault(s.name, {}).setdefault(fr, [0, 0]); LOG[s.name][fr][0] += t; LOG[s.name][fr][1] += t*line
    def bm(s, bm, m, M=None, bevel=0., seg=1, line=None, lim=.5):
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for f in bm.faces: f.material_index = 0
        if bevel:
            es = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > lim]
            bmesh.ops.bevel(bm, geom=es, offset=bevel, segments=seg, affect='EDGES', clamp_overlap=True, material=1)
        bm.verts.index_update(); bm.normal_update(); V = [v.co.copy() for v in bm.verts]
        ex = [max(v[i] for v in V)-min(v[i] for v in V) for i in range(3)]; off = (s.R.random()*3, s.R.random()*3); U = []; Fs = []; T = []
        for f in bm.faces:
            n = f.normal; ax = max(range(3), key=lambda i: abs(n[i])); a, b = [i for i in range(3) if i != ax]
            if ex[b] > ex[a]: a, b = b, a
            Fs.append([v.index for v in f.verts]); U.append([(v.co[a]+off[0], v.co[b]+off[1]) for v in f.verts]); T.append(WEAR.get(m, m) if f.material_index else m)
        bm.free(); s.put(V, Fs, T, U, M, line)
    # ---- shapes
    def box(s, m, size, at=(0,0,0), rot=(0,0,0), bevel=.002, seg=1, taper=1., line=None, warp=0.):
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
        for v in bm.verts:
            k = taper if v.co.z > 0 else 1; v.co = Vector((v.co.x*size[0]*k, v.co.y*size[1]*k, v.co.z*size[2]))
            if warp: v.co += Vector([s.R.uniform(-warp, warp) for _ in range(3)])
        s.bm(bm, m, kit.xf(at, rot), bevel, seg, line)
    def plate(s, m, yz, w, x=0., bevel=.002, seg=1, line=None, M=None):
        """Outline in the YZ plane (side view), thickness w along X."""
        bm = bmesh.new(); f = bm.faces.new([bm.verts.new((x-w/2, y, z)) for y, z in yz])
        r = bmesh.ops.extrude_face_region(bm, geom=[f])
        for v in r['geom']:
            if isinstance(v, bmesh.types.BMVert): v.co.x += w
        s.bm(bm, m, M, bevel, seg, line)
    def grid(s, m, R, closed=True, caps=True, M=None, line=None, uv=None, tags=None, two=False, own=False):
        """Skin over rings of points. Picture directions: u round the ring, v along."""
        nr, n = len(R), len(R[0]); V = [Vector(p) for r in R for p in r]; Fs = []; U = []; T = []
        cu = np.zeros((nr, n+1)); cv = np.zeros((nr, n+1)); A = np.array([[tuple(p) for p in r] for r in R])
        w = np.linalg.norm(np.diff(np.concatenate([A, A[:, :1]], 1), axis=1), axis=2); wmax = w.sum(1).max()
        cu[:, 1:] = np.cumsum(w, 1)/np.maximum(w.sum(1, keepdims=True), 1e-9)*wmax; l = np.linalg.norm(np.diff(A, axis=0), axis=2).mean(1); cv[1:] = np.cumsum(l)[:, None]
        ou, ov = s.R.random()*3, s.R.random()*3
        for i in range(nr-1):
            for k in range(n if closed else n-1):
                j = (k+1) % n; f = [i*n+k, i*n+j, (i+1)*n+j, (i+1)*n+k]; uu = [(cv[i,k]+ov, cu[i,k]+ou), (cv[i,k+1]+ov, cu[i,k+1]+ou), (cv[i+1,k+1]+ov, cu[i+1,k+1]+ou), (cv[i+1,k]+ov, cu[i+1,k]+ou)]
                keep = [q for q in range(4) if (V[f[q]]-V[f[q-1]]).length > 1e-6]
                if len(keep) < 3: continue
                Fs.append([f[q] for q in keep]); U.append([uu[q] for q in keep]); T.append(tags[i] if tags else m)
        if caps and closed:
            for i, fl in ((0, 1), (nr-1, 0)):
                if w[i].sum() < 1e-5: continue
                c = [i*n+k for k in range(n)]; c = c[::-1] if fl else c; o = V[c[0]]; e1 = (V[c[1]]-o).normalized(); nn = Vector((0,0,0))
                for k in range(1, n-1): nn += (V[c[k]]-o).cross(V[c[k+1]]-o)
                e2 = nn.normalized().cross(e1); Fs.append(c); U.append([((V[k]-o).dot(e1)+ou, (V[k]-o).dot(e2)+ov) for k in c]); T.append((tags[0] if fl else tags[-1]) if tags else m)
        vol = 0.
        if closed:   # turn outside out if needed
            ctr = sum(V, Vector((0,0,0)))/len(V)
            for f in Fs:
                for k in range(1, len(f)-1): vol += (V[f[0]]-ctr).dot((V[f[k]]-ctr).cross(V[f[k+1]]-ctr))
            if vol < 0: Fs = [f[::-1] for f in Fs]; U = [u[::-1] for u in U]
        if two: Fs = Fs+[f[::-1] for f in Fs]; U = U+[u[::-1] for u in U]; T = T+T; k = len(V); V = V+V; h = len(Fs)//2; Fs = Fs[:h]+[[q+k for q in f] for f in Fs[h:]]
        b = len(s.F); s.put(V, Fs, T, U, M, line)
        if own: s.own.update(range(b, len(s.F)))
    def lathe(s, m, prof, n=16, at=(0,0,0), rot=(0,0,0), line=None, tags=None, squash=None, caps=True):
        """prof: (radius, height). Repeat a point to keep an edge hard."""
        q = squash or (lambda a, z: 1.)
        s.grid(m, [[(r*q(2*pi*k/n, z)*math.cos(2*pi*k/n), r*q(2*pi*k/n, z)*math.sin(2*pi*k/n), z) for k in range(n)] for r, z in prof], True, caps, kit.xf(at, rot), line, tags=tags)
    def cyl(s, m, r, h, at=(0,0,0), rot=(0,0,0), n=12, bevel=0., line=None, r2=None):
        r2 = r if r2 is None else r2; b = bevel; w = WEAR.get(m, m)
        if b: s.lathe(m, [(r-b, -h/2), (r, -h/2+b), (r2, h/2-b), (r2-b, h/2)], n, at, rot, line, [w, m, w])
        else: s.lathe(m, [(r, -h/2), (r2, h/2)], n, at, rot, line)
    def pipe(s, m, pts, r, n=8, sub=3, up=(0,0,1), sect=None, line=None, closed=False, twist=0.):
        """Tube along a smooth curve through pts. r: number or list; sect: outline (u,v) in units of r instead of a circle."""
        P, Q = curve(pts, r, sub, closed); R = []; u = None; N = len(P)
        for i in range(N):
            d = (P[(i+1) % N if closed else min(i+1, N-1)]-P[i-1 if closed else max(i-1, 0)]).normalized()
            if u is None: u = d.cross(Vector(up)); u = u if u.length > .01 else d.cross(Vector((1,0,0)))
            u = (u-d*u.dot(d)).normalized(); v = u.cross(d); q = Q[i]; a0 = twist*i
            sc = sect or [(math.cos(2*pi*(k+.5)/n), math.sin(2*pi*(k+.5)/n)) for k in range(n)]
            R.append([P[i]+(u*(a*math.cos(a0)-b*math.sin(a0))+v*(a*math.sin(a0)+b*math.cos(a0)))*q for a, b in sc])
        if closed: R.append(R[0])
        s.grid(m, R, True, not closed, None, line)
    def screw(s, m, at, nrm, r=.0035, h=.0016, slot=True, n=10):
        """Domed screw head with a dark slot."""
        q = Vector(nrm).to_track_quat('Z', 'Y').to_matrix().to_4x4(); M = Matrix.Translation(at) @ q @ Matrix.Rotation(s.R.random()*pi, 4, 'Z')
        s.grid(m, [[(k*r*math.cos(2*pi*i/n), k*r*math.sin(2*pi*i/n), z*h) for i in range(n)] for k, z in ((1, -.3), (1, .45), (.72, 1.))], True, True, M, False)
        if slot:
            a, b, z = r*.80, r*.16, h*1.04; s.put([(-a,-b,z),(a,-b,z),(a,b,z),(-a,b,z)], [[0,1,2,3]], 'ink_flat', [[(0,0),(.01,0),(.01,.002),(0,.002)]], M, False)
    def strokes(s, m, txt, h, M, r=None, track=.28):
        """Flat painted letters (own alphabet), lying in the XY plane of M."""
        k = h/6; r = r or h*.07; adv = [(3 if c in 'I ' else 4)*k+h*track*.6 for c in txt]; x = -(sum(adv)-h*track*.6)/2
        for c, a in zip(txt, adv):
            for ln in kit.GLYPH.get(c, []):
                for p, q in zip(ln, ln[1:]):
                    p, q = Vector((x+p[0]*k, p[1]*k-h/2, 0)), Vector((x+q[0]*k, q[1]*k-h/2, 0)); d = (q-p).normalized(); o = Vector((-d.y, d.x, 0))*r; e = d*r*.7
                    v = [p-e-o, q+e-o, q+e+o, p-e+o]; s.put(v, [[0,1,2,3]], m, [[(w.x, w.y) for w in v]], M, False)
            x += a
    def soft(s, field, lo, hi, h, tris, tag, shell=.5, base=None):
        """Surface of a distance field; tag: name or function(points) -> names."""
        V, Q = nets(field, lo, hi, h, .9); V, T_ = decimate(V, Q, tris)
        V = snap(field, V); N = grad(field, V, h*.6); c = V[T_].mean(1); tg = [tag]*len(T_) if isinstance(tag, str) else list(tag(c)); fn = np.cross(V[T_[:,1]]-V[T_[:,0]], V[T_[:,2]]-V[T_[:,0]]); U = []
        for t, n in zip(T_, fn):
            a = int(np.argmax(np.abs(n))); i, j = [q for q in range(3) if q != a]; U.append([(V[k][i], V[k][j]) for k in t])
        ch = charts(V, T_, base or field); U = [[(float(q@e1)+k*9., float(q@e2)) for q in V[t]] for t, (k, e1, e2) in zip(T_, ch)]; b = len(s.F); s.put(V.tolist(), T_.tolist(), tg, U, None, False, N.tolist()); s.own.update(range(b, len(s.F)))
        if shell: SV, ST = decimate(V, T_, int(len(T_)*shell)) if shell < 1 else (V, T_); s.shells.append((SV-grad(field, SV, h)*(.0006 if shell < 1 else 0), ST))

def curve(pts, r, sub, closed=False):
    P = [Vector(p) for p in pts]; n = len(P); Q = list(r) if isinstance(r, (list, tuple)) else [r]*n; A = []; B = []
    if sub <= 1 or n < 3: return P, Q
    for i in range(n if closed else n-1):
        g = (lambda k: P[k % n]) if closed else (lambda k: P[max(0, min(n-1, k))]); a, b, c, d = g(i-1), g(i), g(i+1), g(i+2)
        for k in range(sub):
            t = k/sub; A.append(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3)); B.append(Q[i]*(1-t)+Q[(i+1) % n]*t)
    if not closed: A.append(P[-1]); B.append(Q[-1])
    return A, B

# ---------------------------------------------------------------- soft bodies
def charts(V, T, f, dirs=None):
    """Few, large, flat patches: each triangle takes the main direction of its surroundings."""
    c = V[T].mean(1); N = grad(f, c, .004); D = np.array([d for d in [(1,0,0),(-1,0,0),(0,1,0),(0,-1,0),(0,0,1),(0,0,-1)]], F); W = np.maximum(N@D.T, 0)**3; ed = {}
    for i, t in enumerate(T):
        for a in range(3): ed.setdefault(tuple(sorted((t[a], t[a-1]))), []).append(i)
    pr = np.array([p for p in ed.values() if len(p) == 2])
    for _ in range(14): S = W.copy(); np.add.at(S, pr[:,0], W[pr[:,1]]*.8); np.add.at(S, pr[:,1], W[pr[:,0]]*.8); W = S/S.sum(1, keepdims=True).clip(1e-9)
    W = np.where(N@D.T < .05, 0, W); L = W.argmax(1); from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components as cc
    for _ in range(6):        # crumbs join their neighbours
        k = L[pr[:,0]] == L[pr[:,1]]; n, C = cc(coo_matrix((np.ones(k.sum()), (pr[k,0], pr[k,1])), (len(T),)*2), False); z = np.bincount(C)
        for a, b in pr:
            if z[C[a]] < 14 and z[C[a]] < z[C[b]]: L[a] = L[b]
            elif z[C[b]] < 14 and z[C[b]] < z[C[a]]: L[b] = L[a]
    k = L[pr[:,0]] == L[pr[:,1]]; n, C = cc(coo_matrix((np.ones(k.sum()), (pr[k,0], pr[k,1])), (len(T),)*2), False); o = []; ax = []
    for i in range(n): m = N[C == i].mean(0); m /= np.linalg.norm(m)+1e-9; e = np.cross(m, [0,0,1] if abs(m[2]) < .8 else [1,0,0]); e /= np.linalg.norm(e); ax.append((e, np.cross(m, e)))
    print('patches', n); return [(int(i), *ax[i]) for i in C]
def smin(a, b, k): h = np.maximum(k-np.abs(a-b), 0)/k; return np.minimum(a, b)-h*h*k*.25
def cone(p, a, b, ra, rb):
    a = np.asarray(a, F); ba = np.asarray(b, F)-a; t = np.clip(((p-a)@ba)/(ba@ba), 0, 1); return np.linalg.norm(p-a-t[..., None]*ba, axis=-1)-(ra+(rb-ra)*t)
def grad(f, p, h=.0006):
    p = np.asarray(p, F); g = np.stack([f(p+e)-f(p-e) for e in np.eye(3, dtype=F)*F(h)], -1); return g/np.maximum(np.linalg.norm(g, axis=-1, keepdims=True), 1e-9)
def snap(f, V, n=3):
    for _ in range(n): V = V-grad(f, V)*np.clip(f(np.asarray(V, F)), -.003, .003)[:, None]*.9
    return V
def nets(f, lo, hi, h, smooth=0.):
    """Surface nets: one point per crossed cell, one square per crossed edge."""
    ax = [np.arange(a, b+h, h, dtype=F) for a, b in zip(lo, hi)]; S = [len(a) for a in ax]; D = np.empty(S, F)
    for i in range(0, S[0], 16): D[i:i+16] = f(np.stack(np.meshgrid(ax[0][i:i+16], ax[1], ax[2], indexing='ij'), -1))
    if smooth: D = gf(D, smooth)
    I = D < 0; acc = np.zeros([q-1 for q in S]+[3], F); cnt = np.zeros([q-1 for q in S], F)
    for a in range(3):
        b, c = [q for q in range(3) if q != a]; lo_ = [slice(None)]*3; hi_ = [slice(None)]*3; lo_[a] = slice(None, -1); hi_[a] = slice(1, None); d0, d1 = D[tuple(lo_)], D[tuple(hi_)]; x = I[tuple(lo_)] != I[tuple(hi_)]; t = np.where(x, d0/np.where(x, d0-d1, 1), 0)
        for u in (0, 1):
            for v in (0, 1):
                sl = [slice(None)]*3; sl[b] = slice(u, S[b]-1+u); sl[c] = slice(v, S[c]-1+v); sl = tuple(sl); xx = x[sl]; cnt += xx; acc[..., a] += t[sl]*xx; acc[..., b] += u*xx; acc[..., c] += v*xx
    m = cnt > 0; idx = -np.ones(m.shape, int); idx[m] = np.arange(m.sum()); V = np.array(lo, F)+(np.argwhere(m)+acc[m]/cnt[m][:, None])*h; Q = []
    for a in range(3):
        b, c = (a+1) % 3, (a+2) % 3; lo_ = [slice(1, -1)]*3; hi_ = [slice(1, -1)]*3; lo_[a] = slice(None, -1); hi_[a] = slice(1, None); s0, s1 = I[tuple(lo_)], I[tuple(hi_)]
        for sg in (0, 1):
            e = np.argwhere((s0 != s1) & (s0 == bool(sg))); e[:, b] += 1; e[:, c] += 1; g = []
            for u, v in ((-1,-1),(0,-1),(0,0),(-1,0)): k = e.copy(); k[:, b] += u; k[:, c] += v; g.append(idx[k[:,0], k[:,1], k[:,2]])
            g = np.stack(g if sg else g[::-1], -1); Q.append(g)
    Q = np.concatenate(Q); from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components as cc      # only the body itself, no loose crumbs
    C = cc(coo_matrix((np.ones(len(Q)*3), (np.repeat(Q[:, 0], 3), Q[:, 1:].ravel())), (len(V),)*2), False)[1]; k = np.bincount(C).argmax(); Q = Q[C[Q[:, 0]] == k]; u, i = np.unique(Q, return_inverse=True); return V[u], i.reshape(Q.shape)
def decimate(V, Fc, n):
    me = bpy.data.meshes.new('t'); me.from_pydata(np.asarray(V).tolist(), [], np.asarray(Fc).tolist()); ob = bpy.data.objects.new('t', me); bpy.context.scene.collection.objects.link(ob)
    tot = sum(len(p.vertices)-2 for p in me.polygons); m = ob.modifiers.new('d', 'DECIMATE'); m.ratio = min(1, n/tot); m.use_collapse_triangulate = True
    dg = bpy.context.evaluated_depsgraph_get(); e = ob.evaluated_get(dg).to_mesh(); e.calc_loop_triangles(); A = np.array([v.co[:] for v in e.vertices], F); T = np.array([t.vertices[:] for t in e.loop_triangles]); bpy.data.objects.remove(ob); return A, T
def noise(p, scale, seed=0):
    """Smooth noise in space (slopes at the grid points, so no square blots), 0..1."""
    q = (np.asarray(p, F)/scale)@ROT+seed*17.31; i = np.floor(q).astype(np.int64); f = (q-i).astype(F); w = f*f*f*(f*(f*6-15)+10); o = 0
    with np.errstate(over='ignore'):
        for a in (0, 1):
            for b in (0, 1):
                for c in (0, 1):
                    h = ((i[..., 0]+a)*73856093) ^ ((i[..., 1]+b)*19349663) ^ ((i[..., 2]+c)*83492791) ^ (seed*2654435); h = (h ^ (h >> 13))*1274126177; h = h ^ (h >> 16)
                    g = ((h & 1023)-511.5)*(f[..., 0]-a)+(((h >> 10) & 1023)-511.5)*(f[..., 1]-b)+(((h >> 20) & 1023)-511.5)*(f[..., 2]-c)
                    o = o+g/512*(w[..., 0] if a else 1-w[..., 0])*(w[..., 1] if b else 1-w[..., 1])*(w[..., 2] if c else 1-w[..., 2])
    return np.clip(o*1.05+.5, 0, 1).astype(F)
ROT = np.array(Euler((.7, .4, 1.1)).to_matrix(), F)
def fbm(p, scale, o=4, seed=0):
    a = 0; w = 0
    for i in range(o): a = a+noise(p, scale/2**i, seed+i)*.6**i; w += .6**i
    return np.clip((a/w-.5)*2.0+.5, 0, 1)
class Rope:
    """Distance to a bent axis: gives distance, length along, and angle round it."""
    def __init__(s, pts, sub=6):
        P, _ = curve(pts, 0, sub); s.P = np.array([p[:] for p in P], F); d = np.diff(s.P, axis=0); s.l = np.linalg.norm(d, axis=1); s.d = d/s.l[:, None]; s.s = np.concatenate([[0], np.cumsum(s.l)]); u = np.array([0,0,1], F); s.u = []
        for q in s.d: u = u-q*(u@q); u = u/np.linalg.norm(u); s.u.append(u)
    def __call__(s, p):
        best = None
        for i in range(len(s.d)):
            q = p-s.P[i]; t = q@s.d[i]; lo = -1e9 if i == 0 else 0; hi = 1e9 if i == len(s.d)-1 else s.l[i]; t = np.clip(t, lo, hi); r = q-t[..., None]*s.d[i]; D = np.linalg.norm(r, axis=-1); w = np.cross(s.d[i], s.u[i]); a = np.arctan2(r@w, r@s.u[i])
            if best is None: best = [D, s.s[i]+t, a]
            else: k = D < best[0]; best = [np.where(k, D, best[0]), np.where(k, s.s[i]+t, best[1]), np.where(k, a, best[2])]
        return best

# ---------------------------------------------------------------- unique pictures
def tri_list(parts, tags):
    """Corner data of all faces with these tags, over several parts with offsets."""
    P = []; N = []; U = []; T = []; own = []
    for nm, off in parts:
        g = PARTS[nm]
        for fi, f in enumerate(g.F):
            if g.T[fi] in tags: P.append([g.V[i]+Vector(off) for i in f]); N.append(g.nrm[fi]); T.append(g.T[fi]); own.append((nm, fi))
    return P, N, T, own
def unwrap(P, own, margin=.002, angle=66.):
    V = []; Fs = []; key = {}
    for f, o in zip(P, own):
        g = PARTS[o[0]]; q = []
        for p, vi in zip(f, g.F[o[1]]):
            k = (o[0], vi)
            if k not in key: key[k] = len(V); V.append(p[:])
            q.append(key[k])
        Fs.append(q)
    me = bpy.data.meshes.new('uw'); me.from_pydata(V, [], Fs); ob = bpy.data.objects.new('uw', me); bpy.context.scene.collection.objects.link(ob); assert len(me.polygons) == len(Fs)
    bpy.ops.object.select_all(action='DESELECT'); bpy.context.view_layer.objects.active = ob; ob.select_set(True); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='DESELECT'); bpy.ops.object.mode_set(mode='OBJECT'); uv = me.uv_layers.new(name='u'); hard = [o[1] not in PARTS[o[0]].own for o in own]
    for p, hd, o in zip(me.polygons, hard, own):
        p.select = hd; q = PARTS[o[0]].U[o[1]]
        for li, w in zip(p.loop_indices, q): uv.data[li].uv = (w[0]+40*PARTS[o[0]].pc[o[1]], w[1])
    bpy.ops.object.mode_set(mode='EDIT')
    if any(hard): bpy.ops.uv.smart_project(angle_limit=math.radians(angle), island_margin=margin, correct_aspect=False, scale_to_bounds=False)
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(margin=margin, rotate=True); bpy.ops.object.mode_set(mode='OBJECT')
    uv = me.uv_layers.active.data; O = [[tuple(uv[li].uv) for li in p.loop_indices] for p in me.polygons]; bpy.data.objects.remove(ob); return O
class Atlas:
    """Draws one picture set for all given parts. After creation: per picture point p (place), n (direction), tag id, near-corner darkness, distance to hard edges."""
    def __init__(s, name, parts, tags, size=2048, occl=(), margin=.002, ao=.03, rays=14, step=.0004):
        s.name = name; s.N = size; s.tags = list(tags); P, N, T, own = tri_list(parts, tags); U = unwrap(P, own, margin); s.p = np.zeros((size, size, 3), F); s.n = np.zeros((size, size, 3), F); s.t = -np.ones((size, size), int); s.own = -np.ones((size, size), int); s.fi = -np.ones((size, size), int); s.fc = np.array([np.mean([q[:] for q in f], 0) for f in P], F); s.fr = np.array([max((Vector(q)-Vector(c)).length for q in f) for f, c in zip(P, s.fc)], F); a3 = au = 0.
        for k, (f, nn, uv, o) in enumerate(zip(P, N, U, own)):
            PARTS[o[0]].U[o[1]] = uv; ti = s.tags.index(T[k]); A = np.array([q[:] for q in f], F); B = np.array([q[:] for q in nn], F); W = np.array(uv, F)*size-.5
            for j in range(1, len(f)-1):
                ix = [0, j, j+1]; a, b, c = W[ix]; d = (b[0]-a[0])*(c[1]-a[1])-(c[0]-a[0])*(b[1]-a[1]); a3 += np.linalg.norm(np.cross(A[j]-A[0], A[j+1]-A[0])); au += abs(d)
                if abs(d) < 1e-6: continue
                x0, y0 = np.floor(np.minimum(np.minimum(a, b), c)).astype(int)-1; x1, y1 = np.ceil(np.maximum(np.maximum(a, b), c)).astype(int)+2; x0, y0 = max(x0, 0), max(y0, 0); X, Y = np.meshgrid(np.arange(x0, min(x1, size)), np.arange(y0, min(y1, size)))
                w1 = ((X-a[0])*(c[1]-a[1])-(c[0]-a[0])*(Y-a[1]))/d; w2 = ((b[0]-a[0])*(Y-a[1])-(X-a[0])*(b[1]-a[1]))/d; w0 = 1-w1-w2; e = -.02; m = (w0 >= e) & (w1 >= e) & (w2 >= e)
                if not m.any(): continue
                w = np.stack([w0, w1, w2], -1)[m]; yy, xx = Y[m], X[m]; s.p[yy, xx] = w@A[ix]; s.n[yy, xx] = w@B[ix]; s.t[yy, xx] = ti; s.fi[yy, xx] = k; s.own[yy, xx] = [q[0] for q in parts].index(o[0])
        s.mpp = math.sqrt(a3/au); s.on = s.t >= 0; s.n /= np.maximum(np.linalg.norm(s.n, axis=-1, keepdims=True), 1e-6); print(f'{name}: {s.on.mean():.0%} filled, {s.mpp*1000:.3f} mm per point', flush=True)
        # hard outer edges -> wear
        E = []
        for nm, off in parts:
            g = PARTS[nm]; ed = {}
            for fi, f in enumerate(g.F):
                if g.T[fi] not in tags or g.CN.get(f[0]): continue
                for i in range(len(f)): ed.setdefault(tuple(sorted((f[i], f[i-1]))), []).append(fi)
            for (i, j), fs in ed.items():
                if len(fs) != 2: continue
                n0, n1 = g.fn[fs[0]], g.fn[fs[1]]; c0 = sum((g.V[q] for q in g.F[fs[0]]), Vector((0,0,0)))/len(g.F[fs[0]]); c1 = sum((g.V[q] for q in g.F[fs[1]]), Vector((0,0,0)))/len(g.F[fs[1]])
                if n0.angle(n1, 0) > .5 and (c1-c0).dot(n0) < 0:
                    a, b = g.V[i]+Vector(off), g.V[j]+Vector(off); k = max(1, int((b-a).length/step)); E += [(a+(b-a)*q/k)[:] for q in range(k+1)]
        s.edge = np.full((size, size), 1., F)
        if E: s.edge[s.on] = cKDTree(np.array(E, F)).query(s.p[s.on], distance_upper_bound=.02, workers=2)[0].clip(0, 1)
        s.ao = np.ones((size, size), F); s._ao(parts, occl, ao, rays); near = distance_transform_edt(~s.on, return_indices=True)[1]; s.fill = lambda a: a[near[0], near[1]]
    def _ao(s, parts, occl, dist, rays):
        global _B, _D; V = []; Fc = []
        for nm, off in list(parts)+list(occl): g = PARTS[nm]; b = len(V); V += [(v+Vector(off))[:] for v in g.V]; Fc += [[b+i for i in f] for f in g.F]
        _B = BVHTree.FromPolygons(V, Fc); r = random.Random(2); _D = []
        while len(_D) < rays:
            d = Vector([r.gauss(0, 1) for _ in range(3)])
            if d.length > .1: _D.append(d.normalized())
        h = 2; on = s.on[::h, ::h]; P = s.p[::h, ::h][on]; N = s.n[::h, ::h][on]; from multiprocessing import get_context; k = max(1, len(P)//24)
        with get_context('fork').Pool(3) as po: o = np.concatenate(po.map(_aojob, [(P[i:i+k], N[i:i+k], dist) for i in range(0, len(P), k)]))
        a = np.ones(on.shape, F); a[on] = o; m = gf(on.astype(F), 1.2); a = np.where(on, gf(np.where(on, a, 0), 1.2)/np.maximum(m, .05), 1); near = distance_transform_edt(~on, return_indices=True)[1]; s.ao = zoom(a[near[0], near[1]], h, order=1)[:s.N, :s.N]
    def write(s, c, H, rough, ink, gain=1., edge_ink=1.):
        """c: colour, H: height in metres. Same conventions as save() in make_textures.py."""
        fl = s.fill; c, H, rough, ink = fl(c), fl(H), fl(rough), fl(ink); px = s.mpp; gx = (np.roll(H, -1, 1)-np.roll(H, 1, 1))/(2*px); gy = (np.roll(H, -1, 0)-np.roll(H, 1, 0))/(2*px)
        W = gf(s.on.astype(F), 1); edge = W < .98; gx = np.where(edge, 0, gx); gy = np.where(edge, 0, gy); k = .0012/px
        cav = np.clip((gf(H, k)-H)/.00055, 0, 1)+np.clip((gf(H, k*4)-H)/.0016, 0, 1)*.6; cav = np.where(edge, 0, cav); top = np.clip((H-gf(H, k*1.5))/.0009, 0, 1)*(~edge)
        c = c*(1-np.clip(cav, 0, 1)*.5)[..., None]*(1+top*.45)[..., None]*(.55+.45*fl(s.ao))[..., None]; ink = np.maximum(ink, sm(.45, 1.0, cav*gain)*.85)
        A = np.dstack([np.clip(c, 0, 1), np.clip(ink, 0, 1)]); B = np.dstack([.5-gx*.25, .5+gy*.25, rough, .5+0*H]); from PIL import Image; d = os.path.join(kit.OUT, 'tex'); os.makedirs(d, exist_ok=True)
        for q, a in (('a', A), ('n', B)): Image.fromarray((np.clip(a, 0, 1)*255).astype('u1'), 'RGBA').save(f'{d}/{s.name}_{q}.png', compress_level=3)
        settings(s.name, True)
        print(s.name, 'drawn', flush=True)
def settings(name, fine=False):
    """Import settings beside the pictures. Godot's 'fix alpha border' must be off: the ink lives in the alpha channel, and where there is
    no ink that step replaces the colour by its neighbours, which leaves square blots. fine: better packing, for what is close to the eye."""
    for q in 'an':
        i = os.path.join(kit.OUT, 'tex', f'{name}_{q}.png.import'); t = open(i).read() if os.path.exists(i) else ''
        if 'fix_alpha_border=false' not in t: open(i, 'w').write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=2\ncompress/high_quality=%s\nmipmaps/generate=true\nprocess/fix_alpha_border=false\ndetect_3d/compress_to=0\n' % str(fine).lower())
def _aojob(a):
    P, N, dist = a; o = np.empty(len(P), F)
    for i in range(len(P)):
        n = Vector(N[i]); p = Vector(P[i])+n*.0006; h = w = 0.
        for d in _D:
            k = d.dot(n); q = d if k > 0 else -d; k = abs(k); w += k; r = _B.ray_cast(p, q, dist)
            if r[0] is not None: h += k*(1-r[3]/dist)**.5
        o[i] = 1-h/w
    return o

# ---------------------------------------------------------------- finishing
def normals(g):
    """Direction per face corner: broad faces win, so flat stays flat and bevels round off softly."""
    g.fn = []; ar = []
    for f in g.F:
        n = Vector((0,0,0)); o = g.V[f[0]]
        for k in range(1, len(f)-1): n += (g.V[f[k]]-o).cross(g.V[f[k+1]]-o)
        ar.append(n.length); g.fn.append(n.normalized() if n.length > 1e-14 else Vector((0,0,1)))
    at = {}
    for i, f in enumerate(g.F):
        for v in f: at.setdefault((g.pc[i], tuple(round(q, 5) for q in g.V[v])), []).append(i)
    g.nrm = []
    for i, f in enumerate(g.F):
        r = []
        for v in f:
            if v in g.CN: r.append(g.CN[v]); continue
            n = Vector((0,0,0))
            for j in at[(g.pc[i], tuple(round(q, 5) for q in g.V[v]))]:
                if g.fn[j].angle(g.fn[i], 0) < g.ang[i]: n += g.fn[j]*ar[j]
            r.append(n.normalized() if n.length > 1e-14 else g.fn[i])
        g.nrm.append(r)
def finish(groups, atlases=(), rename=None):
    """groups: [([(part, offset)...], reach of the corner darkness)]. Makes Blender objects with outline shells."""
    rename = rename or {}
    for parts, dist in groups:
        V = []; Fc = []
        for nm, off in parts: g = PARTS[nm]; b = len(V); V += [(v+Vector(off))[:] for v in g.V]; Fc += [[b+i for i in f] for f in g.F]
        t = BVHTree.FromPolygons(V, Fc); r = random.Random(1); D = []
        while len(D) < 26:
            d = Vector([r.gauss(0, 1) for _ in range(3)])
            if d.length > .1: D.append(d.normalized())
        for nm, off in parts:
            g = PARTS[nm]; off = Vector(off); memo = {}; cols = []
            for f, nn in zip(g.F, g.nrm):
                c = sum((g.V[i] for i in f), Vector((0,0,0)))/len(f)
                for v, n in zip(f, nn):
                    k = (v, round(n.x, 1), round(n.y, 1), round(n.z, 1)); a = memo.get(k)
                    if a is None:
                        o = g.V[v]+(c-g.V[v])*.06+n*min(.004, dist*.03)+off; h = w = 0.
                        for d in D:
                            q = d.dot(n); e = d if q > 0 else -d; q = abs(q); w += q; z = t.ray_cast(o, e, dist)
                            if z[0] is not None: h += q*(1-z[3]/dist)**.5
                        a = memo[k] = max(0., 1-h/w*1.15)
                    cols += [a, a, a, 1.]
            _object(g, cols, rename)
def _object(g, cols, rename):
    me = bpy.data.meshes.new(g.name); me.from_pydata([v[:] for v in g.V], [], g.F); names = []
    for i, p in enumerate(me.polygons):
        m = rename.get(g.T[i], g.T[i])
        if m not in names: names.append(m); me.materials.append(kit.mat(m))
        p.material_index = names.index(m); p.use_smooth = True
    assert len(me.polygons) == len(g.F); uv = me.uv_layers.new(name='UVMap').data; k = 0
    for u in g.U:
        for q in u: uv[k].uv = q; k += 1
    at = me.color_attributes.new('ao', 'BYTE_COLOR', 'CORNER'); me.color_attributes.active_color = at; at.data.foreach_set('color', cols); me.normals_split_custom_set([n[:] for r in g.nrm for n in r]); me.update()
    ob = bpy.data.objects.new(g.name, me); bpy.context.scene.collection.objects.link(ob); vis = sum(len(f)-2 for f in g.F)
    bm = bmesh.new(); vs = {}
    def add(v): 
        k = tuple(round(q, 5) for q in v)
        if k not in vs: vs[k] = bm.verts.new(v)
        return vs[k]
    for i, f in enumerate(g.F):
        if g.line[i] and not g.T[i].startswith('glow'):
            q = [add(g.V[j]) for j in f]
            try: bm.faces.new(q)
            except ValueError: pass
    for SV, ST in g.shells:
        b = [bm.verts.new(v) for v in SV.tolist()]
        for t in ST.tolist():
            try: bm.faces.new([b[i] for i in t])
            except ValueError: pass
    n = 0
    if bm.faces:
        for f in bm.faces: f.smooth = True
        ml = bpy.data.meshes.new(g.name+'_line'); bm.to_mesh(ml); ml.materials.append(kit.mat('outline')); bpy.context.scene.collection.objects.link(bpy.data.objects.new(ml.name, ml)); n = sum(len(p.vertices)-2 for p in ml.polygons)
    bm.free(); COUNT[g.name] = (vis, n)
COUNT = {}

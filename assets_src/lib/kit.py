"""Shared modelling helpers. Metres, Z up in Blender; the exporter turns it into Y up.
Every object gets a dark shell with smooth normals (material 'outline'); the game pushes it outward."""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
OUT = os.path.join(ROOT, 'game', 'assets')

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(name):
    return bpy.data.materials.get(name) or bpy.data.materials.new(name)

class Part:
    """Collects bevelled pieces in one mesh; each face has a material name, each vertex a bone."""
    def __init__(s, name):
        s.name, s.bm, s.mats = name, bmesh.new(), []
        s.bone = None; s.layer = s.bm.verts.layers.int.new('piece'); s.pieces = []; s.frame = Matrix()
    def _mi(s, m):
        if m not in s.mats: s.mats.append(m)
        return s.mats.index(m)
    def _add(s, bm, m, M=None, bevel=0.0, seg=1, fix=True):
        if bevel:
            es = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > 0.5]
            bmesh.ops.bevel(bm, geom=es, offset=bevel, segments=seg, affect='EDGES', clamp_overlap=True)
        if fix: bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.transform(s.frame @ M if M else s.frame)
        mi = s._mi(m); bi = len(s.pieces); s.pieces.append(s.bone)   # bone name, or function(position) -> {bone: weight}
        vs = {}
        for v in bm.verts:
            n = s.bm.verts.new(v.co); n[s.layer] = bi; vs[v] = n
        for f in bm.faces:
            try: nf = s.bm.faces.new([vs[v] for v in f.verts])
            except ValueError: continue
            nf.material_index = mi
        bm.free()
    def box(s, m, size, at=(0,0,0), rot=(0,0,0), bevel=0.01, taper=1.0, seg=1):
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
        for v in bm.verts:
            k = taper if v.co.z > 0 else 1
            v.co = Vector((v.co.x*size[0]*k, v.co.y*size[1]*k, v.co.z*size[2]))
        s._add(bm, m, xf(at, rot), bevel, seg)
    def cyl(s, m, r, h, at=(0,0,0), rot=(0,0,0), n=12, r2=None, bevel=0.0):
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=n, radius1=r, radius2=r if r2 is None else r2, depth=h)
        s._add(bm, m, xf(at, rot), bevel)
    def tube(s, m, a, b, r, n=8, r2=None):
        a, b = Vector(a), Vector(b); d = b-a
        M = Matrix.Translation((a+b)/2) @ d.to_track_quat('Z','Y').to_matrix().to_4x4()
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=n, radius1=r, radius2=r if r2 is None else r2, depth=d.length)
        s._add(bm, m, M)
    def path(s, m, pts, r, n=8):
        for a, b in zip(pts, pts[1:]): s.tube(m, a, b, r, n)
    def poly(s, m, pts, depth, at=(0,0,0), rot=(0,0,0), bevel=0.0):
        """2D outline in XZ extruded along Y."""
        bm = bmesh.new()
        f = bm.faces.new([bm.verts.new((x, -depth/2, z)) for x, z in pts])
        r = bmesh.ops.extrude_face_region(bm, geom=[f])
        for v in r['geom']:
            if isinstance(v, bmesh.types.BMVert): v.co.y += depth
        s._add(bm, m, xf(at, rot), bevel)
    def lathe(s, m, prof, n=16, at=(0,0,0), rot=(0,0,0)):
        bm = bmesh.new(); rings = []
        for r, z in prof:
            rings.append([bm.verts.new((r*math.cos(2*math.pi*i/n), r*math.sin(2*math.pi*i/n), z)) for i in range(n)])
        for a, b in zip(rings, rings[1:]):
            for i in range(n): bm.faces.new((a[i], a[(i+1)%n], b[(i+1)%n], b[i]))
        bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1])
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        s._add(bm, m, xf(at, rot))
    def loft(s, m, rings, n=12, sq=1.0, bevel=0.0):
        """Rings of (x, y, z, rx, ry), stacked in Z. sq < 1 makes the section squarer."""
        bm = bmesh.new(); L = []
        se = lambda c: math.copysign(abs(c)**sq, c)
        for x, y, z, rx, ry in rings:
            L.append([bm.verts.new((x+rx*se(math.cos(2*math.pi*(i+.5)/n)), y+ry*se(math.sin(2*math.pi*(i+.5)/n)), z)) for i in range(n)])
        for a, b in zip(L, L[1:]):
            for i in range(n): bm.faces.new((a[i], a[(i+1)%n], b[(i+1)%n], b[i]))
        bm.faces.new(L[0][::-1]); bm.faces.new(L[-1]); s._add(bm, m, None, bevel)
    def limb(s, m, pts, n=8, up=(0,1,0)):
        """Bent tube: pts of (x, y, z, r, flat). Rings follow the direction."""
        bm = bmesh.new(); L = []; P = [Vector(q[:3]) for q in pts]
        for i, q in enumerate(pts):
            d = (P[min(i+1,len(P)-1)]-P[max(i-1,0)]).normalized(); u = d.cross(Vector(up)).normalized(); v = u.cross(d)
            r = q[3]; fl = q[4] if len(q) > 4 else 1
            L.append([bm.verts.new(P[i]+u*r*math.cos(2*math.pi*(k+.5)/n)+v*r*fl*math.sin(2*math.pi*(k+.5)/n)) for k in range(n)])
        for a, b in zip(L, L[1:]):
            for i in range(n): bm.faces.new((a[i], a[(i+1)%n], b[(i+1)%n], b[i]))
        bm.faces.new(L[0][::-1]); bm.faces.new(L[-1]); s._add(bm, m)
    def wall(s, m, w, z0, z1, holes, depth=.22, reveal=None):
        """Front wall in the XZ plane facing -Y, with real openings and their inner sides. holes: (x0, x1, z0, z1)"""
        us = sorted({-w/2, w/2, *[h[0] for h in holes], *[h[1] for h in holes]})
        zs = sorted({z0, z1, *[h[2] for h in holes], *[h[3] for h in holes]}); us = fine(us); zs = fine(zs)
        bm = bmesh.new(); V = {}
        def v(x, y, z):
            k = (round(x,4), y, round(z,4))
            if k not in V: V[k] = bm.verts.new((x, y, z))
            return V[k]
        inside = lambda x, z: any(a < x < b and c < z < d for a, b, c, d in holes)
        for a, b in zip(us, us[1:]):
            for c, d in zip(zs, zs[1:]):
                if not inside((a+b)/2, (c+d)/2): bm.faces.new((v(a,0,c), v(b,0,c), v(b,0,d), v(a,0,d)))
        s._add(bm, m, fix=False)
        bm = bmesh.new()
        for a, b, c, d in holes:
            f = [bm.verts.new(p) for p in ((a,0,c),(b,0,c),(b,0,d),(a,0,d))]; r = [bm.verts.new((q.co.x, depth, q.co.z)) for q in f]
            for i in range(4): j = (i+1)%4; bm.faces.new((f[j], f[i], r[i], r[j]))
        s._add(bm, reveal or m, fix=False)
    def quad(s, m, x0, x1, z0, z1, y=0):
        bm = bmesh.new(); bm.faces.new([bm.verts.new(p) for p in ((x0,y,z0),(x1,y,z0),(x1,y,z1),(x0,y,z1))])
        s._add(bm, m, fix=False)
    def text(s, m, txt, h, at, r=None, tube=False, track=.28):
        """Own stroke alphabet: round neon tube or flat painted strokes. Centred on x."""
        k = h/6; r = r or h*.07; adv = [ (3 if c in 'I ' else 4)*k + h*track*.6 for c in txt]; x = at[0]-(sum(adv)-h*track*.6)/2
        for c, a in zip(txt, adv):
            for line in GLYPH.get(c, []):
                pts = [(x+px*k, at[1], at[2]+pz*k) for px, pz in line]
                for p, q in zip(pts, pts[1:]):
                    if tube: s.tube(m, p, q, r, 6)
                    else:
                        d = Vector(q)-Vector(p); L = d.length
                        s.box(m, (L+2*r, .03, 2*r), tuple((Vector(p)+Vector(q))/2), (0, -math.atan2(d.z, d.x), 0), 0)
            x += a
    def build(s, arm=None, outline=True, smooth_angle=0.6):
        obs = []
        for shell in ([False, True] if outline else [False]):
            bm = s.bm.copy()
            if shell:
                bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
                skip = [i for i, m in enumerate(s.mats) if m.startswith(('glow', 'glass', 'ground', 'decal'))]
                bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index in skip], context='FACES')
                if not bm.faces: continue
            me = bpy.data.meshes.new(s.name + ('_line' if shell else ''))
            lay = bm.verts.layers.int['piece']
            bm.verts.index_update(); groups = [(v.index, v[lay]) for v in bm.verts]
            if not shell: 
                for e in bm.edges: e.smooth = len(e.link_faces)==2 and e.calc_face_angle(0) < smooth_angle
            for f in bm.faces: f.smooth = True
            if shell:
                for f in bm.faces: f.material_index = 0
            bm.to_mesh(me); bm.free()
            for m in (['outline'] if shell else s.mats): me.materials.append(mat(m))
            ob = bpy.data.objects.new(me.name, me); bpy.context.scene.collection.objects.link(ob)
            if not shell: box_uv(me)
            if arm:
                vg = {}
                for v, k in groups:
                    b = s.pieces[k]
                    ws = b(me.vertices[v].co) if callable(b) else {b: 1.0}
                    for n, w in ws.items():
                        if n not in vg: vg[n] = ob.vertex_groups.new(name=n)
                        vg[n].add([v], w, 'REPLACE')
                ob.parent = arm; ob.modifiers.new('arm', 'ARMATURE').object = arm
            obs.append(ob)
        s.bm.free(); shade([o for o in obs if not o.name.endswith('_line')]); return obs

def fine(a, step=.7):
    """Extra cuts so corner shading has somewhere to live."""
    o = []
    for p, q in zip(a, a[1:]): n = max(1, round((q-p)/step)); o += [p+(q-p)*i/n for i in range(n)]
    return o+[a[-1]]

def xf(at, rot):
    from mathutils import Euler
    return Matrix.Translation(at) @ Euler(rot).to_matrix().to_4x4()

def box_uv(me):
    """UVs in metres, projected from the main direction of each face."""
    uv = me.uv_layers.new(name='UVMap').data
    for p in me.polygons:
        n = p.normal; ax = max(range(3), key=lambda i: abs(n[i]))
        for li in p.loop_indices:
            c = me.vertices[me.loops[li].vertex_index].co
            uv[li].uv = (c.y, c.z) if ax == 0 else ((c.x, c.z) if ax == 1 else (c.x, c.y))

def armature(name, bones):
    """bones: {name: (head, tail, parent)}"""
    a = bpy.data.armatures.new(name); ob = bpy.data.objects.new(name, a)
    bpy.context.scene.collection.objects.link(ob); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode='EDIT')
    for n, (h, t, p) in bones.items():
        b = a.edit_bones.new(n); b.head, b.tail = h, t; b.roll = 0
        if p: b.parent = a.edit_bones[p]
    bpy.ops.object.mode_set(mode='OBJECT')
    for pb in ob.pose.bones: pb.rotation_mode = 'XYZ'
    return ob

def export(name):
    os.makedirs(OUT, exist_ok=True)
    if ALL: bake_ao(); ALL.clear()
    p = os.path.join(OUT, name + '.glb')
    bpy.ops.export_scene.gltf(filepath=p, export_format='GLB', export_yup=True, export_apply=False,
        export_animations=True, export_animation_mode='ACTIONS', export_materials='EXPORT', export_vertex_color='ACTIVE', export_active_vertex_color_when_no_material=True, export_force_sampling=True)
    tris = sum(len(q.vertices)-2 for o in bpy.data.objects if o.type == 'MESH' for q in o.data.polygons)
    print(f'{name}: {tris} triangles including outline shell, {os.path.getsize(p)//1024} KB')

ALL = []
def shade(obs): ALL.extend(obs)
def bake_ao(dist=.55, rays=20):
    """Darkness of corners, measured with rays between all objects, stored per vertex."""
    from mathutils.bvhtree import BVHTree
    import random
    r = random.Random(1); V, F, own = [], [], []
    for o in ALL:
        n = len(V); V += [v.co[:] for v in o.data.vertices]; F += [[n+i for i in p.vertices] for p in o.data.polygons]
    t = BVHTree.FromPolygons(V, F); D = []
    while len(D) < rays:
        d = Vector((r.gauss(0,1), r.gauss(0,1), r.gauss(0,1))); 
        if d.length > .01: D.append(d.normalized())
    for o in ALL:
        me = o.data; at = me.color_attributes.new('ao', 'BYTE_COLOR', 'CORNER'); me.color_attributes.active_color = at; memo = {}; cn = me.corner_normals; vals = [1.0]*(4*len(me.loops))
        for p in me.polygons:
            c = p.center
            for li in p.loop_indices:
                vi = me.loops[li].vertex_index; n = p.normal; key = (vi, round(n.x,1), round(n.y,1), round(n.z,1)); a = memo.get(key)
                if a is None:
                    co = me.vertices[vi].co; o0 = co+(c-co)*.04+n*.006; hit = 0.; w = 0.
                    for d in D:
                        k = d.dot(n); q = d if k > 0 else -d; k = abs(k); h = t.ray_cast(o0, q, dist); w += k
                        if h[0] is not None: hit += k*(1-h[3]/dist)**.5
                    a = memo[key] = (1-min(1, hit/w*1.25))
                vals[4*li:4*li+3] = [a, a, a]
        at.data.foreach_set('color', vals)
GLYPH = {
 'A': [[(0,0),(0,4),(2,6),(4,4),(4,0)],[(0,2.4),(4,2.4)]], 'B': [[(0,0),(0,6),(3,6),(4,5),(4,4),(3,3.2),(0,3.2)],[(3,3.2),(4,2.2),(4,1),(3,0),(0,0)]],
 'C': [[(4,5),(3,6),(1,6),(0,5),(0,1),(1,0),(3,0),(4,1)]], 'D': [[(0,0),(0,6),(2.6,6),(4,4.6),(4,1.4),(2.6,0),(0,0)]],
 'E': [[(4,6),(0,6),(0,0),(4,0)],[(0,3.2),(3,3.2)]], 'F': [[(4,6),(0,6),(0,0)],[(0,3.2),(3,3.2)]],
 'G': [[(4,5),(3,6),(1,6),(0,5),(0,1),(1,0),(4,0),(4,2.8),(2.4,2.8)]], 'H': [[(0,0),(0,6)],[(4,0),(4,6)],[(0,3.2),(4,3.2)]],
 'I': [[(1.5,0),(1.5,6)]], 'K': [[(0,0),(0,6)],[(4,6),(0,2.8)],[(1.4,3.9),(4,0)]], 'L': [[(0,6),(0,0),(4,0)]],
 'M': [[(0,0),(0,6),(2,3.4),(4,6),(4,0)]], 'N': [[(0,0),(0,6),(4,0),(4,6)]], 'O': [[(1,0),(0,1),(0,5),(1,6),(3,6),(4,5),(4,1),(3,0),(1,0)]],
 'P': [[(0,0),(0,6),(3,6),(4,5),(4,3.8),(3,2.8),(0,2.8)]], 'Q': [[(1,0),(0,1),(0,5),(1,6),(3,6),(4,5),(4,1),(3,0),(1,0)],[(2.5,1.6),(4.2,-.4)]],
 'R': [[(0,0),(0,6),(3,6),(4,5),(4,3.8),(3,2.8),(0,2.8)],[(2,2.8),(4,0)]], 'S': [[(4,5),(3,6),(1,6),(0,5),(0,4),(1,3.2),(3,2.8),(4,2),(4,1),(3,0),(1,0),(0,1)]],
 'T': [[(0,6),(4,6)],[(2,6),(2,0)]], 'U': [[(0,6),(0,1),(1,0),(3,0),(4,1),(4,6)]], 'V': [[(0,6),(2,0),(4,6)]], 'W': [[(0,6),(1,0),(2,3.4),(3,0),(4,6)]],
 'X': [[(0,0),(4,6)],[(0,6),(4,0)]], 'Y': [[(0,6),(2,3),(4,6)],[(2,3),(2,0)]], 'Z': [[(0,6),(4,6),(0,0),(4,0)]], '&': [[(4,0),(1,4.6),(1.6,6),(2.8,5),(0,2),(1,0),(2.4,0),(4,2.4)]],
}

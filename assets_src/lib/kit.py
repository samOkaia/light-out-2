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
        s.bone = None; s.layer = s.bm.verts.layers.int.new('bone'); s.bones = []
    def _mi(s, m):
        if m not in s.mats: s.mats.append(m)
        return s.mats.index(m)
    def _add(s, bm, m, M=None, bevel=0.0, seg=1):
        if bevel:
            es = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > 0.5]
            bmesh.ops.bevel(bm, geom=es, offset=bevel, segments=seg, affect='EDGES', clamp_overlap=True)
        if M: bm.transform(M)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        mi = s._mi(m); bi = -1
        if s.bone:
            if s.bone not in s.bones: s.bones.append(s.bone)
            bi = s.bones.index(s.bone)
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
            lay = bm.verts.layers.int['bone']
            groups = [(v.index, v[lay]) for v in bm.verts] if arm else []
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
                for i, b in enumerate(s.bones):
                    g = ob.vertex_groups.new(name=b); g.add([v for v, k in groups if k == i], 1.0, 'REPLACE')
                ob.parent = arm; ob.modifiers.new('arm', 'ARMATURE').object = arm
            obs.append(ob)
        s.bm.free(); return obs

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
    p = os.path.join(OUT, name + '.glb')
    bpy.ops.export_scene.gltf(filepath=p, export_format='GLB', export_yup=True, export_apply=False,
        export_animations=True, export_animation_mode='ACTIONS', export_materials='EXPORT', export_force_sampling=True)
    tris = sum(len(q.vertices)-2 for o in bpy.data.objects if o.type == 'MESH' for q in o.data.polygons)
    print(f'{name}: {tris} triangles including outline shell, {os.path.getsize(p)//1024} KB')

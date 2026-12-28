"""The seven other kinds of Noonday (docs/FOES.md), from the OpenGame character database like the crew of make_cast.py.
The files may NOT be passed on, changed or not: never commit them.
Downloads a character, straightens his hands, gives him our 16-bone skeleton and our inked surface, and paints him for Noonday.
    /opt/bl/bin/python assets_src/make_foes.py [kinds]"""
import sys, os, math, json, struct, io; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_cast import fetch, MAP, bone, OUT
import kit, bpy, bmesh, numpy as np
import foe_paint, foe_parts
from mathutils import Matrix, Vector, Euler, Quaternion
pi = math.pi
# kind: [character, size (1.05 = as tall as the crew)]
FOES = {'glazier': ['sorel-relay-of-glasshouse', 1.05], 'bulwark': ['rhea-bracket', 1.06], 'lineman': ['ragnhild-solvang', 1.05], 'fuseman': ['hendra-wijaya', 1.07],
    'ticker': ['obsidian-mecha-scout-unit7', 1.0], 'stoker': ['viktor-draganov', 1.05*1.18], 'foreman': ['neeraj-dahiya', 1.05*1.08]}
TRIS = 21000

def joints(arm, S): return {b.name.split(':')[-1]: S @ arm.matrix_world @ b.head for b in arm.pose.bones}
def frame(d, pole): d = d.normalized(); x = d.cross(pole).normalized(); return Matrix((x, d, x.cross(d))).transposed()

def fingers(arm, ob):
    """Some characters have stiff mittens: every point of the hand goes to the finger bone it lies on, so the hand can close."""
    B = {b.name.split(':')[-1]: b for b in arm.data.bones}; M = arm.matrix_world.inverted() @ ob.matrix_world; near = lambda p, a, b: (p-(a+(b-a)*max(0, min(1, (p-a).dot(b-a)/max((b-a).length_squared, 1e-9))))).length
    for s in ('Left', 'Right'):
        vg = {g.index: g.name.split(':')[-1] for g in ob.vertex_groups}; H = [g for g in ob.vertex_groups if g.name.split(':')[-1] == s+'Hand'][0]; pre = H.name[:-len(s+'Hand')]
        got = sum(g.weight for v in ob.data.vertices for g in v.groups if vg[g.group].startswith(s+'Hand') and vg[g.group] != s+'Hand')
        if got > 20: continue
        h = B[s+'Hand'].head_local; k = B[s+'HandMiddle1'].head_local-h; L = k.length; k = k.normalized(); seg = [(n, B[n].head_local, B[n].tail_local) for n in B if n.startswith(s+'Hand') and n[-1] in '123']; th = [q for q in seg if 'Thumb' in q[0]]; fi = [q for q in seg if 'Thumb' not in q[0]]; count = 0
        for v in ob.data.vertices:
            if not any(g.group == H.index and g.weight > .5 for g in v.groups): continue
            p = M @ v.co; t = (p-h).dot(k)/L; a = min(th, key=lambda q: near(p, q[1], q[2])); b = min(fi, key=lambda q: near(p, q[1], q[2])); palm = near(p, h, B[s+'HandMiddle1'].head_local)
            to = a[0] if near(p, a[1], a[2]) < min(palm*.75, near(p, b[1], b[2])*.9) else b[0] if t > .97 else None
            if not to: continue
            g = ob.vertex_groups.get(pre+to) or ob.vertex_groups.new(name=pre+to); H.remove([v.index]); w = min(1, (t-.97)/.12) if to[-1] == '1' and 'Thumb' not in to else 1; g.add([v.index], w, 'REPLACE'); H.add([v.index], 1-w, 'REPLACE') if w < 1 else None; count += 1
        print('   fingers', s, count)

def pose(arm):
    """Fingers close round a grip; the hands are laid straight: pointing out and down a little, thumbs forward, as body.gd expects of a resting hand."""
    pb = {b.name.split(':')[-1]: b for b in arm.pose.bones}; up = bpy.context.view_layer.update
    for s in ('Left', 'Right'):
        h = pb[s+'Hand']; d = (pb[s+'HandMiddle1'].head-h.head).normalized(); W = arm.matrix_world.to_3x3(); d = (W @ d).normalized(); t = W @ (pb[s+'HandIndex1'].head-pb[s+'HandPinky1'].head)
        to = d.copy(); m = math.hypot(d.x, d.y)
        if d.z < -.58: to = Vector((d.x/m*.8146, d.y/m*.8146, -.58))
        to = Vector((to.x, to.y*.35, to.z)).normalized()
        R = frame(to, Vector((0, -1, 0))) @ frame(d, t).inverted(); R = W.inverted() @ R @ W; q = R.to_quaternion()
        if q.angle > math.radians(50): q = Quaternion(q.axis, math.radians(50))
        print('   hand', s, 'turned', round(math.degrees(q.angle), 1)); M = h.matrix.copy(); h.matrix = Matrix.Translation(M.translation) @ q.to_matrix().to_4x4() @ Matrix.Translation(-M.translation) @ M; up()
    for n, b in pb.items():
        if 'Hand' in n and n[-1] in '123':
            k = int(n[-1])-1; b.rotation_mode = 'XYZ'; b.rotation_euler = Euler((math.radians(((52, 62, 40) if 'Thumb' not in n else (18, 24, 20))[k]), 0, 0))
    up()

def thin(o, tris):
    t = sum(len(p.vertices)-2 for p in o.data.polygons); m = o.modifiers.new('d', 'DECIMATE'); m.ratio = min(1, tris/t); bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier='d')

def hollow(me, rays=26):
    """Inner walls nobody can see go first, so the thinning spends its triangles outside."""
    from mathutils.bvhtree import BVHTree
    import random
    bm = bmesh.new(); bm.from_mesh(me); t = BVHTree.FromBMesh(bm); r = random.Random(2); D = []
    while len(D) < rays: d = Vector((r.gauss(0, 1), r.gauss(0, 1), r.gauss(0, 1))); D.append(d.normalized())
    S = set()
    for f in bm.faces:
        n = f.normal; c = f.calc_center_median()+n*.0006
        if all(t.ray_cast(c, d if d.dot(n) > 0 else -d, 3)[0] is not None for d in D): S.add(f)
    dead = [f for f in S if all(q in S for v in f.verts for q in v.link_faces)]; print('   hidden', len(dead), 'of', len(bm.faces)); bmesh.ops.delete(bm, geom=dead, context='FACES'); bm.to_mesh(me); bm.free()
def closer(o, k):
    """The head gets more of the picture: that is where one looks."""
    from bpy_extras.mesh_utils import mesh_linked_uv_islands
    bpy.ops.object.mode_set(mode='OBJECT'); me = o.data; uv = me.uv_layers.active.data; h = o.vertex_groups['head'].index; w = [any(g.group == h and g.weight > .5 for g in v.groups) for v in me.vertices]
    for isl in mesh_linked_uv_islands(me):
        if sum(w[v] for f in isl for v in me.polygons[f].vertices) > .5*sum(len(me.polygons[f].vertices) for f in isl):
            for f in isl:
                for l in me.polygons[f].loop_indices: uv[l].uv = uv[l].uv*k
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.uv.select_all(action='SELECT')
def cut(o):
    """A new, clean cut of the picture for the thinned body: few large patches."""
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
    if o.data.has_custom_normals: bpy.ops.mesh.customdata_custom_splitnormals_clear()
    for p in o.data.polygons: p.use_smooth = True
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(74), margin_method='FRACTION', island_margin=.0011, area_weight=.3, correct_aspect=True, scale_to_bounds=False); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.average_islands_scale(); closer(o, 1.5); bpy.ops.uv.pack_islands(rotate=True, rotate_method='ANY', scale=True, margin_method='FRACTION', margin=.0009, shape_method='CONCAVE'); bpy.ops.object.mode_set(mode='OBJECT')
    uv = o.data.uv_layers.active.data; a = 0
    for p in o.data.polygons: q = [uv[i].uv for i in p.loop_indices]; a += sum(abs((q[k]-q[0]).cross(q[k+1]-q[0])) for k in range(1, len(q)-1))/2
    print('   picture used', round(a, 2))

def foe(kind):
    slug, size = FOES[kind]; kit.reset(); path = fetch(slug); bpy.ops.import_scene.gltf(filepath=path)
    arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE'); ob = next(o for o in bpy.data.objects if o.type == 'MESH' and o.vertex_groups); S = Matrix.Rotation(pi, 4, 'Z') @ Matrix.Scale(size, 4)
    fingers(arm, ob); pose(arm); dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg); me.transform(S @ ob.matrix_world); J = joints(arm, S); J['Head'].z -= {'glazier': .10}.get(kind, 0); names = [bone(g.name) for g in ob.vertex_groups]
    body = bpy.data.objects.new('Clockman', me); bpy.context.scene.collection.objects.link(body); W = np.zeros((len(me.vertices), 16), 'f4'); B = sorted(set(MAP.values()))
    for v in me.vertices:
        for g in v.groups: W[v.index, B.index(names[g.group])] += g.weight
    W = foe_parts.weights(kind, me, W, B, J); W[W < np.sort(W, 1)[:, -4:-3]] = 0; W /= np.maximum(W.sum(1, keepdims=True), 1e-6); body.vertex_groups.clear(); vg = [body.vertex_groups.new(name=n) for n in B]
    for i, k in zip(*np.nonzero(W > .004)): vg[k].add([int(i)], float(W[i, k]), 'REPLACE')
    for o in list(bpy.data.objects):
        if o is not body: bpy.data.objects.remove(o)
    high = foe_paint.cloud(me, W)
    bpy.context.view_layer.objects.active = body; body.select_set(True)
    # weld the picture seams first, otherwise thinning tears the cloth open along them
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0004); bmesh.ops.dissolve_degenerate(bm, dist=1e-5, edges=bm.edges); bm.to_mesh(me); bm.free()
    hollow(me); thin(body, TRIS); body.data.validate(); cut(body); foe_paint.paint(kind, path, high, foe_paint.cloud(body.data), J, B, OUT); line = body.copy(); line.data = body.data.copy(); line.name = line.data.name = 'Clockman_line'; bpy.context.scene.collection.objects.link(line)
    bm = bmesh.new(); bm.from_mesh(line.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0006); bm.to_mesh(line.data); bm.free(); line.data.validate()
    for o, m in ((body, 'crew_'+kind), (line, 'outline_cast')):
        o.data.materials.clear(); o.data.materials.append(kit.mat(m))
        for p in o.data.polygons: p.use_smooth = True; p.material_index = 0
        if o.data.has_custom_normals: bpy.context.view_layer.objects.active = o; bpy.ops.mesh.customdata_custom_splitnormals_clear()
    obs = [body, line]+foe_parts.extra(kind, body, line, J)
    H = {'hips': (J['Hips'], J['Spine'], None), 'spine': (J['Spine'], J['Spine2'], 'hips'), 'chest': (J['Spine2'], J['Neck'], 'spine'), 'head': (J['Head'], J['Head']+Vector((0, 0, .24)), 'chest')}
    for s, x in (('Left', 'L'), ('Right', 'R')):
        H['arm'+x] = (J[s+'Arm'], J[s+'ForeArm'], 'chest'); H['fore'+x] = (J[s+'ForeArm'], J[s+'Hand'], 'arm'+x); H['hand'+x] = (J[s+'Hand'], J[s+'HandMiddle1'], 'fore'+x); H['thigh'+x] = (J[s+'UpLeg'], J[s+'Leg'], 'hips'); H['shin'+x] = (J[s+'Leg'], J[s+'Foot'], 'thigh'+x); H['foot'+x] = (J[s+'Foot'], J[s+'ToeBase'], 'shin'+x)
    rig = kit.armature('rig', H)
    for o in obs: o.parent = rig; o.modifiers.new('arm', 'ARMATURE').object = rig
    p = f'{OUT}/{kind}.glb'; bpy.ops.export_scene.gltf(filepath=p, export_format='GLB', export_yup=True, export_animations=False, export_materials='EXPORT')
    print(kind, {o.name: len(o.data.polygons) for o in obs}, os.path.getsize(p)//1024, 'KB', {k: tuple(round(c, 3) for c in v[0]) for k, v in H.items() if k in ('hips', 'chest', 'head', 'armR', 'foreR', 'handR', 'footR')}, flush=True)
if __name__ == '__main__':
    for n in (sys.argv[1:] or FOES): foe(n)

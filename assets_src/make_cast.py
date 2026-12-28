"""Noonday's crew from the OpenGame character database (free in own games, files may NOT be passed on: never commit them).
Downloads a character, gives it our skeleton, our dial, hard hat and carbine, and our inked surface."""
import sys, os, math, json, struct, io, urllib.request, ssl; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), 'lib'))
import kit, bpy, bmesh, numpy as np
from mathutils import Matrix, Vector, Quaternion, Euler
from PIL import Image
from scipy.ndimage import gaussian_filter as gf
CREW = {'istra': 'istra-relay-of-switchyard', 'sorel': 'sorel-relay-of-switchyard', 'neri': 'neri-relay-of-switchyard', 'venn': 'venn-relay-of-switchyard', 'tovan': 'tovan-relay-of-switchyard'}
CACHE = os.environ.get('CAST_CACHE', '/tmp/og/cat/glb'); OUT = os.path.join(kit.OUT, 'cast'); os.makedirs(OUT, exist_ok=True); os.makedirs(CACHE, exist_ok=True); pi = math.pi
def fetch(slug):
    p = f'{CACHE}/{slug}.glb'
    if not os.path.exists(p):
        ca = os.path.expanduser('~/.ccr/ca-bundle.crt'); ctx = ssl.create_default_context(cafile=ca if os.path.exists(ca) else None)
        g = lambda u: urllib.request.urlopen(urllib.request.Request(u, headers={'User-Agent': 'game-build/1.0'}), context=ctx, timeout=90).read()
        open(p, 'wb').write(g(json.loads(g('https://characters.opengame.io/v1/characters/'+slug))['model']['glb']))
    return p
def pictures(name, path):
    """Colour, slope, gloss and shade of the original, repacked for our shader; yellow becomes Noonday amber; ink in the creases."""
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20+n]); off = 20+n+8
    def im(i): v = j['bufferViews'][j['images'][i]['bufferView']]; o = off+v.get('byteOffset', 0); return Image.open(io.BytesIO(b[o:o+v['byteLength']])).convert('RGB').resize((2048, 2048), Image.LANCZOS)
    c, nm, orm = (np.asarray(im(i), dtype='f4')/255 for i in range(3)); mx, mn = c.max(2), c.min(2); sat = (mx-mn)/np.maximum(mx, 1e-3)
    r, g, bl = c[..., 0], c[..., 1], c[..., 2]; yel = np.clip((sat-.45)/.2, 0, 1)*np.clip((mx-.35)/.2, 0, 1)*(np.minimum(r, g) > bl*1.25); yel = gf(yel.astype('f4'), .8)
    amb = np.dstack([mx*1.0, mx*.52, mx*.075]); c = c*.88; c = c+(amb-c)*yel[..., None]; white = np.clip((mx-.62)/.15, 0, 1)*np.clip((.22-sat)/.1, 0, 1)
    nz = np.maximum(nm[..., 2]*2-1, .25); sx, sy = (nm[..., 0]*2-1)/nz, (nm[..., 1]*2-1)/nz; L = c@np.array([.3, .59, .11], 'f4')
    cav = np.clip((gf(L, 6)-L)*4.5, 0, 1)*np.clip(gf(np.hypot(sx, sy), 1.5)*2.2, 0, 1); ao = orm[..., 0]; ink = np.clip(cav*1.3+np.clip((.75-ao)*1.6, 0, .8), 0, 1)
    A = np.dstack([c, ink])[::-1]; B = np.dstack([.5+sx*.25, .5-sy*.25, np.clip(orm[..., 1], .15, 1), np.maximum(yel, white*.7)])[::-1]
    for k, x in (('a', A), ('n', B)): Image.fromarray((np.clip(x, 0, 1)*255).astype('u1'), 'RGBA').save(f'{OUT}/{name}_{k}.png', compress_level=3)
MAP = {'Hips': 'hips', 'Spine': 'spine', 'Spine1': 'spine', 'Spine2': 'chest', 'Neck': 'chest', 'Head': 'head'}
for s, x in (('Left', 'L'), ('Right', 'R')): MAP.update({s+'Shoulder': 'chest', s+'Arm': 'arm'+x, s+'ForeArm': 'fore'+x, s+'Hand': 'hand'+x, s+'UpLeg': 'thigh'+x, s+'Leg': 'shin'+x, s+'Foot': 'foot'+x, s+'ToeBase': 'foot'+x})
def bone(n): n = n.split(':')[-1]; return MAP.get(n) or ('handL' if n.startswith('LeftHand') else 'handR' if n.startswith('RightHand') else 'chest')
KEEP_HEAD = {'dial', 'slit', 'bezel', 'helmet', 'helmet_band', 'hivis_b', 'reflect_b', 'sun', 'emblem'}
def own_parts():
    """Dial, hat and carbine from our own Clockman, with the joints they hang on."""
    bpy.ops.import_scene.gltf(filepath=os.path.join(kit.OUT, 'clockman.glb')); arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE'); ob = next(o for o in bpy.data.objects if o.type == 'MESH' and not o.name.endswith('_line') and 'Clockman' in o.name)
    J = {b.name: arm.matrix_world @ b.head_local for b in arm.data.bones}; me = ob.data; g = {v.index: ob.vertex_groups[max(v.groups, key=lambda q: q.weight).group].name for v in me.vertices if v.groups}; out = {}
    names = [m.name.split('.')[0] for m in me.materials]; print('own materials', sorted({(g[me.polygons[i].vertices[0]] if g[me.polygons[i].vertices[0]] in ('head','handR') else '-', names[me.polygons[i].material_index]) for i in range(len(me.polygons))}-{('-', n) for n in names}))
    uv = me.uv_layers.active.data
    for key, test in (('head', lambda m: m in KEEP_HEAD), ('handR', lambda m: not m.startswith('glove'))):
        out[key] = [([ob.matrix_world @ me.vertices[v].co for v in p.vertices], [uv[l].uv.copy() for l in p.loop_indices], names[p.material_index]) for p in me.polygons if g.get(p.vertices[0]) == key and test(names[p.material_index])]
    return J, out
def crew(name, slug):
    kit.reset(); J0, own = own_parts(); kit.reset(); path = fetch(slug); pictures(name, path)
    bpy.ops.import_scene.gltf(filepath=path); arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE'); ob = next(o for o in bpy.data.objects if o.type == 'MESH' and o.vertex_groups)
    # fingers close round a grip before the shape is frozen
    for pb in arm.pose.bones:
        n = pb.name.split(':')[-1]
        if 'Hand' in n and n[-1] in '123':
            k = int(n[-1])-1; pb.rotation_mode = 'XYZ'; pb.rotation_euler = (Euler((math.radians((52, 62, 40)[k]), 0, 0)) if 'Thumb' not in n else Euler((math.radians((18, 24, 20)[k]), 0, 0)))
    bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get(); S = Matrix.Rotation(pi, 4, 'Z') @ Matrix.Scale(1.05, 4)
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg); me.transform(S @ ob.matrix_world)
    J = {b.name.split(':')[-1]: S @ arm.matrix_world @ b.head_local for b in arm.data.bones}; tip = {b.name.split(':')[-1]: S @ arm.matrix_world @ b.tail_local for b in arm.data.bones}; names = [bone(g.name) for g in ob.vertex_groups]
    body = bpy.data.objects.new('Clockman', me); bpy.context.scene.collection.objects.link(body)
    W = [{} for _ in me.vertices]
    for v in me.vertices:
        for g in v.groups: W[v.index][names[g.group]] = W[v.index].get(names[g.group], 0)+g.weight
    if not len(me.vertices[0].groups): raise SystemExit('weights were lost')
    body.vertex_groups.clear(); vg = {n: body.vertex_groups.new(name=n) for n in sorted(set(MAP.values()))}
    for i, w in enumerate(W):
        for n, a in w.items(): vg[n].add([i], a, 'REPLACE')
    for o in list(bpy.data.objects):
        if o is not body: bpy.data.objects.remove(o)
    bpy.context.view_layer.objects.active = body; body.select_set(True)
    def thin(o, tris):
        t = sum(len(p.vertices)-2 for p in o.data.polygons); m = o.modifiers.new('d', 'DECIMATE'); m.ratio = min(1, tris/t); bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier='d')
    # weld the picture seams first, otherwise thinning tears the cloth open along them
    bm = bmesh.new(); bm.from_mesh(body.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0004); bmesh.ops.dissolve_degenerate(bm, dist=1e-5, edges=bm.edges); bm.to_mesh(body.data); bm.free()
    thin(body, 21000); body.data.validate(); line = body.copy(); line.data = body.data.copy(); line.name = line.data.name = 'Clockman_line'; bpy.context.scene.collection.objects.link(line)
    # the ink shell has exactly the body's own triangles, so it can never cut through the cloth
    bm = bmesh.new(); bm.from_mesh(line.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0006); bm.to_mesh(line.data); bm.free(); line.data.validate()
    body.data.materials.clear(); body.data.materials.append(kit.mat('crew_'+name)); line.data.materials.clear(); line.data.materials.append(kit.mat('outline_cast'))
    for o in (body, line):
        for p in o.data.polygons: p.use_smooth = True; p.material_index = 0
        if o.data.has_custom_normals: bpy.context.view_layer.objects.active = o; bpy.ops.mesh.customdata_custom_splitnormals_clear()
    # our own pieces
    hd = J['Head']; face = [me.vertices[i].co for i, w in enumerate(W) if w.get('head', 0) > .6 and abs(me.vertices[i].co.x-hd.x) < .05] if False else [v.co for v in body.data.vertices if (v.co-hd).length < .3 and v.co.z > hd.z and abs(v.co.x) < .10]
    top = max(c.z for c in face); front = max(c.y for c in face); cen = (min(c.y for c in face)+front)/2
    dial = [c for q in own['head'] if q[2] == 'dial' for c in q[0]]; hat = [c for q in own['head'] if q[2].startswith('helmet') for c in q[0]]
    dc = sum(dial, Vector())/len(dial); dback = min(c.y for c in dial); eye = hd.z+.075+(top-hd.z)*.10; hy = (min(c.y for c in hat)+max(c.y for c in hat))/2; hz = max(c.z for c in hat)
    hc = Vector((0, hy, hz)); md = Vector((0, front-.040-dback, eye-dc.z)); mh = Vector((0, cen-.004-hy, top+.040-hz));
    # whatever sticks out of the mask behind the gauge glass is pressed flat behind it
    plate = front-.040; mid = eye; rad = max(abs(c.x) for c in dial)+.012
    for o in (body, line):
        for v in o.data.vertices:
            if v.co.y > plate-.004 and math.hypot(v.co.x, v.co.z-mid) < rad and v.co.y < front+.01: v.co.y = plate-.004
    wr = J['RightHand']; h0 = J0['handR']
    d = (J['RightHandMiddle1']-wr).normalized(); f = lambda a, b: Matrix((a.cross(b).normalized(), a.normalized(), a.cross(b).cross(a).normalized())).transposed(); Q = f(d, Vector((0, 1, 0))) @ f(Vector((0, 0, -1)), Vector((0, 1, 0))).inverted()
    new = bmesh.new(); uvl = new.loops.layers.uv.new('UVMap'); mats = []; grp = []
    for key, fs in own.items():
        for co, uv, m in fs:
            if key == 'handR': co = [wr+Q @ (c-h0) for c in co]
            elif m.startswith('helmet') or co[0].z > min(c.z for c in hat): co = [hc+mh+(c-hc)*.94 for c in co]
            else: co = [c+md for c in co]
            vs = [new.verts.new(c) for c in co]; grp += [key]*len(vs); fc = new.faces.new(vs)
            if m not in mats: mats.append(m)
            fc.material_index = mats.index(m)
            for l, u in zip(fc.loops, uv): l[uvl].uv = u
    new.verts.index_update(); obs = [body, line]
    for shell in (0, 1):
        bm = new.copy(); lay = bm.verts.layers.int.new('g'); bm.verts.ensure_lookup_table()
        for v, k in zip(bm.verts, grp): v[lay] = k == 'handR'
        if shell: bmesh.ops.delete(bm, geom=[q for q in bm.faces if mats[q.material_index].startswith('glow')], context='FACES')
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-4)
        for e in bm.edges: e.smooth = bool(shell) or (len(e.link_faces) == 2 and e.calc_face_angle(0) < .6)
        g = [v[lay] for v in bm.verts]; m2 = bpy.data.meshes.new('p'); bm.to_mesh(m2); bm.free(); o = bpy.data.objects.new('Own'+('_line' if shell else ''), m2); bpy.context.scene.collection.objects.link(o)
        for q in m2.polygons: q.use_smooth = True; q.material_index = 0 if shell else q.material_index
        for m in (['outline'] if shell else mats): m2.materials.append(kit.mat(m))
        for n, k in (('head', 0), ('handR', 1)): o.vertex_groups.new(name=n).add([i for i, a in enumerate(g) if a == k], 1, 'REPLACE')
        if shell: thin(o, 5000)
        obs.append(o)
    H = {'hips': (J['Hips'], J['Spine'], None), 'spine': (J['Spine'], J['Spine2'], 'hips'), 'chest': (J['Spine2'], J['Neck'], 'spine'), 'head': (hd, hd+Vector((0, 0, .24)), 'chest')}
    for s, x in (('Left', 'L'), ('Right', 'R')):
        H['arm'+x] = (J[s+'Arm'], J[s+'ForeArm'], 'chest'); H['fore'+x] = (J[s+'ForeArm'], J[s+'Hand'], 'arm'+x); H['hand'+x] = (J[s+'Hand'], J[s+'HandMiddle1'], 'fore'+x); H['thigh'+x] = (J[s+'UpLeg'], J[s+'Leg'], 'hips'); H['shin'+x] = (J[s+'Leg'], J[s+'Foot'], 'thigh'+x); H['foot'+x] = (J[s+'Foot'], J[s+'ToeBase'], 'shin'+x)
    rig = kit.armature('rig', H)
    for o in obs: o.parent = rig; o.modifiers.new('arm', 'ARMATURE').object = rig
    p = f'{OUT}/{name}.glb'; bpy.ops.export_scene.gltf(filepath=p, export_format='GLB', export_yup=True, export_animations=False, export_materials='EXPORT')
    print(name, sum(len(q.vertices)-2 for o in obs for q in o.data.polygons), 'triangles', os.path.getsize(p)//1024, 'KB', {k: tuple(round(c, 3) for c in v[0]) for k, v in H.items() if k in ('hips', 'chest', 'head', 'armR', 'foreR', 'handR', 'footR')}, 'top', round(top, 3), flush=True)
if __name__ == '__main__':
    for n in (sys.argv[1:] or CREW): crew(n, CREW[n])

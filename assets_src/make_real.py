"""Scanned things from Poly Haven (all CC0: free for any use, no credit needed) for Tinsel Row.
Downloads the 1k gltf to /tmp/ext/models/<id>, puts modular pieces together, thins them, gives them our ink pictures,
contact shade and outline shell, and writes game/assets/real/<id>.glb with <id>_a.png and <id>_n.png.
    /opt/bl/bin/python -I assets_src/make_real.py [ids]
In a glb every object is one thing to place: floor things stand on z = 0, wall things have their back at y = 0 and face -Y (+Z in Godot)."""
import sys, os, math, json, ssl, urllib.request; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), 'lib'))
import kit, bpy, bmesh, numpy as np
from mathutils import Matrix, Vector, Euler
from PIL import Image
from scipy.ndimage import gaussian_filter as gf
CACHE = os.environ.get('REAL_CACHE', '/tmp/ext/models'); OUT = os.path.join(kit.OUT, 'real'); pi = math.pi
W, F = 'wall', 'floor'
def one(tris, *names, kind=F, size=1.0, line=True, name=None, turn=0): return dict(tris=tris, parts=[(n, None) for n in names] or [('*', None)], kind=kind, size=size, line=line, turn=turn)
def built(tris, parts, kind=W, size=1.0, line=True): return dict(tris=tris, parts=parts, kind=kind, size=size, line=line, turn=0)
def P(name, x, z, y=None, rot=(0, 0, 0)): return (name, (x, y, z, rot))   # piece of a building set: middle x, lowest z, back (or middle) y
# id: [picture size, brightness (0 = by itself), colour strength, {object: how}]
A = {
 'modular_fire_escape': [1024, 0, .7, {'Escape': built(6600, [('platform_bottom', (0, 0, 2.88)), ('railing_bottom', (0, 0, 1.88)), ('stairs', (0, 0, .9)), ('platform_middle', (0, 0, -.12)), ('railing_middle', (0, 0, -1.12)), ('platform_railing', (0, 0, -1.0)), ('ladder_bottom', (-5.82, 0, -.31))], size=.775, line=False)}],
 'modular_metal_gutter': [512, 0, .8, {
    'Downpipe': built(1500, [P('~_funnel', 0, 5.75, -.03)]+[P('~_section', 0, .30+k*.98, -.10) for k in range(6)]+[P('~_bracing', 0, 1.15+k*1.96, 0) for k in range(3)]+[P('~_outlet', 0, 0, -.06)])}],
 'modular_industrial_pipes_01': [1024, 1.5, .8, {'Pipes': built(3000, [P('pipe01', 0, 0, -.05), P('pipe08', .03, .85, -.05), P('pipe03', -.20, 1.23, -.05), P('pipe02', -.40, 2.55, -.05), P('pipe02', .32, 0, -.05), P('pipe02', .32, 1.95, -.05)])}],
 'modular_electric_cables': [512, 0, .7, {'Cables': built(1000, [P('cable_box_4way', 0, 1.5, 0), P('cable_switch', -.03, 1.05, 0), P('cable_double_alt_long', .05, 1.7, 0), P('cable_double_alt_long', .05, 2.3, 0), P('cable_double_alt_long', .05, 2.9, 0), P('cable_box_3way', .05, 3.5, 0), P('cable_straight_long', -.05, .45, 0), P('cable_straight_long', -.05, -.15, 0), P('cable_straight_long', .05, 3.68, 0)], size=1.35, line=False)}],
 'modular_airduct_rectangular_01': [512, 0, .7, {'Duct': built(3000, [P('corner_01', 0, 0, -.12, (pi/2, 0, pi))]+[P('tripple_01', 0, .6+k*1.78, -.12, (pi/2, 0, 0)) for k in range(3)])}],
 'metal_trash_can': [1024, 0, .7, {'CanA': one(1700, '~', '~_handle_left', '~_handle_right'), 'CanB': one(1700, '~_rust', '~_rust_handle_left', '~_rust_handle_right'), 'Lid': one(500, '~_lid')}],
 'trashbag': [512, 2.6, .8, {'Bag': one(1100)}],
 'cardboard_box_01': [512, .8, .8, {'Box': one(500)}],
 'fire_hydrant': [512, 0, .75, {'Hydrant': one(2400, '~_aged', '~_cap_01_aged', '~_cap_02_aged', '~_cap_03_aged')}],
 'wooden_crate_01': [512, 0, .8, {'Chest': one(900)}], 'wooden_crate_02': [512, 0, .8, {'Trunk': one(1000)}],
 'old_tyre': [512, 2.4, .6, {'Tyre': one(700)}],
 'hand_truck': [512, 0, .8, {'Truck': one(2600)}],
 'industrial_wall_lamp': [512, 0, .8, {'Lamp': one(700, kind=W, size=1.15)}],
 'security_light': [512, 0, .8, {'Light': one(1000, kind=W, size=1.25)}],
 'street_rat': [512, 0, .8, {'Rat': one(800, size=2.3)}],
 'planter_box_01': [512, 0, .8, {'Planter': one(560, line=False)}],
 'covered_car': [1024, 2.0, .8, {'Car': one(6000)}],
 'vintage_suitcase': [1024, 0, .85, {'CaseA': one(700, '~_01_*'), 'CaseB': one(700, '~_02_*')}],
 'wooden_ladder': [512, 0, .8, {'Ladder': one(900, size=1.3)}],
 'barrel_stove': [512, 0, .75, {'Drum': one(1100)}],
 'painted_wooden_bench': [512, 0, .8, {'Bench': one(700)}],
 'can_rusted': [512, 0, .7, {'Can': one(220, line=False)}],
 'vintage_grandfather_clock_01': [1024, 1.7, .85, {'Clock': one(2200)}],
 'GothicCommode_01': [1024, 1.8, .85, {'Commode': one(1900)}],
 'Rockingchair_01': [512, 1.7, .85, {'Rocker': one(1700)}],
 'wine_barrel_01': [1024, 0, .8, {'Barrel': one(1600)}],
 'wooden_barrels_01': [512, 0, .8, {'Stave': one(120, '~_piece04'), 'Staves': one(500, '~_piece08')}],
 'wooden_bucket_01': [512, 0, .8, {'Bucket': one(700)}],
 'water_manhole_cover': [512, 0, .6, {'Manhole': one(500, line=False)}],
}
def fetch(i):
    o = f'{CACHE}/{i}'; g = f'{o}/{i}.gltf'
    if os.path.exists(g): return g
    ca = os.path.expanduser('~/.ccr/ca-bundle.crt'); ctx = ssl.create_default_context(cafile=ca if os.path.exists(ca) else None)
    get = lambda u: urllib.request.urlopen(urllib.request.Request(u, headers={'User-Agent': 'game-build/1.0'}), context=ctx, timeout=60).read()
    f = json.loads(get('https://api.polyhaven.com/files/'+i))['gltf']['1k']['gltf']
    for p, u in [(k, v['url']) for k, v in f['include'].items()]+[(i+'.gltf', f['url'])]:   # the gltf last: its presence means complete
        q = os.path.realpath(f'{o}/{p}')
        if not q.startswith(os.path.realpath(o)+os.sep): raise SystemExit('odd path in download: '+p)
        os.makedirs(os.path.dirname(q), exist_ok=True); open(q, 'wb').write(get(u))
    return g
def pictures(i, mats, g, size, gain, sat):
    """Colour + ink and slope + roughness + metal; several materials lie side by side."""
    j = json.load(open(g)); d = os.path.dirname(g); MA, MB = [], []
    def im(t, s, m='RGB'): return np.asarray(Image.open(f"{d}/{j['images'][j['textures'][t['index']]['source']]['uri']}").convert(m).resize((s, s), Image.LANCZOS), dtype='f4')/255
    s = max(256, size//2) if len(mats) > 2 else size
    for n in mats:
        m = next(x for x in j['materials'] if x['name'] == n); p = m['pbrMetallicRoughness']; c = im(p['baseColorTexture'], s); arm = im(p['metallicRoughnessTexture'], s); nm = im(m['normalTexture'], s)
        nz = np.maximum(nm[..., 2]*2-1, .25); sx, sy = (nm[..., 0]*2-1)/nz, (nm[..., 1]*2-1)/nz; w = np.array([.3, .59, .11], 'f4'); L = c@w; q = s/512
        cav = np.clip((gf(L, 3*q)-L)*4.5, 0, 1)*np.clip(gf(np.hypot(sx, sy), .8*q)*2.2, 0, 1); ao = arm[..., 0]
        rid = np.clip(gf(L, 5*q)-L, 0, 1); ink = np.clip(cav*1.3+np.clip((.72-ao)*1.5, 0, .8)+np.clip(rid*2.2-.12, 0, .4), 0, 1)
        c = L[..., None]+(c-L[..., None])*sat; k = gain or float(np.clip(.27/max(L.mean(), .01), .85, 1.9)); c = 1-np.exp(-c*k*1.15) if k > 1.2 else c*k
        MA.append(np.dstack([c, ink])); MB.append(np.dstack([.5+sx*.25, .5-sy*.25, np.clip(arm[..., 1], .18, 1), arm[..., 2]]))
    for k, x in (('a', MA), ('n', MB)): Image.fromarray((np.clip(np.concatenate(x, 1)[::-1], 0, 1)*255).astype('u1'), 'RGBA').save(f'{OUT}/{i}_{k}.png', compress_level=3)
def box(me): c = [v.co for v in me.vertices]; return Vector([min(v[k] for v in c) for k in range(3)]), Vector([max(v[k] for v in c) for k in range(3)])
def hollow(o):
    """Removes faces nobody can see from outside, so the thinning spends its triangles on the outside."""
    from mathutils.bvhtree import BVHTree
    import random
    me = o.data; bm = bmesh.new(); bm.from_mesh(me); t = BVHTree.FromBMesh(bm); r = random.Random(2); D = []
    while len(D) < 72:
        d = Vector((r.gauss(0, 1), r.gauss(0, 1), r.gauss(0, 1)))
        if d.length > .01: D.append(d.normalized())
    dead = []
    for f in bm.faces:
        n = f.normal; c = f.calc_center_median()+n*.0008
        if all(t.ray_cast(c, d if d.dot(n) > 0 else -d, 9)[0] is not None for d in D): dead.append(f)
    print('   ', o.name, len(dead), 'hidden of', len(bm.faces)); S = set(dead); dead = [f for f in dead if all(q in S for v in f.verts for q in v.link_faces)]; bmesh.ops.delete(bm, geom=dead, context='FACES'); bm.to_mesh(me); bm.free()
def thin(o, tris):
    t = sum(len(p.vertices)-2 for p in o.data.polygons)
    if t <= tris: return
    m = o.modifiers.new('d', 'DECIMATE'); m.ratio = tris/t; bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier='d')
def make(i):
    size, gain, sat, things = A[i]; kit.reset(); g = fetch(i); os.makedirs(OUT, exist_ok=True); bpy.ops.import_scene.gltf(filepath=g); bpy.context.view_layer.update()
    src = {o.name: o for o in bpy.data.objects if o.type == 'MESH'}
    def find(n):
        n = n.replace('~', i)
        if n == '*': return list(src.values())
        if n.endswith('*'): return [o for k, o in src.items() if k.startswith(n[:-1])]
        r = [o for k, o in src.items() if k == n] or [o for k, o in src.items() if k.endswith(n)]
        if not r: raise SystemExit(f'{i}: no piece {n}')
        return r[:1]
    mname = lambda m: m.name.split('.')[0]; mats = []; out = []
    for name, h in things.items():
        for n, _ in h['parts']:
            for o in find(n):
                for p in o.data.polygons:
                    m = mname(o.data.materials[p.material_index])
                    if not m.endswith(('_glass', '_bulb', '_bristles')) and m not in mats: mats.append(m)
    for name, h in things.items():
        bm = bmesh.new(); uvl = bm.loops.layers.uv.new('UVMap'); body = 0
        for n, at in h['parts']:
            for o in find(n):
                me = o.data.copy(); me.transform(o.matrix_world)
                if at is not None:
                    if len(at) == 4:
                        me.transform(Euler(at[3]).to_matrix().to_4x4()); a, b = box(me); me.transform(Matrix.Translation((at[0]-(a.x+b.x)/2, (at[1] or 0)-b.y, at[2]-a.z)))
                    else: me.transform(Matrix.Translation(at))
                uv = me.uv_layers.active.data; vs = [bm.verts.new(v.co) for v in me.vertices]
                for p in me.polygons:
                    m = mname(o.data.materials[p.material_index]); lit = m.endswith(('_glass', '_bulb')); u = [uv[l].uv for l in p.loop_indices]
                    if lit and i.startswith('vintage_grand') or m.endswith('_bristles'): continue
                    try: f = bm.faces.new([vs[v] for v in p.vertices])
                    except ValueError: continue
                    f.material_index = int(lit); k = 0 if lit else mats.index(m); fu, fv = (math.floor(sum(q.x for q in u)/len(u)), math.floor(sum(q.y for q in u)/len(u))) if len(mats) > 1 else (0, 0)
                    for l, q in zip(f.loops, u): l[uvl].uv = ((q.x-fu+k)/len(mats), q.y-fv) if len(mats) > 1 else q
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0005); bmesh.ops.dissolve_degenerate(bm, dist=1e-5, edges=bm.edges); me = bpy.data.meshes.new(name); me.materials.append(kit.mat('real_'+i)); me.materials.append(kit.mat('glow_warm')); bm.to_mesh(me); bm.free()
        me.transform(Matrix.Scale(h['size'], 4) @ Matrix.Rotation(h['turn'], 4, 'Z')); a, b = box(me); c = (a+b)/2
        me.transform(Matrix.Translation((-c.x, -c.y, -a.z) if h['kind'] == F else (0 if h['parts'][0][1] else -c.x, -b.y, 0 if h['parts'][0][1] else -c.z)))
        o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); hollow(o); thin(o, h['tris']); o.data.validate(); me = o.data
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm, faces=bm.faces)
        for f in bm.faces: f.smooth = True
        for e in bm.edges: e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(0) < .65
        bm.to_mesh(me); obs = [o]
        if h['line']:
            bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index == 1], context='FACES'); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0006)
            for e in bm.edges: e.smooth = True
            l = bpy.data.meshes.new(name+'_line'); bm.to_mesh(l); l.materials.append(kit.mat('outline_cast'))
            lo = bpy.data.objects.new(name+'_line', l); bpy.context.scene.collection.objects.link(lo); obs.append(lo)
        bm.free()
        if not any(p.material_index for p in me.polygons): me.materials.pop(index=1)
        # shade where it touches ground or wall, and in its own corners
        gm = bpy.data.meshes.new('g'); a, b = box(me); r = 3; gm.from_pydata([(-r, -r, -.002), (r, -r, -.002), (r, r, -.002), (-r, r, -.002)] if h['kind'] == F else [(-r, .002, a.z-1), (r, .002, a.z-1), (r, .002, b.z+1), (-r, .002, b.z+1)], [], [(0, 1, 2, 3)]); gm.uv_layers.new(); go = bpy.data.objects.new('g', gm)
        kit.ALL[:] = [o, go]; kit.bake_ao(.30, 24); kit.ALL.clear(); bpy.data.objects.remove(go); out += obs
        print('  ', name, sum(len(p.vertices)-2 for p in me.polygons), 'triangles', len(obs)-1, 'shell; from', [round(x, 2) for x in a], 'to', [round(x, 2) for x in b], flush=True)
    for o in list(bpy.data.objects):
        if o not in out: bpy.data.objects.remove(o)
    pictures(i, mats, g, size, gain, sat)
    p = f'{OUT}/{i}.glb'; bpy.ops.export_scene.gltf(filepath=p, export_format='GLB', export_yup=True, export_animations=False, export_materials='EXPORT', export_vertex_color='ACTIVE', export_active_vertex_color_when_no_material=True)
    print(i, mats, os.path.getsize(p)//1024, 'KB', flush=True)
if __name__ == '__main__':
    for n in (sys.argv[1:] or A): make(n)

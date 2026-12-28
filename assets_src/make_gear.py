"""gear.glb: Mara's gun and hands (lib/gun.py), the Clasp and the Fan (lib/limbs.py), things of the street (lib/props.py). Everything points along +Y.
Needs the picture sets of make_textures_gear.py; draws the unique pictures gun, hands, sleeves and limbs itself.
ONLY="gun" / "limbs" / "props" in the environment rebuilds just that group and keeps the rest of the model."""
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, 'lib'))
import kit, bpy, subprocess
import gearkit, gun, limbs, props
if not os.path.exists(os.path.join(kit.OUT, 'tex', 'leather_a.png')): subprocess.run([sys.executable, os.path.join(HERE, 'make_textures_gear.py')], check=True)
kit.reset(); ONLY = os.environ.get('ONLY', '').split()
GROUP = {'gun': (gun, 'Gun Drum Hammer HandR HandL'), 'limbs': (limbs, 'Yoke ShDrum ShFork Upper Fore Cyl Rod Ring Pulley HoseBit CableBit Winch Palm Finger0 Finger1 Finger2 FanHub Blade'), 'props': (props, 'Ember Tracer TinA TinB TinC Bottle Plank Crate Bin Bollard Cabinet Barrier Skip Stall')}
if ONLY:
    bpy.ops.import_scene.gltf(filepath=os.path.join(kit.OUT, 'gear.glb')); out = {n+x for k in ONLY for n in GROUP[k][1].split() for x in ('', '_line')}
    for o in list(bpy.data.objects):
        if o.name in out: bpy.data.objects.remove(o)
    for m in bpy.data.meshes: m.name += '.old'
    for o in bpy.data.objects:          # old links, only until limbs.gd stops using them
        if o.name.startswith('Seg') and not o.name.endswith('_line'):
            for q in o.material_slots:
                if q.material.name.startswith('limb_black'): q.material = kit.mat('lacquer')
for k, (mod, _) in GROUP.items():
    if not ONLY or k in ONLY: mod.make()
miss = [n for _, q in GROUP.values() for n in q.split() if n not in bpy.data.objects]; assert not miss, miss
kit.export('gear')

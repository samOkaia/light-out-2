"""Noonday street lamp: iron post, hooded head on a hinge that sways. First object through the chain."""
import sys, os, math; sys.path.insert(0, os.path.join(os.path.dirname(__file__), 'lib'))
import kit, bpy
kit.reset()
arm = kit.armature('rig', {'post': ((0,0,0),(0,0,1),None), 'head': ((0,-1.15,4.35),(0,-1.15,3.85),'post')})
p = kit.Part('lamp'); p.bone = 'post'
p.lathe('iron', [(.24,0),(.24,.10),(.19,.14),(.19,.62),(.15,.70),(.09,.78),(.075,1.3),(.095,1.33),(.095,1.40),(.07,1.44),(.055,4.2),(.085,4.23),(.085,4.33),(.02,4.55)], n=12)
for i in range(4):
    a = i*math.pi/2+math.pi/4
    p.box('iron', (.05,.10,.42), (.19*math.cos(a), .19*math.sin(a), .36), (0,0,a+math.pi/2), .012)
p.box('amber_paint', (.16,.03,.20), (0,-.075,1.75), (0,0,0), .008)                   # utility plate
p.path('iron', [(0,0,4.25),(0,-.35,4.52),(0,-.8,4.58),(0,-1.15,4.45)], .032)
p.path('iron', [(0,-.02,3.75),(0,-.40,4.10),(0,-.62,4.54)], .018, 6)
p.box('iron', (.09,.12,.12), (0,-1.15,4.42), bevel=.015)
p.bone = 'head'
p.lathe('iron_dark', [(.05,4.36),(.09,4.30),(.13,4.22),(.36,4.02),(.40,3.96),(.40,3.93),(.34,3.93)][::-1], n=16, at=(0,-1.15,0))
p.lathe('brass', [(.415,3.925),(.415,3.965),(.39,3.985)], n=16, at=(0,-1.15,0))
p.lathe('glow_lamp', [(.05,3.80),(.17,3.84),(.23,3.92),(.23,3.95)], n=12, at=(0,-1.15,0))
for i in range(6):
    a = i*math.pi/3
    c, s = math.cos(a), math.sin(a)
    p.path('iron', [(.36*c,-1.15+.36*s,3.93),(.26*c,-1.15+.26*s,3.80),(.03*c,-1.15+.03*s,3.74)], .010, 5)
p.build(arm)
act = bpy.data.actions.new('sway'); arm.animation_data_create().action = act
pb = arm.pose.bones['head']
for f in range(0, 121, 10):
    t = f/120*2*math.pi
    pb.rotation_euler = (.055*math.sin(t), 0, .04*math.sin(2*t+.6)-.04*math.sin(.6)*0)
    pb.keyframe_insert('rotation_euler', frame=f)
bpy.context.scene.render.fps = 30; bpy.context.scene.frame_end = 120
kit.export('lamp')

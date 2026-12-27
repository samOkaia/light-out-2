"""The Clockman: Noonday's standard gunman. Faces +Y, 1.9 m. Pale dial for a face, hi-vis over a heavy coat."""
import sys, os, math; sys.path.insert(0, os.path.join(os.path.dirname(__file__), 'lib'))
import kit, bpy
from mathutils import Matrix, Vector
kit.reset(); pi = math.pi
B = {'hips': ((0,0,.98),(0,0,1.10),None), 'spine': ((0,0,1.10),(0,0,1.32),'hips'), 'chest': ((0,0,1.32),(0,0,1.56),'spine'), 'head': ((0,.01,1.60),(0,.01,1.86),'chest')}
for s, x in (('L',-1),('R',1)):
    B['arm'+s] = ((x*.25,0,1.50),(x*.33,0,1.21),'chest'); B['fore'+s] = ((x*.33,0,1.21),(x*.37,.03,.93),'arm'+s); B['hand'+s] = ((x*.37,.03,.93),(x*.38,.04,.80),'fore'+s)
    B['thigh'+s] = ((x*.12,0,.96),(x*.13,.015,.52),'hips'); B['shin'+s] = ((x*.13,.015,.52),(x*.135,-.02,.10),'thigh'+s); B['foot'+s] = ((x*.135,-.02,.10),(x*.14,.14,.03),'shin'+s)
arm = kit.armature('rig', B); p = kit.Part('Clockman')
sm = lambda a, b, x: max(0, min(1, (x-a)/(b-a)))
def torso(c):
    k = sm(1.02,1.18,c.z); q = sm(1.24,1.42,c.z)
    return {'hips': 1-k, 'spine': k*(1-q), 'chest': k*q}
def skirt(c):
    k = sm(1.02,.62,c.z)*.8; r = sm(-.10,.10,c.x)
    return {'hips': 1-k, 'thighL': k*(1-r), 'thighR': k*r}
def two(a, b, z, w=.05): return lambda c: (lambda k: {a: k, b: 1-k})(sm(z-w, z+w, c.z))
# coat body, cut in planes
p.bone = torso
p.loft('coat', [(0,0,.98,.205,.150),(0,0,1.08,.195,.140),(0,.005,1.20,.215,.150),(0,.01,1.36,.250,.165),(0,.005,1.47,.262,.160),(0,0,1.54,.20,.13),(0,0,1.58,.10,.095)], 12, .75)
p.bone = 'chest'
p.loft('coat_dark', [(0,-.01,1.51,.155,.135),(0,-.015,1.58,.150,.135),(0,-.02,1.655,.165,.150),(0,-.02,1.66,.140,.125)], 10, .8)  # stand-up collar
for s in (-1,1):
    p.poly('coat_dark', [(0,0),(s*.115,.05),(s*.09,.20),(s*.02,.17)], .03, (0,.158,1.36), (-.12,0,0), .004)                 # lapels
    p.box('hivis', (.145,.235,.05), (s*.215,0,1.545), (0,s*.34,0), .015); p.box('reflect', (.035,.24,.054), (s*.225,0,1.547), (0,s*.34,0), .004)  # shoulder yokes
p.bone = torso
for z, rx, ry in ((1.40,.262,.172),(1.17,.222,.158)):
    p.loft('hivis', [(0,.008,z-.045,rx,ry),(0,.008,z+.045,rx+.003,ry)], 12, .75); p.loft('reflect', [(0,.008,z-.015,rx+.006,ry+.006),(0,.008,z+.015,rx+.006,ry+.006)], 12, .75)
p.loft('strap', [(0,0,1.035,.212,.158),(0,0,1.085,.210,.156)], 12, .75); p.bone = 'hips'; p.box('emblem', (.075,.02,.06), (0,.162,1.06), bevel=.006)
for x, y, w in ((-.15,.125,.09),(.16,.115,.08),(-.20,-.06,.08),(.13,-.14,.11)): p.box('coat_dark', (w,.06,.11), (x,y,1.00), bevel=.012); p.box('strap', (w*.4,.066,.05), (x,y+(.003 if y>0 else -.003),1.03), bevel=.004)
p.bone = 'chest'
# sun-disc on chest and back, rays as twelve teeth
for y, d, r, x, z in ((.182,1,.050,-.115,1.40),(-.170,-1,.115,0,1.40)):
    p.cyl('emblem', r, .016, (x,y,z), (pi/2,0,0), 16); p.cyl('reflect', r*.55, .022, (x,y,z), (pi/2,0,0), 12)
    for k in range(12): a = k*pi/6; p.box('emblem', (r*.16,.014,r*.36), (x+math.sin(a)*r*1.22, y, z+math.cos(a)*r*1.22), (0,a,0), .001)
p.box('coat_dark', (.075,.045,.13), (.125,.18,1.42), bevel=.01); p.tube('coat_dark', (.15,.18,1.48), (.155,.18,1.60), .006, 5); p.box('glow_lens', (.018,.05,.010), (.125,.182,1.46), bevel=0)
# coat skirts, open at the front
p.bone = skirt
def flap(m, a0, a1, z0, z1, r0, r1, t=.018, n=5):
    import bmesh
    bm = bmesh.new(); G = []
    for j in range(5):
        k = j/4; z = z0+(z1-z0)*k; r = r0+(r1-r0)*k; row = []
        for i in range(n+1):
            a = a0+(a1-a0)*i/n; row.append((bm.verts.new((r*1.12*math.sin(a), r*.86*math.cos(a), z)), bm.verts.new(((r-t)*1.12*math.sin(a), (r-t)*.86*math.cos(a), z))))
        G.append(row)
    for j in range(4):
        for i in range(n):
            for q in (0,1): bm.faces.new((G[j][i][q],G[j][i+1][q],G[j+1][i+1][q],G[j+1][i][q]))
    for i in range(n):
        for j in (0,4): bm.faces.new((G[j][i][0],G[j][i+1][0],G[j][i+1][1],G[j][i][1]))
    for j in range(4):
        for i in (0,n): bm.faces.new((G[j][i][0],G[j+1][i][0],G[j+1][i][1],G[j][i][1]))
    p._add(bm, m)
for a0, a1 in ((.16,1.62),(1.60,3.06),(-1.62,-.16),(-3.06,-1.60)):
    flap('coat', a0, a1, 1.06, .50, .185, .265); flap('hivis', a0, a1, .625, .535, .249, .266, .003); flap('reflect', a0, a1, .592, .565, .259, .264, .003)
# legs and boots
for s, x in (('L',-1),('R',1)):
    p.bone = two('thigh'+s,'shin'+s,.52)
    p.limb('coat_dark', [(x*.115,0,.97,.095),(x*.12,.005,.80,.092),(x*.128,.012,.60,.075),(x*.13,.018,.52,.072),(x*.132,.0,.42,.074),(x*.134,-.012,.24,.066)], 8)
    p.bone = 'shin'+s
    p.limb('boot', [(x*.133,-.008,.36,.080),(x*.135,-.015,.20,.072),(x*.135,-.02,.06,.075)], 8); p.box('strap', (.17,.17,.03), (x*.134,-.01,.32), bevel=.006); p.box('steel', (.095,.03,.12), (x*.13,.062,.50), bevel=.012)
    p.bone = 'foot'+s
    p.box('boot', (.105,.27,.075), (x*.137,.045,.052), bevel=.022); p.box('steel', (.10,.07,.05), (x*.137,.158,.050), bevel=.018); p.box('coat_dark', (.115,.285,.024), (x*.137,.045,.012), bevel=.004)
    # sleeves
    p.bone = two('arm'+s,'fore'+s,1.21)
    p.limb('coat', [(x*.225,0,1.525,.072),(x*.262,0,1.46,.082),(x*.30,0,1.32,.070),(x*.33,0,1.21,.064),(x*.35,.014,1.08,.066),(x*.366,.026,.965,.070)], 8)
    p.bone = 'arm'+s; p.limb('hivis', [(x*.283,0,1.385,.080),(x*.302,0,1.315,.077)], 8); p.limb('reflect', [(x*.289,0,1.362,.084),(x*.296,0,1.338,.083)], 8)
    p.bone = 'fore'+s; p.limb('coat_dark', [(x*.360,.022,1.00,.077),(x*.368,.028,.945,.079)], 8)
    p.bone = 'hand'+s
    p.box('boot', (.055,.095,.10), (x*.374,.034,.885), bevel=.014); p.box('hivis', (.060,.05,.05), (x*.378,.034,.89), bevel=.008)
    for k in range(4): p.box('boot', (.045,.021,.075), (x*.372,-.002+k*.0235,.81), (0,x*.18,0), .006)
    p.box('boot', (.024,.03,.07), (x*.348,.085,.87), (.4,0,0), .006)
# head: hard hat, neck, dial
p.bone = 'head'
p.loft('coat_dark', [(0,0,1.56,.065,.068),(0,.005,1.68,.070,.078)], 10)
p.loft('coat', [(0,.0,1.65,.075,.085),(0,.0,1.70,.100,.108),(0,-.005,1.80,.104,.114),(0,-.01,1.84,.095,.10)], 12, .85)
p.lathe('helmet', [(.150,1.800),(.158,1.812),(.128,1.830),(.128,1.865),(.112,1.905),(.075,1.935),(.03,1.947)], 16, (0,-.012,0)); p.box('helmet', (.17,.10,.016), (0,.135,1.812), (-.16,0,0), .006)
p.box('hivis', (.034,.225,.03), (0,-.015,1.935), bevel=.010); p.lathe('hivis', [(.131,1.832),(.133,1.834),(.133,1.856),(.129,1.858)], 16, (0,-.012,0))
F = (0,.120,1.735)
p.cyl('coat_dark', .098, .036, (0,.112,1.735), (pi/2,0,0), 20, bevel=.006); p.cyl('dial', .084, .020, (0,.128,1.735), (pi/2,0,0), 20)
for k in range(12): a = k*pi/6; p.box('slit', (.007 if k%3 else .012,.012,.018 if k%3 else .024), (math.sin(a)*.068,.1345,1.735+math.cos(a)*.068), (0,a,0), 0)
p.box('slit', (.088,.012,.015), (0,.136,1.742), bevel=0); p.box('slit', (.012,.012,.034), (0,.136,1.728), bevel=0)
for x in (-1,1): p.cyl('steel', .030, .035, (x*.104,.005,1.735), (0,pi/2,0), 10); p.limb('strap', [(x*.10,.04,1.80,.007),(x*.095,.06,1.70,.007),(x*.05,.06,1.655,.007)], 5)
# carbine in the right hand. In rest it points down along the hand; the game's arm pose aims it.
p.bone = 'handR'; base = Matrix.Translation((.376,.034,.83)) @ Matrix.Rotation(-pi/2, 4, 'X'); p.frame = base   # local +Y (barrel) becomes -Z (down)
p.box('gunmetal', (.045,.34,.075), (0,.08,.055), bevel=.008); p.box('coat_dark', (.036,.055,.11), (0,-.01,-.03), (-.2,0,0), .010); p.box('coat_dark', (.034,.06,.15), (0,.12,-.045), (.12,0,0), .008)
p.box('coat_dark', (.040,.24,.085), (0,-.20,.035), (.10,0,0), .014); p.box('steel', (.044,.02,.10), (0,-.325,.022), (.10,0,0), .004); p.box('hivis', (.049,.05,.05), (0,.20,.058), bevel=.004)
p.cyl('steel', .013, .34, (0,.41,.068), (pi/2,0,0), 10); p.cyl('gunmetal', .024, .16, (0,.34,.068), (pi/2,0,0), 10); p.cyl('steel', .020, .05, (0,.58,.068), (pi/2,0,0), 10)
p.cyl('gunmetal', .022, .10, (0,.26,.018), (pi/2,0,0), 10); p.cyl('glow_lens', .018, .006, (0,.313,.018), (pi/2,0,0), 10); p.box('steel', (.010,.02,.03), (0,.55,.095), bevel=0); p.box('steel', (.022,.03,.025), (0,-.03,.105), bevel=.003)
p.build(arm); kit.export('clockman')

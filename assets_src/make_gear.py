"""Mara's gun and hands, the Clasp, the Fan, and loose things on the street. Everything points along +Y."""
import sys, os, math, random; sys.path.insert(0, os.path.join(os.path.dirname(__file__), 'lib'))
import kit; from mathutils import Matrix
pi = math.pi; kit.reset(); R = random.Random(5)
# ---- the Lineman's gun: a break-top revolver with porcelain insulators round the barrel
g = kit.Part('Gun')
g.poly('gunmetal', [(-.075,-.015),(-.03,-.035),(.075,-.035),(.095,-.005),(.095,.042),(-.045,.050),(-.075,.030)], .034, (0,0,0), (0,0,pi/2), .004)
g.cyl('steel', .0135, .25, (0,.215,.026), (pi/2,0,0), 10, bevel=.002); g.box('gunmetal', (.012,.24,.014), (0,.205,.046), bevel=.003); g.box('steel', (.006,.022,.018), (0,.315,.060), bevel=.002)
for i in range(4): g.lathe('ceramic', [(.017,-.014),(.031,-.008),(.033,0),(.024,.008),(.017,.012)], 14, (0,.135+i*.030,.026), (-pi/2,0,0))
g.lathe('brass', [(.018,-.008),(.024,-.004),(.024,.006),(.017,.012)], 12, (0,.262,.026), (-pi/2,0,0)); g.cyl('steel', .018, .022, (0,.338,.026), (pi/2,0,0), 10, bevel=.003); g.cyl('ink_flat', .009, .003, (0,.3495,.026), (pi/2,0,0), 10)
g.poly('grip', [(-.012,.0),(.034,.0),(.012,-.125),(-.050,-.118)], .036, (0,-.035,-.018), (0,0,pi/2), .008); g.box('brass', (.040,.052,.012), (0,-.063,-.140), (.10,0,0), .004)
g.path('gunmetal', [(0,.030,-.032),(0,.028,-.062),(0,.0,-.070),(0,-.025,-.055)], .0045, 6); g.box('steel', (.007,.010,.028), (0,.004,-.046), (.25,0,0), .002)
for s in (-1,1): g.cyl('brass', .010, .006, (s*.018,-.045,.018), (0,pi/2,0), 8); g.box('glow_hush', (.002,.06,.004), (s*.0175,.045,.036), bevel=0)
g.build()
c = kit.Part('Drum'); c.cyl('steel', .031, .062, (0,0,0), (pi/2,0,0), 12, bevel=.003)
for i in range(6): a = i*pi/3; c.cyl('ink_flat', .0065, .0635, (.020*math.cos(a),0,.020*math.sin(a)), (pi/2,0,0), 8); c.box('gunmetal', (.007,.045,.007), (.031*math.cos(a+pi/6),.006,.031*math.sin(a+pi/6)), (0,-a-pi/6,0), 0)
c.build()
h = kit.Part('Hammer'); h.box('steel', (.010,.014,.034), (0,-.004,.016), (.35,0,0), .003); h.box('steel', (.014,.020,.008), (0,-.018,.032), (.5,0,0), .002); h.build()
def hand(name, s):
    """Lineworker's glove round a grip. s = 1 right, -1 left (supporting underneath)."""
    p = kit.Part(name)
    if s > 0:
        p.box('glove', (.030,.075,.092), (.031,-.072,-.075), (.12,0,.05), .012)
        for k in range(4):
            z = -.050-k*.0225; y = -.022-k*.006
            p.limb('glove', [(.036,y-.03,z,.0125),(.030,y+.016,z,.0125),(.004,y+.026,z-.001,.0118),(-.022,y+.012,z-.002,.0110)] if k else [(.034,-.045,-.040,.0125),(.028,.006,-.040,.0120),(.010,.016,-.043,.0110)], 7, (0,0,1))
        p.limb('glove', [(.024,-.092,-.040,.0150),(.006,-.095,-.012,.0140),(-.018,-.070,-.004,.0125),(-.024,-.030,-.004,.0110)], 7, (1,0,.2))
        a, b, e = (.030,-.105,-.085), (.050,-.190,-.120), (.20,-.62,-.30)
    else:
        p.box('glove', (.080,.085,.030), (-.022,-.035,-.150), (.1,-.35,.1), .012)
        for k in range(4): y = -.066+k*.021; p.limb('glove', [(-.052,y,-.140,.0125),(-.052,y,-.105,.0125),(-.030,y+.004,-.080,.0115),(-.022,y+.006,-.066,.0105)], 7, (0,1,0))
        p.limb('glove', [(-.005,-.075,-.150,.014),(.026,-.060,-.128,.013),(.036,-.040,-.100,.0115)], 7, (0,1,0))
        a, b, e = (-.045,-.070,-.165), (-.100,-.150,-.205), (-.34,-.56,-.38)
    mid = [b[i]*.45+e[i]*.55 for i in range(3)]
    p.limb('glove', [(*a,.036),(*b,.040),(*[b[i]*.8+e[i]*.2 for i in range(3)],.052)], 9, (0,0,1)); p.limb('strap', [(*[b[i]*.98+a[i]*.02 for i in range(3)],.045),(*[b[i]*.93+e[i]*.07 for i in range(3)],.047)], 9, (0,0,1))
    p.limb('sleeve', [(*[b[i]*.84+e[i]*.16 for i in range(3)],.048),(*mid,.062),(*e,.075)], 9, (0,0,1)); p.build()
hand('HandR', 1); hand('HandL', -1)
# ---- limbs: hard facets, umbrella joints, ultramarine seams
def seg(name, L, r0, r1):
    p = kit.Part(name); n = 5
    import bmesh
    for (m, k, lo, hi) in (('lacquer',1,.05,.95),):
        p.limb(m, [(0,.00,0,r0*.45),(0,L*.10,0,r0*1.15),(0,L*.38,.012,r0*.95),(0,L*.88,0,r1),(0,L,0,r1*.45)], n, (0,0,1))
    for i in range(3):   # raised ribs, like the stays of an umbrella
        a = i*2*pi/3+pi/2; x, z = math.cos(a), math.sin(a)
        p.path('lacquer_edge', [(x*r0*.6,L*.02,z*r0*.6),(x*r0*1.32,L*.13,z*r0*1.32),(x*r1*1.25,L*.90,z*r1*1.25),(x*r1*.5,L*.99,z*r1*.5)], .006, 4)
    for i in range(3):
        a = i*2*pi/3+pi/6; x, z = math.cos(a), math.sin(a); p.path('glow_hush', [(x*r0*.98,L*.14,z*r0*.98),(x*r0*.90,L*.40,z*r0*.90),(x*r1*.95,L*.86,z*r1*.95)], .0065, 4)
    p.cyl('lacquer_edge', r0*.75, r0*1.5, (0,0,0), (0,pi/2,0), 8, bevel=.006); p.cyl('glow_hush', r0*.40, r0*1.62, (0,0,0), (0,pi/2,0), 8); p.build()
for i, (L, a, b) in enumerate(((.62,.060,.052),(.62,.052,.045),(.58,.045,.038),(.50,.038,.032))): seg('Seg%d'%i, L, a, b)
p = kit.Part('Palm'); p.lathe('lacquer', [(.030,-.02),(.062,.03),(.070,.07),(.048,.10),(.02,.11)], 6, (0,0,0), (-pi/2,0,0)); p.lathe('glow_hush', [(.020,.10),(.030,.112),(.012,.120)], 6, (0,0,0), (-pi/2,0,0))
for i in range(3): a = i*2*pi/3+pi/2; p.box('lacquer_edge', (.030,.05,.030), (.058*math.cos(a),.075,.058*math.sin(a)), (0,-a,0), .006)
p.build()
for n, L, r, hook in (('Finger0',.20,.022,0),('Finger1',.17,.018,0),('Finger2',.19,.015,1)):
    p = kit.Part(n)
    p.limb('lacquer', [(0,0,0,r*.6),(0,L*.18,.006,r*1.1),(0,L*.8,.004 if not hook else -.012,r*.75),(0,L,0 if not hook else -.035,r*.5 if not hook else .002)], 5, (0,0,1))
    p.path('glow_hush', [(0,L*.2,-r*.95),(0,L*.75,-r*.72-(.012 if hook else 0))], .0035, 4); p.cyl('lacquer_edge', r*.8, r*2.1, (0,0,0), (0,pi/2,0), 7, bevel=.002); p.build()
p = kit.Part('FanHub'); p.cyl('lacquer', .060, .085, (0,.02,0), (0,0,0), 8, bevel=.01); p.cyl('glow_hush', .034, .092, (0,.02,0), (0,0,0), 8); p.cyl('lacquer_edge', .018, .11, (0,.02,0), (0,0,0), 6); p.build()
# one blade of the fan, flat in XY, turning round Z at the origin
b = kit.Part('Blade'); K = [(-.012,0),(.012,0),(.020,.20),(.072,.70),(.030,.88),(.0,.95),(-.030,.88),(-.056,.70),(-.018,.20)]
b.poly('blackglass', K, .010, (0,0,0), (-pi/2,0,0), .003); b.path('lacquer_edge', [(0,.02,.007),(0,.55,.008),(.006,.90,.006)], .006, 5)
b.path('glow_hush', [(.022,.20,0),(.075,.70,0),(.032,.885,0),(0,.957,0)], .0045, 4); b.build()
e = kit.Part('Ember'); e.lathe('glow_ember', [(.01,-.10),(.055,-.02),(.045,.03),(.012,.12)], 5); e.path('coat_dark', [(.07,0,-.08),(.075,0,.05),(0,0,.14),(-.075,0,.05),(-.07,0,-.08)], .008, 5); e.build()
b = kit.Part('Tracer'); b.box('glow_lens', (.02,1,.02), (0,0,0), bevel=0); b.build(outline=False)
# ---- things on the street, origin at the centre of gravity
def tin(n, m, r, h):
    p = kit.Part(n); p.lathe('tin', [(r*.94,-h/2),(r,-h/2+.006),(r,h/2-.006),(r*.94,h/2)], 14); p.lathe(m, [(r+.001,-h*.36),(r+.002,-h*.35),(r+.002,h*.35),(r+.001,h*.36)], 14); p.box('paper', (r*1.1,.004,h*.34), (0,-r-.001,0), bevel=0); p.build()
tin('TinA','tin_red',.052,.13); tin('TinB','tin_teal',.060,.10); tin('TinC','tin',.11,.24)
p = kit.Part('Bottle'); p.lathe('tin_teal', [(.036,-.14),(.038,-.13),(.038,.02),(.015,.08),(.014,.13),(.018,.135),(.018,.145)], 10); p.build()
p = kit.Part('Crate'); S = .56
for z in (-1,0,1):
    for a in range(4): p.box('wood', (S,.024,.155), (math.sin(a*pi/2)*(S/2-.012),-math.cos(a*pi/2)*(S/2-.012),z*.178), (0,0,a*pi/2), .006)
for sx in (-1,1):
    for sy in (-1,1): p.box('wood_dark', (.05,.05,S-.02), (sx*(S/2-.035),sy*(S/2-.035),0), bevel=.004)
for i in range(4): p.box('wood', (.132,S-.01,.024), (-S/2+.07+i*.140,0,S/2-.03), bevel=.005); p.box('wood_dark', (.132,S-.01,.02), (-S/2+.07+i*.140,0,-S/2+.04), bevel=0)
p.text('ink_flat', 'BAIT', .11, (0,-S/2-.004,-.05), r=.007); p.build()
p = kit.Part('Plank'); p.box('wood', (.50,.024,.13), bevel=.006); p.build()
p = kit.Part('Bin'); p.lathe('metal', [(.20,-.40),(.21,-.39),(.245,.33),(.255,.34),(.255,.36),(.24,.36)], 16)
for i in range(16): a = i*pi/8; p.tube('metal', (.212*math.cos(a),.212*math.sin(a),-.36), (.245*math.cos(a),.245*math.sin(a),.30), .010, 4)
p.lathe('iron', [(.265,.36),(.27,.37),(.25,.40),(.08,.45),(.03,.455)], 16); p.path('iron', [(-.06,0,.45),(-.05,0,.50),(.05,0,.50),(.06,0,.45)], .010, 6); p.build()
p = kit.Part('Bollard'); p.lathe('iron', [(.13,0),(.13,.08),(.085,.12),(.075,.70),(.10,.73),(.10,.77),(.075,.80),(.09,.87),(.05,.95),(.01,.965)], 10); p.lathe('paper', [(.082,.55),(.083,.555),(.081,.64),(.080,.645)], 10); p.build()
p = kit.Part('Skip'); p.box('tin_teal', (1.9,1.1,1.0), (0,0,.62), bevel=.02)
for i in range(6): p.box('iron_dark', (.07,1.16,.86), (-.85+i*.34,0,.62), bevel=.01)
for s in (-1,1): p.box('rubber', (.93,1.16,.06), (s*.48,.02,1.17), (.06,0,0), .015); p.cyl('rubber', .09, .06, (s*.78,-.45,.09), (0,pi/2,0), 10); p.cyl('rubber', .09, .06, (s*.78,.45,.09), (0,pi/2,0), 10)
p.build()
p = kit.Part('Stall')
for x in (-1.15,1.15):
    for y in (-.55,.55): p.box('wood_dark', (.07,.07,2.3 if y > 0 else 2.05), (x,y,1.15 if y > 0 else 1.02), bevel=.008)
p.box('wood', (2.5,1.25,.06), (0,0,.86), bevel=.01); p.box('wood_dark', (2.4,.04,.35), (0,-.58,.66), bevel=.008); p.box('wood', (2.3,1.1,.04), (0,0,.25), bevel=.008); 
for i in range(9): p.box('awning_a' if i%2 else 'tarp', (.30,1.62,.03), (-1.2+i*.30,-.05,2.24), (.17,0,0), 0); p.box('awning_a' if i%2 else 'tarp', (.30,.02,.20), (-1.2+i*.30,-.85,2.00), bevel=0)
p.box('wood_dark', (2.5,.05,.08), (0,.55,2.2)); p.path('ink_flat', [(-1.1,-.5,2.0),(-.3,-.5,1.86),(.4,-.5,1.86),(1.1,-.5,2.0)], .008, 4)
for x in (-.6,0,.55): p.lathe('goods', [(.02,1.86),(.05,1.75),(.05,1.6),(.01,1.5)], 7, (x,-.5,0))
p.build()
p = kit.Part('Cabinet'); p.box('helmet', (.75,.42,1.25), (0,0,.68), bevel=.02); p.box('iron_dark', (.82,.50,.10), (0,0,.05), bevel=.01); p.box('hivis', (.77,.44,.10), (0,0,1.12), bevel=.004); p.box('helmet', (.82,.50,.06), (0,0,1.33), bevel=.012)
for s in (-1,1): p.box('stone', (.33,.02,.72), (s*.18,-.215,.62), bevel=.006)
p.cyl('emblem', .07, .02, (0,-.225,.92), (pi/2,0,0), 16)
for k in range(12): a=k*pi/6; p.box('emblem', (.012,.015,.026), (math.sin(a)*.09,-.225,.92+math.cos(a)*.09), (0,a,0), 0)
p.build()
p = kit.Part('Barrier'); 
for z in (.55,.92): 
    for i in range(8): p.box('hivis' if i%2 else 'reflect', (.25,.035,.20), (-.875+i*.25,0,z), bevel=0)
for x in (-.75,.75): p.path('iron', [(x,-.32,0),(x,0,1.08),(x,.32,0)], .022, 6)
p.build()
kit.export('gear')

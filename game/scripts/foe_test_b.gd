extends Node
## Test of fuseman, ticker, stoker and foreman: godot --headless --fixed-fps 60 --path game res://foe_test_b.tscn -- --lab --foe=stoker [--do=comes,dodge,..] [--shots]
## Prints numbers. With --shots it takes one picture of every announcing pose instead (needs a screen).
const MINE := ["fuseman", "ticker", "stoker", "foreman"]
const HOME := Vector3(0, .02, -31)
var g: Game
var p: Player
var cam := Camera3D.new()
var kinds: Array = MINE
var only: Array = []
var shots := false
var ball: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var on_was: Array[bool] = [false, false]
var m := {}
var hp_was := 100.0
var act_was := ""
var act_t := 0.0
var log_ := []

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--foe="): kinds = Array(a.get_slice("=", 1).split(","))
		if a.begins_with("--do="): only = Array(a.get_slice("=", 1).split(","))
		if a == "--shots": shots = true
	g = load("res://main.tscn").instantiate()
	add_child(g)
	for c in g.get_children():
		if c.get_script() and c.get_script().resource_path.ends_with("/lab.gd"): c.free()
	p = g.player
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	seed(7)
	await wait(12)
	await clean()
	for k: String in kinds:
		if shots: await call("pics_" + k)
		else:
			for t: String in ["comes", "dodge", "round", "end"] + get("T_" + k.to_upper()):
				if only.is_empty() or t in only:
					await call(t, k) if t in ["comes", "dodge", "round", "end"] else await call(t)
					await clean()
	get_tree().quit()

const T_FUSEMAN := ["catch_it", "belt_shot", "belt_cut", "drops_it", "grab_throw"]
const T_TICKER := ["halved", "ticker_far", "shot_in_air"]
const T_STOKER := ["slips", "into_wall", "into_post", "breaks_stall", "heart_out", "wears_down"]
const T_FOREMAN := ["parry", "side_slash", "grab_boss", "spoils_aim", "half"]

func wait(n: int) -> void:
	for i in n: await get_tree().physics_frame

func clean() -> void:
	p.holding = null
	p.reach = null
	p.tear = -1
	for e: Clockman in g.men + g.fallen: e.queue_free()
	g.men.clear()
	g.fallen.clear()
	for q: Prop in g.props.duplicate():
		if q.kind in ["Charge", "BoilerDoor"]: q.queue_free()
	p.hp = 100
	g.over = false
	p.bot = {}
	p.global_position = HOME
	p.velocity = Vector3.ZERO
	p.clasp_cd = 0
	p.throw_t = 0
	p.cracked = 0
	g.struck = -9
	await wait(20)

func man(kind: String, at: Vector3, awake := true) -> Clockman:
	var e := g.spawn([[at.x, at.z]], false, kind)
	e.yaw = 0.0 if at.z > p.global_position.z else PI
	e.yaw_was = e.yaw
	e.wait = 99
	e.global_position = at
	e.base = at
	e.reset_physics_interpolation()
	e.settle()
	if awake: e.alert(false)
	m = {"slide": 0.0, "sum": 0.0, "n": 0, "stretch": 0.0, "knee": 0, "near": 99.0, "hits": [], "lift": 0.0}
	log_ = []
	on_was = [false, false]
	hp_was = p.hp
	act_was = ""
	return e

func look_at_him(e: Clockman) -> void:
	var v := e.middle() - p.cam.global_position
	p.yaw = atan2(-v.x, -v.z)
	p.pitch = atan2(v.y, Vector2(v.x, v.z).length())

## One tick: follows his feet and joints, his moves, and what they did to you.
func tick(e: Clockman) -> void:
	p.flare = 1.0                             # you are seen all the time, as if under a lamp
	await get_tree().physics_frame
	await get_tree().process_frame
	if not is_instance_valid(e): return
	var act: String = "%s:%s" % [Clockman.S.keys()[e.state], e.doing]
	if act != act_was:
		log_.append("%.2f %s" % [g.time, act])
		if e.doing not in ["leap", "cuts", "charge"]: act_t = g.time       # these belong to the announcement before them
		act_was = act
	if p.hp < hp_was - .01:
		m.hits.append("%s %.0f after %.2f s at %.1f m" % [act, hp_was - p.hp, g.time - act_t, e.global_position.distance_to(p.global_position)])
	hp_was = p.hp
	m.near = minf(m.near, e.global_position.distance_to(p.global_position))
	if e.state >= Clockman.S.HELD: return
	var sk := e.sk
	var X := sk.global_transform
	for j in 2:
		var s := "L" if j == 0 else "R"
		for q: Array in [["thigh", "shin"], ["shin", "foot"], ["arm", "fore"], ["fore", "hand"]]:
			var a: Vector3 = sk.get_bone_global_pose(e.body.id[q[0] + s]).origin
			var b: Vector3 = sk.get_bone_global_pose(e.body.id[q[1] + s]).origin
			m.stretch = maxf(m.stretch, absf(a.distance_to(b) - e.body.rest[q[0] + s].origin.distance_to(e.body.rest[q[1] + s].origin)))
		var foot: Transform3D = X * sk.get_bone_global_pose(e.body.id["foot" + s])
		var b: Vector3 = foot.origin + X.basis * (sk.get_bone_global_pose(e.body.id["foot" + s]).basis * e.body.rest["foot" + s].basis.inverse()) * Clockman.BALL
		var on: bool = e.swing[j] < 0 and e.airy < .02 and e.is_on_floor()
		if on and on_was[j]:
			var l := Vector2(b.x - ball[j].x, b.z - ball[j].z).length()
			if l > m.slide:
				m.slide = l
				m.slide_at = act + " %.1f m/s" % e.spd
			m.sum += l
			m.n += 1
		ball[j] = b
		on_was[j] = on
		var hip := sk.get_bone_global_pose(e.body.id["thigh" + s]).origin
		var kn := sk.get_bone_global_pose(e.body.id["shin" + s]).origin
		var an := sk.get_bone_global_pose(e.body.id["foot" + s]).origin
		if (kn - hip.lerp(an, .5)).z > .01: m.knee += 1

func say(t: String, x: String) -> void: print("FB %-12s | %s" % [t, x])
func feet() -> String: return "foot slide max %.1f mm (%s), mean %.2f mm, stretch %.0f mm, bad knees %d" % [m.slide * 1000, m.get("slide_at", ""), m.sum * 1000 / maxi(1, m.n), m.stretch * 1000, m.knee]

# ---------------------------------------------------------------- for everyone
## You stand still for 14 seconds.
func comes(k: String) -> void:
	var e := man(k, Vector3(.6, 0, -20))
	var t0 := g.time
	var there := -1.0
	for i in 60 * 14:
		look_at_him(e)
		await tick(e)
		if there < 0 and e.global_position.distance_to(p.global_position) < e.near_you + .6: there = g.time - t0
		if p.hp < 40:
			p.hp = 100
			hp_was = 100
		if not is_instance_valid(e) or not e.alive(): break
	say(k + " comes", "11 m in %.1f s, nearest %.1f m | hits on you standing: %s" % [there, m.near, m.hits])
	say(k + " feet", feet())
	say(k + " moves", " > ".join(log_.slice(0, 26)))

## You keep strafing round him, changing sides now and then.
func dodge(k: String) -> void:
	var e := man(k, Vector3(.6, 0, -22))
	var s := 1.0
	var moves := 0
	var last := ""
	for i in 60 * 24:
		look_at_him(e)
		# away from the walls: turn round when the next steps lead out of the road
		var x := Basis(Vector3.UP, p.yaw) * Vector3(s, 0, 0)
		var to := p.global_position + x * 1.2
		if absf(to.x) > 3.3 or to.z > -19 or to.z < -38: s = -s
		p.bot = {"move": Vector2(s, 0)}
		var c := charge()                         # half a second after it left his hand you walk away from it
		if c and c.get_meta("charge").t > .5:
			var away := Basis(Vector3.UP, p.yaw).inverse() * ((p.global_position - c.global_position) * Vector3(1, 0, 1)).normalized()
			p.bot = {"move": Vector2(away.x, away.z)}
		await tick(e)
		if last != act_was and e.doing in ["throw", "wind", "smash", "paws", "aim", "cane", "kick", "flurry"]: moves += 1
		last = act_was
		if p.hp < 40: p.hp = 100
		hp_was = p.hp
		if not e.alive(): break
	say(k + " dodge", "strafing 24 s: %d attacks, %d hit: %s" % [moves, m.hits.size(), m.hits])
	say(k + " feet", feet())

## On his round, then suspicious, then sure.
func round(k: String) -> void:
	p.global_position = Vector3(0, .02, -48)
	var e := man(k, Vector3(1.5, 0, -20), false)
	e.route = [Vector3(1.5, 0, -20), Vector3(-1.5, 0, -28)] as Array[Vector3]
	e.leg = 1
	e.wait = .3
	for i in 60 * 6: await tick(e)
	var f := feet()
	var went := e.global_position
	e.suspect(Vector3(0, 0, -32))
	for i in 150: await tick(e)
	p.global_position = Vector3(0, .02, -33)
	p.reset_physics_interpolation()
	var t0 := g.time
	while g.time - t0 < 8 and not e.fighting(): await tick(e)
	say(k + " round", "walked to %s; %s | sure of you after %.1f s | %s" % [went.snappedf(.1), " > ".join(log_.slice(0, 6)), g.time - t0, f])

func left_over(e: Clockman) -> String:
	var l := 0
	for o: Light3D in e.find_children("*", "Light3D", true, false): l += int(o.light_energy > 0)
	var s := 0
	for o: AudioStreamPlayer3D in e.find_children("*", "AudioStreamPlayer3D", true, false): s += int(o.playing)
	return "lights %d, sounds %d, body in the way %s, clouds %d, lying still %s" % [l, s, e.collision_layer != 0 or not e.shape.disabled, e.find_children("*", "GPUParticles3D", true, false).size(), e.lying]

## Shot dead: what stays behind?
func end(k: String) -> void:
	var e := man(k, Vector3(.3, 0, -26))
	for i in 40: await tick(e)
	var n := 0
	while e.alive() and n < 60:
		e.hurt(28, Vector3.BACK, e.middle(), "gun") if e.state != Clockman.S.DEAD else null
		n += 1
		await tick(e)
	var before := g.props.size()
	for i in 60 * 7: await tick(e)
	say(k + " end", "%d shots | after 7 s: %s, pieces under him %d, props %d>%d" % [n, left_over(e), g.loose.find_children("*", "RigidBody3D", false, false).size() - g.props.size(), before, g.props.size()])

# ---------------------------------------------------------------- fuseman
func charge() -> Prop:
	for q in g.props:
		if q.kind == "Charge": return q
	return null

func catch_it() -> void:
	var e := man("fuseman", Vector3(.2, 0, -22.5)) as Fuseman
	e.throw_in = 0
	var got := false
	var t0 := 0.0
	var t1 := 0.0
	var line := ""
	for i in 60 * 9:
		var c := charge()
		p.bot = {}
		if c and not got:
			if t0 == 0: t0 = g.time
			var v := c.global_position - p.cam.global_position
			p.yaw = atan2(-v.x, -v.z)
			p.pitch = atan2(v.y, Vector2(v.x, v.z).length())
			if g.time - t0 > .45 and p.reach == null and p.holding == null: p.bot = {"clasp": true}
			if p.holding == c:
				got = true
				t1 = g.time
				line = "caught %.2f s after it left his hand, fuse left %.2f s" % [t1 - t0, c.get_meta("charge").fuse]
		elif got:
			look_at_him(e)
			if g.time - t1 > .4 and p.holding: p.bot = {"clasp": true}
			if not e.alive():
				line += ", thrown back: dead (%s) %.2f s after the catch, damage to you %.0f" % [e.fell, g.time - t1, 100 - p.hp]
				break
		await tick(e)
	say("fuseman catch", line if got else "never caught, hp %.0f" % p.hp)

func belt_shot() -> void:
	var e := man("fuseman", Vector3(.2, 0, -22)) as Fuseman
	var o := man("clockman", Vector3(1.6, 0, -21.5))
	o.cool = 99
	for i in 20: await tick(e)
	var t0 := g.time
	e.hurt(28, Vector3.BACK, e.global_position + Vector3.UP * 1.0 * e.body.tall, "gun")
	while e.alive() and g.time - t0 < 4: await tick(e)
	await wait(5)
	say("fuseman belt", "shot in the belt: he goes up after %.2f s (%s, parts off %d), the clockman beside him hp %.0f, you at %.1f m lose %.0f" % [g.time - t0, e.fell, e.gone, o.hp, p.global_position.distance_to(e.global_position), 100 - p.hp])

func belt_cut() -> void:
	var e := man("fuseman", Vector3(.1, 0, -28.6)) as Fuseman
	e.throw_in = 9
	var t0 := -1.0
	for i in 200:
		look_at_him(e)
		p.bot = {"move": Vector2(0, 1) if t0 > 0 else Vector2.ZERO}
		if i == 5: p.bot = {"fan": true, "move": Vector2(-1, 0)}
		await tick(e)
		if t0 < 0 and e.belt > 0: t0 = g.time
		if not e.alive(): break
	say("fuseman cut", "belt lit %s, up after %.2f s, you ran back to %.1f m and lost %.0f" % [t0 > 0, g.time - t0, p.global_position.distance_to(e.global_position), 100 - p.hp])

func drops_it() -> void:
	var e := man("fuseman", Vector3(.2, 0, -22)) as Fuseman
	e.throw_in = 0
	while not e.burning: await tick(e)
	e.hurt(28, Vector3.BACK, e.global_position + Vector3.UP * 1.45, "gun")
	await tick(e)
	var had := charge() != null
	for i in 150: await tick(e)
	say("fuseman drop", "hit with a lit charge in hand: it falls %s, his hp after %.0f, alive %s" % [had, e.hp, e.alive()])

func grab_throw() -> void: await grab_and_throw("fuseman")

func grab_and_throw(k: String) -> float:
	var e := man(k, Vector3(.1, 0, -27.2))
	e.cool = 99
	if e is Fuseman: e.throw_in = 9
	if e is Ticker: e.leap_in = 9
	for i in 30:
		look_at_him(e)
		p.bot = {"clasp": i == 4}
		await tick(e)
	var held := p.holding == e
	p.yaw = PI
	p.pitch = .12
	for i in 60: await tick(e)
	var lit := left_over(e)
	p.bot = {"clasp": true}
	await tick(e)
	p.bot = {}
	var a := e.middle()
	var top := 0.0
	for i in 200:
		await tick(e)
		if is_instance_valid(e) and e.bones.has("chest"): top = maxf(top, e.bones.chest.linear_velocity.length())
	var far := a.distance_to(e.middle())
	say(k + " thrown", "held %s (%s), flew %.1f m, fastest %.0f m/s" % [held, lit, far, top])
	return far

# ---------------------------------------------------------------- ticker
func halved() -> void:
	var e := man("ticker", Vector3(2.0, 0, -26.5)) as Ticker
	e.leap_in = 0
	e.tried = 9
	var line := "no leap"
	for i in 400:
		look_at_him(e)
		p.bot = {}
		if e.leaping() and e.st > .10: p.bot = {"fan": true, "move": Vector2(-1, 0)}
		await tick(e)
		if not e.alive():
			line = "cut %.2f s into the leap at height %.2f: parts off %d (waist %s), you lost %.0f" % [e.st, e.global_position.y, e.gone, not e.whole("waist"), 100 - p.hp]
			break
	say("ticker halved", line)

func ticker_far() -> void: await grab_and_throw("ticker")

func shot_in_air() -> void:
	var e := man("ticker", Vector3(2.0, 0, -26.5)) as Ticker
	e.leap_in = 0
	e.tried = 9
	while not e.leaping(): await tick(e)
	for i in 12: await tick(e)
	e.hurt(28, Vector3.BACK, e.middle(), "gun")
	for i in 60: await tick(e)
	say("ticker shot", "shot in the air: hp %.0f, state %s, on the floor %s, you lost %.0f" % [e.hp, act_was, e.is_on_floor(), 100 - p.hp])

# ---------------------------------------------------------------- stoker
func slips() -> void:
	var e := man("stoker", Vector3(.1, 0, -27.2)) as Stoker
	e.charge_in = 99
	for i in 4: await tick(e)
	var z := e.global_position.z
	for i in 45:
		look_at_him(e)
		p.bot = {"clasp": i == 4}
		await tick(e)
		z = maxf(z, e.global_position.z)
	say("stoker slips", "held %s, pushed back %.2f m, hp %.0f, state %s" % [p.holding != null, z + 27.2, e.hp, act_was])

func run_at(from: Vector3, you: Vector3) -> Stoker:
	p.global_position = you
	p.reset_physics_interpolation()
	var e := man("stoker", from) as Stoker
	e.charge_in = 0
	e.yaw = atan2(from.x - you.x, from.z - you.z)
	e.yaw_was = e.yaw
	return e

func charge_test(t: String, from: Vector3, you: Vector3, aside: Vector2) -> Stoker:
	var e := run_at(from, you)
	var a := Vector3.INF
	var shut := -1.0
	var opened := -1.0
	var far := 0.0
	for i in 60 * 7:
		look_at_him(e)
		p.bot = {"move": aside if e.doing == "charge" or e.doing == "paws" and e.st > Stoker.LOCKS else Vector2.ZERO}
		await tick(e)
		if e.doing == "charge" and a == Vector3.INF: a = e.global_position
		if a != Vector3.INF and opened < 0: far = a.distance_to(e.global_position)
		if e.open and opened < 0: opened = g.time
		if opened > 0 and not e.open:
			shut = g.time
			break
		if e.doing == "skid": break
	say(t, "ran %.1f m, stunned %s for %.1f s, you lost %.0f | %s | %s" % [far, opened > 0, shut - opened, 100 - p.hp, " > ".join(log_.slice(0, 8)), feet()])
	return e

func into_wall() -> void: await charge_test("stoker wall", Vector3(2.0, 0, -30), Vector3(-4.8, .16, -28.9), Vector2(-1, 0))
func into_post() -> void: await charge_test("stoker post", Vector3(2.5, 0, -37.5), Vector3(4.42, .16, -32.5), Vector2(1, 0))
func breaks_stall() -> void:
	var n: int = g.dress.fixed.filter(func(x: Node) -> bool: return x.kind == "Stall").size()
	await charge_test("stoker stall", Vector3(-1.0, 0, -26.0), Vector3(3.3, .02, -26.0), Vector2(-1, 0))
	await wait(30)
	say("stoker stall", "stalls standing %d > %d" % [n, g.dress.fixed.filter(func(x: Node) -> bool: return x.kind == "Stall").size()])

func heart_out() -> void:
	var e := man("stoker", Vector3(.1, 0, -27.4)) as Stoker
	for i in 4: await tick(e)
	e.way = Vector3(0, 0, -1)
	e._crash(e.global_position + Vector3.UP)
	await tick(e)
	var h := e.hp
	e.hurt(28, Vector3.BACK, e.middle(), "gun")
	h -= e.hp
	for i in 40:
		look_at_him(e)
		p.bot = {"clasp": i == 6}
		await tick(e)
	var has: bool = p.holding is Prop and p.holding.kind == "BoilerDoor"
	p.bot = {"clasp": true}
	await tick(e)
	p.bot = {}
	for i in 60 * 6: await tick(e)
	say("stoker heart", "a shot of 28 takes %.0f while open | claw: dead %s (%s), door in the claw %s, thrown after: %s | %s" % [h, not e.alive(), e.fell, has, p.holding == null, left_over(e)])

func wears_down() -> void:
	var e := man("stoker", Vector3(.1, 0, -28.6)) as Stoker
	e.charge_in = 99
	var n := 0
	var lost := 0.0
	var t0 := g.time
	while e.alive() and g.time - t0 < 40:
		look_at_him(e)
		p.bot = {"fan": p.slash_t < 0 and p.charge < 0}
		var h := e.hp
		await tick(e)
		if e.hp < h: n += 1
		lost += maxf(0, 100 - p.hp)
		p.hp = 100
		hp_was = 100
	say("stoker slashed", "%d cuts in %.1f s bring him down, cost you %.0f standing there, state moves %d" % [n, g.time - t0, lost, log_.size()])

# ---------------------------------------------------------------- foreman
func parry() -> void:
	var e := man("foreman", Vector3(.1, 0, -28.7)) as Foreman
	e.whistle_in = 99
	e.shot_in = 99
	e.state = Clockman.S.FIGHT
	g.struck = g.time + 1.5
	var t0 := 0.0
	var line := ""
	for i in 150:
		look_at_him(e)
		p.bot = {"fan": i == 12}
		if t0 > 0 and g.time - t0 > .1: p.bot = {"move": Vector2(0, 1)}
		var h := e.hp
		await tick(e)
		if e.doing == "answer" and t0 == 0:
			t0 = g.time
			line = "first slash: hp lost %.0f, " % (360 - e.hp)
	say("foreman parry", line + "answers %.2f s later, stepping back you lose %.0f | %s" % [Foreman.ANSWER, 100 - p.hp, " > ".join(log_)])

func side_slash() -> void:
	var e := man("foreman", Vector3(.1, 0, -28.7)) as Foreman
	for i in 5: await tick(e)
	e.yaw = PI * .5
	e.yaw_v = 0
	p.cut = "left"
	e.hurt(50, Vector3.BACK, e.middle(), "slash")
	say("foreman side", "slash from the side takes %.0f" % (360 - e.hp))

func grab_boss() -> void:
	for how: String in ["whole", "stunned", "half"]:
		var e := man("foreman", Vector3(.1, 0, -27.4)) as Foreman
		e.whistle_in = 99
		e.shot_in = 99
		for i in 4: await tick(e)
		if how == "stunned": e.stun(3)
		if how == "half": e.hp = 150
		for i in 40:
			look_at_him(e)
			p.bot = {"clasp": i == 4}
			await tick(e)
		say("foreman grab", "%s: held %s" % [how, p.holding == e])
		await clean()

func spoils_aim() -> void:
	var e := man("foreman", Vector3(.1, 0, -20)) as Foreman
	e.whistle_in = 99
	e.shot_in = 0
	while e.doing != "aim": await tick(e)
	for i in 50: await tick(e)
	e.hurt(30, Vector3.BACK, e.middle(), "prop")
	var s := "%s" % Clockman.S.keys()[e.state]
	for i in 70: await tick(e)
	say("foreman aim", "a light thing of 30 while he aims: %s, you lost %.0f" % [s, 100 - p.hp])

func half() -> void:
	var e := man("foreman", Vector3(.1, 0, -22)) as Foreman
	e.hp = 170
	for i in 60 * 14:
		look_at_him(e)
		await tick(e)
		if p.hp < 40:
			p.hp = 100
			hp_was = 100
	say("foreman half", "hits: %s | %s" % [m.hits, " > ".join(log_.slice(0, 24))])
	say("foreman feet", feet())

# ---------------------------------------------------------------- pictures
## From your own eyes, him at a distance, and from the side close up.
func pic(n: String, e: Clockman, side := 0.0, far := 4.2, warm := 0) -> void:
	var c := e.global_position + Vector3.UP * 1.05
	if side == 0: p.cam.current = true
	else:
		cam.current = true
		cam.fov = 40
		cam.look_at_from_position(c + e.forward().rotated(Vector3.UP, side) * far + Vector3.UP * .35, c)
	g.hud.visible = false
	p.limbs.visible = side == 0
	p.gun.visible = side == 0
	Auto.draw(g, true)
	for i in warm: await tick(e)              # clouds only move while they are drawn
	await RenderingServer.frame_post_draw
	Auto.draw(g, false)
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../review/tmp/fb_%s.png" % n))

func until(e: Clockman, what: String, secs: float, n: String, side := .75, eyes := true) -> void:
	Auto.draw(g, false)
	for i in 900:
		look_at_him(e)
		p.hp = 100
		await tick(e)
		if e.doing == what and e.st >= secs: break
	if e.doing != what: print("FB picture ", n, ": never came")
	if eyes: await pic(n + "_eyes", e)
	await pic(n, e, side)

func pics_fuseman() -> void:
	p.global_position = Vector3(1.6, .16, -15)
	var e := man("fuseman", Vector3(1.0, 0, -25)) as Fuseman
	for i in 25: await tick(e)
	await pic("fuseman_stand", e, .5)
	e.throw_in = 0
	await until(e, "throw", .95, "fuseman_throw")
	await clean()
	e = man("fuseman", Vector3(.2, 0, -29.4)) as Fuseman
	e.throw_in = 9
	await until(e, "kick", .36, "fuseman_kick", 1.2, false)
	await until(e, "kick", .58, "fuseman_kicks", 1.2, false)
	await clean()
	e = man("fuseman", Vector3(.2, 0, -23)) as Fuseman
	for i in 20: await tick(e)
	e.hurt(28, Vector3.BACK, e.global_position + Vector3.UP * e.body.tall, "gun")
	for i in 30: await tick(e)
	await pic("fuseman_belt", e, .5)
	for i in 60:
		await tick(e)
		if not e.alive(): break
	await pic("fuseman_burst", e, 0, 4, 4)

func pics_ticker() -> void:
	print("FB tall ", man("stoker", HOME + Vector3(0, 0, 12), false).body.tall)
	await clean()
	p.global_position = HOME
	var e := man("ticker", Vector3(1.0, 0, -21)) as Ticker
	e.leap_in = 0
	for i in 40: await tick(e)
	await pic("ticker_run", e, 1.1)
	e.tried = 9
	await until(e, "wind", .7, "ticker_wind")
	await until(e, "leap", .3, "ticker_leap", 1.1)
	await until(e, "cuts", .22, "ticker_cut", 1.1, false)

func pics_stoker() -> void:
	p.global_position = Vector3(1.6, .16, -15)
	var e := man("stoker", Vector3(1.0, 0, -25)) as Stoker
	e.charge_in = 99
	for i in 50: await tick(e)
	await pic("stoker_walk", e, .5, 5.0, 40)
	e.charge_in = 0
	await until(e, "paws", .75, "stoker_paws")
	await until(e, "charge", .35, "stoker_charge", 1.0)
	await clean()
	e = man("stoker", Vector3(.2, 0, -28.8)) as Stoker
	e.charge_in = 99
	await until(e, "smash", .80, "stoker_smash", .8)
	await until(e, "smash", 1.02, "stoker_smashed", 1.2, false)
	await clean()
	e = man("stoker", Vector3(.2, 0, -28.0)) as Stoker
	for i in 4: await tick(e)
	e.way = Vector3(0, 0, -1)
	e._crash(e.global_position + Vector3.UP)
	for i in 60: await tick(e)
	await pic("stoker_open", e, .35, 2.6, 40)

func pics_foreman() -> void:
	p.global_position = Vector3(1.6, .16, -15)
	var e := man("foreman", Vector3(1.0, 0, -25)) as Foreman
	e.whistle_in = 99
	e.shot_in = 99
	for i in 40: await tick(e)
	await pic("foreman_walk", e, .5)
	e.shot_in = 0
	await until(e, "aim", 1.0, "foreman_aim", 1.0)
	await clean()
	e = man("foreman", Vector3(.2, 0, -23)) as Foreman
	e.whistle_in = 0
	e.shot_in = 99
	await until(e, "whistle", .7, "foreman_whistle", .5, false)
	e.whistle_in = 99
	await clean()
	e = man("foreman", Vector3(.2, 0, -29.0)) as Foreman
	e.whistle_in = 99
	e.shot_in = 99
	await until(e, "cane", .42, "foreman_cane", .6)
	await clean()
	e = man("foreman", Vector3(.2, 0, -28.7)) as Foreman
	e.whistle_in = 99
	g.struck = g.time + 1
	for i in 10: await tick(e)
	p.cut = "left"
	e.hurt(50, Vector3.BACK, e.middle(), "slash")
	for i in 7: await tick(e)
	await pic("foreman_parry", e, .5)
	await clean()
	e = man("foreman", Vector3(.2, 0, -29.0)) as Foreman
	e.hp = 150
	e.whistle_in = 99
	await until(e, "rage", .8, "foreman_rage", .5, false)
	await until(e, "flurry", .84, "foreman_flurry", .6, false)

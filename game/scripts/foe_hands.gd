extends Clockman
## What the kinds without a carbine share: free hands, things hung on their bones, attacks of several steps, and a clean end.
## Attacks at close quarters run in S.STRIKE, so game.may_strike and may_shoot count them like every other blow; doing says which.
const Kit := preload("res://scripts/foe_kit.gd")
const UP := Vector3.UP
const AHEAD := Vector3.FORWARD
var doing := ""
var step := 0                              # how far the move has come
var gear := {}                             # name -> [thing, the part of him it hangs on]
var lights: Array[Light3D] = []
var power: Array[float] = []               # what each light had while he lived
var voices: Array[AudioStreamPlayer3D] = []
var fade := .5                             # seconds in which his lights go out
var ended := false
var gone_was := 0
var steps_was: Array[bool] = [false, false]
var airy := 0.0                            # his feet do not carry him: a leap, a kick

func _init() -> void: body = preload("res://scripts/foe_body.gd").new()

func start(s: S, what: String) -> void:
	to_state(s)
	doing = what
	step = 0
	struck = false

func over(rest := .7) -> void:
	doing = ""
	aiming = 0
	to_state(S.FIGHT)
	cool = maxf(cool, rest)

# ---------------------------------------------------------------- what hangs on him
## In a hand: along the fingers. Elsewhere at: where it sits on the resting man, looking along -Z.
func hold(n: String, bone: String, at := Transform3D.IDENTITY, as_name := "") -> Node3D:
	var b := BoneAttachment3D.new()
	b.bone_name = bone
	sk.add_child(b)
	var g := Kit.part(n)
	var rest := sk.get_bone_global_rest(body.id[bone])
	if bone.begins_with("hand"):
		var B: Basis = (body.grip[bone] * rest.basis.orthonormalized()).inverse() * Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
		g.transform = Transform3D(B, B * Vector3(0, 0, -.085)) * at
	else: g.transform = rest.affine_inverse() * at
	b.add_child(g)
	gear[as_name if as_name != "" else n] = [g, Parts.OF[bone]]
	return g

func thing(n: String) -> Node3D: return gear[n][0] if gear.has(n) and is_instance_valid(gear[n][0]) else null

func glow(on: Node3D, at: Vector3, col: String, energy: float, reach: float) -> OmniLight3D:
	var l := Kit.lamp(col, energy, reach)
	on.add_child(l)
	l.position = at
	lights.append(l)
	power.append(energy)
	return l

func voice(n: String, db: float, on: Node3D, loops := false) -> AudioStreamPlayer3D:
	var a := Kit.voice(n, db, on, loops)
	voices.append(a)
	return a

## It leaves his hand and falls. Nothing collides with it, and at rest it costs nothing.
func let_fall(n: String, v := Vector3.ZERO) -> void:
	var g := thing(n)
	gear.erase(n)
	if g == null or not g.is_inside_tree(): return
	var X := g.global_transform.orthonormalized()
	var box := Kit.room(g)
	var r := RigidBody3D.new()
	r.collision_layer = 0
	r.collision_mask = 1
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = box.size.max(Vector3.ONE * .03)
	c.position = box.get_center()
	r.add_child(c)
	r.mass = 1.0
	game.loose.add_child(r)
	r.global_transform = X
	var from := g.get_parent()
	g.reparent(r, false)
	g.transform = Transform3D.IDENTITY
	from.queue_free()
	r.linear_velocity = v + UP * 1.2
	r.angular_velocity = Vector3(randf_range(-5, 5), randf_range(-3, 3), randf_range(-5, 5))
	r.sleeping_state_changed.connect(func() -> void: if r.sleeping: r.set_deferred("freeze", true))

func _died(v: Vector3, _how: String) -> void:
	for n: String in drops():
		if gear.has(n): let_fall(n, v * .5)

## What he lets go of when he dies.
func drops() -> Array: return []

func _process(d: float) -> void:
	super(d)
	if state != S.STRIKE and state != S.ACT: doing = ""      # knocked out of it
	if gone != gone_was:                      # what hung on a part that is off comes off as well
		gone_was = gone
		for n: String in gear.keys():
			if gone >> int(gear[n][1]) & 1: let_fall(n, velocity * .3)
	if state == S.HELD: body.top_l = body.top_l.lerp(AHEAD, 1 - exp(-8 * d))
	if state != S.DEAD or ended: return
	for a in voices:
		if is_instance_valid(a): a.queue_free()
	voices.clear()
	var k := maxf(0, 1 - st / fade)
	for i in lights.size():
		if is_instance_valid(lights[i]):
			lights[i].light_energy = power[i] * k
			if k <= 0: lights[i].queue_free()
	if k <= 0:
		ended = true
		lights.clear()

# ---------------------------------------------------------------- moving
func fwd() -> Vector3: return forward()

## Off the ground at once: the floor would hold him otherwise.
func spring(v: Vector3) -> void:
	velocity = v
	move_and_slide()

## The ground gives a thump you feel when it is near.
func thump(k: float, far: float) -> void:
	var l := global_position.distance_to(player.global_position)
	if l < far and player.hp > 0: player.lean_v += Vector3(-k, randf_range(-.3, .3) * k, randf_range(-.6, .6) * k) * pow(1 - l / far, 1.5)

## You are within reach and in front.
func reaches(far: float, front := .5) -> bool:
	var to := player.global_position - global_position
	var up := absf(to.y)
	to.y = 0
	return player.hp > 0 and to.length() < far and up < 1.6 and to.normalized().dot(forward()) > front

func hits(dmg: float, push := 0.0) -> void:
	var to := (player.global_position - global_position) * Vector3(1, 0, 1)
	player.hurt(dmg, global_position)
	player.velocity += to.normalized() * push
	Fx.play("hit", player.global_position, -2)

## True in the tick in which a foot comes down.
func footfall() -> bool:
	var down := false
	for i in 2:
		var on := swing[i] < 0
		if on and not steps_was[i] and moving: down = true
		steps_was[i] = on
	return down

# ---------------------------------------------------------------- poses
## Hips, chest and head. drop: how much lower he stands.
func trunk(c: Dictionary, d: float, chest: Vector3, head: Vector3, k := 10.0, low := 0.0, at := Vector3.ZERO) -> void:
	body.two = 0.0
	body.vels.erase("two")
	body.glide("hip", Vector3(-sin(c.w) * .024 * c.amp, c.hy - low, 0) + at, maxf(k, 14), d)
	body.glide("chest_rot", chest + Vector3(c.lean_x, -c.arm * .08, c.lean_z), k, d)
	body.glide("head_rot", head, k, d)

func right(at: Vector3, dir: Vector3, top: Vector3, k: float, d: float) -> void:
	body.glide("hand_r", at, k, d)
	body.glide("gun_dir", dir, k, d)
	body.glide("gun_top", top, k, d)

func left(at: Vector3, dir: Vector3, top: Vector3, k: float, d: float) -> void:
	body.glide("hand_l", at, k, d)
	body.glide("fing_l", dir, k, d)
	body.glide("top_l", top, k, d)

func both(at: Vector3, dir: Vector3, top: Vector3, k: float, d: float) -> void:
	right(at, dir, top, k, d)
	left(at * Vector3(-1, 1, 1), dir * Vector3(-1, 1, 1), top * Vector3(-1, 1, 1), k, d)

## Arms that swing against the legs. out: how far from the body, bend: how much the elbows are bent (0..1)
func swinging(c: Dictionary, d: float, out := .31, bend := .15, wide := 1.0, k := 9.0) -> void:
	var s: float = cos(c.w) * c.amp * lerpf(.15, .27, c.run) * wide
	var y := lerpf(.98, 1.16, bend)
	var f := Vector3(0, -1, -.25 - bend)
	right(Vector3(out, y + absf(s) * .25, -.05 - bend * .20 + s), f, AHEAD, k, d)
	left(Vector3(-out, y + absf(s) * .25, -.05 - bend * .20 - s), f, AHEAD, k, d)

## Knocked out of step.
func reeling(c: Dictionary, d: float) -> void:
	var a := sin(st * 7) * .06
	trunk(c, d, Vector3(.16 + a, .15, a), Vector3(.25, .2, .15), 9, .05)
	right(Vector3(.44, 1.10 + a, -.10), Vector3(.3, -1, -.3), AHEAD, 8, d)
	left(Vector3(-.42, 1.18 - a, -.14), Vector3(-.3, -1, -.3), AHEAD, 8, d)

## Head for looking about on his round, and for you once he fights.
func gaze(c: Dictionary) -> Vector3:
	if state == S.SUSPECT: return Vector3(0, sin(st * 1.6) * .30, .10)
	if state >= S.FIGHT: return Vector3(c.pit * .8 - .04, 0, 0)
	return Vector3(-.04, sin(st * .55) * .35 * (1.0 if wait > 0 else .35), 0)

## Lifts a foot off its place in the common walk. k 0..1: how much of it counts now.
func foot_to(i: int, at: Vector3, pitch: float, k: float) -> void:
	body.foot[i] = (body.foot[i] as Vector3).lerp(at, k)
	body.foot_pitch[i] = lerpf(body.foot_pitch[i], pitch, k)

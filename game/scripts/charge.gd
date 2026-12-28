extends Node3D
## The burning part of a Fuseman's charge: child of a Prop of kind "Charge". The claw can take it out of the air; then it burns a little longer.
const Kit := preload("res://scripts/foe_kit.gd")
const FUSE := 1.6
const MORE := 1.2                          # what you win by catching it
const RADIUS := 4.4
const YOURS := 3.6                         # and as far as it reaches you
const HURTS := 34.0                        # you, right on top of it
const MEN := 115.0                         # Noonday's men
var p: Prop
var fuse := FUSE
var caught := false
var landed := false
var hot_was := 0.0
var spit := 0.0
var t := 0.0
var glow := Kit.lamp("ff9a3c", 4.0, 5.5)
var star := Kit.star(.75, "ffa040")
var hiss: AudioStreamPlayer3D

## Thrown in a curve that comes down at a place after some time.
static func lob(game: Game, from: Vector3, to: Vector3, secs: float, burnt := 0.0) -> Prop:
	var c := aflame(game, from, FUSE - burnt)
	var g: float = ProjectSettings.get_setting("physics/3d/default_gravity")
	c.p.linear_velocity = (to - from) / secs + Vector3.UP * g * .5 * secs
	c.p.angular_velocity = Vector3(randf_range(-7, 7), randf_range(-3, 3), randf_range(-7, 7))
	return c.p

static func aflame(game: Game, at: Vector3, secs: float) -> Node3D:
	var c: Node3D = load("res://scripts/charge.gd").new()
	c.p = Prop.make("Charge", at, game)
	c.fuse = secs
	c.p.set_meta("charge", c)
	c.p.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	c.p.linear_damp = 0.0
	c.p.continuous_cd = true
	c.p.physics_material_override.bounce = .12
	c.p.physics_material_override.friction = 1.0
	c.p.add_child(c)
	return c

func _ready() -> void:
	add_child(glow)
	glow.position = Vector3(0, 0, -.14)
	add_child(star)
	star.position = glow.position
	hiss = Kit.voice("fuse", -4, self, true)
	hiss.play()

func _physics_process(d: float) -> void:
	t += d
	fuse -= d
	if p.held and not caught:                # snatched: he had not counted on that
		caught = true
		fuse += MORE
	if hot_was > .1 and p.hot <= 0 and not p.held: fuse = 0        # it met a man after you threw it
	hot_was = p.hot
	if not landed and not p.held and not caught and t > .15 and p.global_position.y < Game.ground(p.global_position) + .16:
		landed = true                          # an amber ring says: here, soon
		p.linear_velocity *= Vector3(.25, .4, .25)
		p.angular_damp = 5
		p.linear_damp = 2.0
		Kit.ring(p.global_position, 18, Color("ffb040"), 6.5, .9, .55)
		Fx.play("tin0", p.global_position, -6)
	spit -= d
	if spit <= 0:
		spit = .07 if fuse > .5 else .035
		Fx.burst(global_transform * Vector3(0, 0, -.11), Vector3.UP * .7, 1, Color("ffd070") if randf() < .6 else Color("ff7a28"), 3.0, .45, .30)
	var beat := 9.0 if fuse > .55 else 24.0
	glow.light_energy = 3.6 + sin(t * beat) * 1.8 + randf() * .6
	star.scale = Vector3.ONE * (.8 + .3 * sin(t * beat) + randf() * .25)
	hiss.pitch_scale = lerpf(1.35, .95, clampf(fuse / FUSE, 0, 1))
	if fuse <= 0: burst()

## A bullet sets it off at once.
func shot() -> void: fuse = minf(fuse, .02)

## The Fan bats it away, still burning.
func batted(dir: Vector3) -> void:
	p.push((dir + Vector3.UP * .45).normalized() * p.mass * 13)
	landed = false
	t = 0
	Fx.play("tin1", p.global_position, -2)

func burst() -> void:
	if p.broken: return
	p.broken = true
	set_physics_process(false)
	var at := p.global_position
	var game := p.game
	game.player.lost(p)
	p.queue_free()
	blast(at, game, null)

## Damage falls with the distance, walls keep it off. but: whoever is dealt with already.
static func blast(at: Vector3, game: Game, but: Clockman) -> void:
	var sp := game.get_world_3d().direct_space_state
	var o := at + Vector3.UP * .35
	Fx.light(o + Vector3.UP * .4, Color("ffb060"), 26, 15)
	Fx.play("blast", at, 3)
	Fx.play("lamp_pop", at, 2)
	Fx.burst(o, Vector3.UP * .6, 26, Color("ffd890"), 9, 1.1, .6)
	Fx.burst(o, Vector3.UP, 14, Color("ff7a28"), 6, 1.5, .8)
	Kit.ring(at, 16, Color("8a8074"), 9, 1.5, .7)
	Kit.puff(o, 16, 1.7, 2.6)
	Kit.fire(o + Vector3.UP * .3, 6.5, "ffb060", .30)
	for i in 6: Kit.fire(o + Vector3(randf_range(-.9, .9), randf_range(-.1, 1.3), randf_range(-.9, .9)), randf_range(1.8, 3.4), "ff7a28", randf_range(.28, .55))
	var g := Vector3(at.x, Game.ground(at), at.z)
	if at.y - g.y < 1.2: Dress.scar(g, Vector3.UP, Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU), 2.3, "dent")
	game.on_noise(at, 15)
	var open := func(to: Vector3) -> bool: return sp.intersect_ray(PhysicsRayQueryParameters3D.create(o, to, 1)).is_empty()
	var pl := game.player
	var v := pl.global_position + Vector3.UP * 1.0 - at
	var k := 1 - v.length() / YOURS
	if k > 0 and (open.call(pl.eye()) or open.call(pl.global_position + Vector3.UP * .8)):
		pl.hurt(maxf(4, HURTS * minf(1, k * 1.25)), at)
		pl.velocity += (v * Vector3(1, 0, 1)).normalized() * 8 * k
		game.flash_screen(.35 * k)
	elif v.length() < 14: pl.lean_v += Vector3(-.10, 0, .08) * (1 - v.length() / 14)
	for e: Clockman in game.men.duplicate():
		if e == but: continue
		v = e.middle() - at
		k = 1 - v.length() / RADIUS
		if k <= 0 or not open.call(e.middle()): continue
		var dir := (v.normalized() + Vector3.UP * .35).normalized()
		e.hurt(MEN * minf(1, k * 1.35), dir, e.middle() - v.normalized() * .2, "blast")
		if e.alive() and e.state == Clockman.S.STUN and e.bleed < 0 and e.firm < .9:
			e.velocity = v.normalized() * Vector3(1, 0, 1) * 7 * k + Vector3.UP * 4 * k
			e.move_and_slide()
			if k > .3: pl.topple(e, v)
	for e: Clockman in game.fallen:
		v = e.middle() - at
		if v.length() < RADIUS and e.bones.has("chest"):
			e._lie(false)
			for i in 3: e.shove(e.middle(), (v.normalized() + Vector3.UP * .8) * 2.2 * (1 - v.length() / RADIUS))
	# the nearest things fly or break, the rest only gets a push: no hitch
	var near: Array = []
	for q in game.props:
		if not q.held and not q.broken and q.global_position.distance_to(at) < RADIUS * .85: near.append(q)
	near.sort_custom(func(a: Prop, b: Prop) -> bool: return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	for i in near.size():
		var q: Prop = near[i]
		v = q.global_position - at + Vector3.UP * .4
		k = 1 - v.length() / RADIUS
		if q.has_meta("charge"): q.get_meta("charge").shot()
		elif i < 4: q.struck(v.normalized() * 12 * k, 30)
		elif q.mass < 25: q.push(v.normalized() * 6 * k * q.mass)
	if game.dress:
		for x: Node in game.dress.fixed.duplicate():
			var gap: float = x.gap(at)
			if x.kind == "Window" and gap < 3.0 or x.kind != "Post" and x.kind != "Awning" and gap < 1.5: x.struck(x.nearest(at), (x.nearest(at) - at + Vector3.UP * .1).normalized() * 9, 45)
	for l in game.street.lamps:
		if l.alive and l.head.global_position.distance_to(at) < 2.4: l.smash((l.head.global_position - at).normalized())

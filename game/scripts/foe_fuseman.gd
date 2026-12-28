class_name Fuseman extends "res://scripts/foe_hands.gd"
## Blast suit, belt of charges. Lights one, holds it up, lobs it at where you stand. The claw sends it back; a shot or a level cut
## at his belt lights the belt: a breath later he goes up himself, wherever he is by then.
const Charge := preload("res://scripts/charge.gd")
const LIGHTS := .42                        # the charge burns in his hand from here
const LETS_GO := 1.05
const NEAR := 4.0                          # nearer than this he does not throw
const FAR := 19.0
const KICK := .56
const BELT := .95                          # seconds from the hit on the belt to the burst
var throw_in := 1.2
var belt := -1.0
var spit := 0.0
var fire: OmniLight3D                      # on the charge in his hand, or on his belt
var star: MeshInstance3D
var hiss: AudioStreamPlayer3D
var burning := false                       # the one in his hand
var kick_k := 0.0

func _kind() -> void:
	kind = "fuseman"
	files = ["res://assets/cast/fuseman.glb"]
	full = 130.0
	walk = 1.05
	press = 1.9
	run = 2.8
	near_you = 6.5
	near_wait = 8.5
	strike_at = 0.0                           # the common blow is never used
	shoots = false
	firm = .15
	girth = .06
	flies = .92
	weight = 1.25
	step_db = 3.0
	quick = 1.08

func _dressed() -> void:
	hold("Belt", "hips", Transform3D(Basis.IDENTITY, Vector3(0, 1.02 * body.tall, 0)))
	var c := hold("Charge", "handR")
	c.visible = false
	fire = glow(sk, Vector3.ZERO, "ff9a3c", 0.0, 5.5)
	star = Kit.star(.75, "ffa040")
	star.visible = false
	fire.add_child(star)
	hiss = voice("fuse", -5, sk, true)

func _always(d: float) -> void:
	throw_in -= d
	if burning and state != S.ACT: _slips()       # hit while it burned in his hand: it drops at his feet

## A charge that was already lit falls where he is.
func _slips() -> void:
	burning = false
	aiming = 0
	hiss.stop()
	if thing("Charge"): thing("Charge").visible = false
	var c := Charge.lob(game, bone_at("handR").origin, global_position + forward() * .5, .35, .45)
	c.linear_velocity.y = 1.0

func _fight(d: float, to: Vector3, dist: float, toward: Vector3) -> void:
	if knows and clear and player.hp > 0:
		if dist < 1.9 and game.may_press(self) and game.may_strike():
			start(S.STRIKE, "kick")
			Fx.play("notice", global_position, -8)
			return
		if throw_in <= 0 and dist > NEAR and dist < FAR and game.may_shoot(self) and gone & 8 == 0 and thing("Charge"):
			var busy := false
			for o in game.men: busy = busy or o != self and o is Fuseman and o.doing == "throw"
			if not busy:
				start(S.ACT, "throw")
				return
	near_you = 1.5 if dist < NEAR + .3 else 6.5
	super(d, to, dist, toward)

func _act(_d: float, to: Vector3, dist: float, _toward: Vector3) -> void:
	face = atan2(-to.x, -to.z)
	aiming = maxf(.01, LETS_GO - st)          # counts as aiming, so no more than two do it at once
	lens = clampf(st * 2, 0, 1)
	if st > .12: thing("Charge").visible = step < 2
	if step == 0 and st > LIGHTS:
		step = 1
		burning = true
		hiss.play()
		Fx.play("lamp_zap", bone_at("handR").origin, -8)
		Fx.burst(bone_at("handR").origin, UP, 9, Color("ffd070"), 3.5, .6, .35)
	if step == 1 and st > LETS_GO:
		step = 2
		burning = false
		aiming = 0
		hiss.stop()
		var from := bone_at("handR") * Vector3(0, .15, 0)
		var at := player.global_position + Vector3.UP * .12
		Charge.lob(game, from, at, .62 + clampf(dist, 3, FAR) * .042)
		Fx.play("throw", from, -8)
		throw_in = randf_range(3.0, 4.2)
	if st > LETS_GO + .75: over(.4)

func _strike(_d: float, to: Vector3, _dist: float, toward: Vector3) -> void:
	if st < KICK - .28: face = atan2(-to.x, -to.z)
	if not struck and st > KICK:
		struck = true
		game.struck = game.time
		if reaches(2.15, .78):
			hits(14, 8.5)
			thump(.25, 4)
	if st > 1.35:
		over(.6)
		throw_in = minf(throw_in, .9)           # you flew back: just right for the next one

func _guard(dmg: float, dir: Vector3, at: Vector3, how: String) -> float:
	var y := (at.y - (model.global_position.y if state == S.HELD else global_position.y)) / body.tall
	if thing("Belt") and belt < 0 and (how == "gun" and y > .84 and y < 1.18 or how == "slash" and player.cut in ["left", "right"]): _belt_lit(dir)
	return dmg * (.7 if how == "blast" else .8 if how == "head" else 1.0)

func _belt_lit(dir: Vector3) -> void:
	belt = BELT
	var at := bone_at("hips").origin
	Fx.burst(at, -dir, 16, Color("ffd070"), 5, .8, .5)
	Fx.play("lamp_zap", at, -2)

## Hands on the belt: he knows.
func hurt(dmg: float, dir: Vector3, at: Vector3, how: String) -> void:
	var was := belt
	super(dmg, dir, at, how)
	if was < 0 and belt > 0 and state < S.HELD and bleed < 0:
		state = S.STUN
		st = 0
		stunned = 3.0

func drops() -> Array: return ["Charge"] if thing("Charge") and thing("Charge").visible and not burning else []

func _process(d: float) -> void:
	if burning and state >= S.HELD: _slips()
	super(d)
	if burning or belt > 0:
		var at := (thing("Charge").global_transform * Vector3(0, 0, -.13) if thing("Charge") else bone_at("handR").origin) if burning else bone_at("hips") * Vector3(0, .05, -.2)
		if is_instance_valid(fire):
			fire.light_energy = 3.6 + sin(game.time * (30 if belt > 0 else 11)) * 1.6
			star.visible = true
			star.scale = Vector3.ONE * (.8 + randf() * .4)
			fire.global_position = at
		spit -= d
		if spit <= 0:
			spit = .05
			Fx.burst(at, UP * .8, 1 if burning else 3, Color("ffd070") if randf() < .6 else Color("ff7a28"), 3.0, .5, .35)
	elif is_instance_valid(fire):
		star.visible = false
		if state != S.DEAD: fire.light_energy = 0
	if belt > 0:
		if is_instance_valid(hiss) and not hiss.playing: hiss.play()
		belt -= d
		if belt <= 0: _goes_up.call_deferred()

func _goes_up() -> void:
	belt = 0
	var at := bone_at("hips").origin
	if gear.has("Belt"):
		thing("Belt").get_parent().queue_free()
		gear.erase("Belt")
	if player.holding == self: player.lost(self)
	if alive(): hurt(9999, (UP + (global_position - player.global_position).normalized() * .4).normalized(), at, "blast")
	Charge.blast(at, game, self)

func _upper(d: float, c: Dictionary) -> bool:
	airy = 0
	if state == S.STUN:
		if belt > 0:                              # beats at his belt with both hands
			var a := sin(st * 34)
			trunk(c, d, Vector3(-.42 + a * .05, a * .16, 0), Vector3(-.5, a * .2, 0), 14, .08)
			right(Vector3(.16, 1.08 + a * .07, -.24), Vector3(-.6, -.8, -.4), AHEAD, 24, d)
			left(Vector3(-.16, 1.08 - a * .07, -.24), Vector3(.6, -.8, -.4), AHEAD, 24, d)
		else: reeling(c, d)
	elif state == S.ACT and doing == "throw":
		var lit := smoothstep(LIGHTS - .1, LIGHTS + .25, st)       # hand from the belt up behind the head
		var go := smoothstep(LETS_GO - .13, LETS_GO + .06, st)
		var end := smoothstep(LETS_GO + .28, LETS_GO + .7, st)
		trunk(c, d, Vector3(lerpf(-.16, .20, lit) - .62 * go + .36 * end, lerpf(-.1, -.62, lit) + 1.15 * go - .45 * end, .10 * lit - .16 * go), Vector3(c.pit * .6, .25 * lit - .3 * go, 0), 15, .05 + .05 * go, Vector3(0, 0, .06 * lit - .14 * go + .06 * end))
		var hand := Vector3(.20, 1.06, -.26).lerp(Vector3(.40, 1.82, .16), lit).lerp(Vector3(-.02, 1.50, -.56), go).lerp(Vector3(.30, 1.06, -.12), end)
		var dir := Vector3(-.3, -.9, -.3).lerp(Vector3(.12, .9, .30), lit).lerp(Vector3(-.2, .1, -1), go).lerp(Vector3(0, -1, -.3), end)
		right(hand, dir, Vector3(0, .3, -1).lerp(Vector3(-.2, .9, .2), go), 22, d)
		# the other arm points at where it will land
		left(Vector3(-.13, 1.10, -.28).lerp(Vector3(-.26, 1.50, -.52), lit).lerp(Vector3(-.36, 1.05, .05), go), Vector3(.2, -.4, -1).lerp(Vector3(.05, .12, -1), lit).lerp(Vector3(-.2, -1, 0), go), UP, 14, d)
	elif state == S.STRIKE:
		var up := smoothstep(0, .34, st)
		var go := smoothstep(KICK - .13, KICK, st)
		var end := smoothstep(KICK + .16, KICK + .5, st)
		kick_k = smoothstep(.05, .28, st) * (1 - smoothstep(KICK + .22, KICK + .55, st))
		trunk(c, d, Vector3(-.10 * up + .42 * go - .32 * end, .35 * up - .7 * go + .35 * end, 0), Vector3(-.1, 0, 0), 16, .05, Vector3(-.09 * up * (1 - end), 0, .05 * up - .12 * go * (1 - end)))
		both(Vector3(.46, 1.18 + .10 * up, -.10), Vector3(.5, -.6, -.5), AHEAD, 12, d)
		# knee up to the chest, then the sole straight at you
		foot_to(1, Vector3(.15, .52, .22).lerp(Vector3(.05, .98, -.80), go), lerpf(-.5, 1.15, go), kick_k)
		airy = kick_k
	elif state >= S.FIGHT:                       # heavy, elbows out, hands near the belt
		trunk(c, d, Vector3(-.16 + c.pit * .3, 0, 0), gaze(c), 9, .03)
		swinging(c, d, .37, .55, .6)
	else:
		trunk(c, d, Vector3(-.05 + c.br * .02, 0, 0), gaze(c), 8)
		swinging(c, d, .36, .30, .7)
	return true

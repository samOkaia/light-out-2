class_name Prop extends RigidBody3D
## Loose thing: moves when shot, hit, walked into or thrown. Crates break into planks.
const GEAR := preload("res://assets/gear.glb")
# weight, radius (or half width), height
const KIND := {"TinA": [.25, .055, .13], "TinB": [.25, .062, .10], "TinC": [.6, .11, .24], "Bottle": [.4, .04, .28], "Crate": [9., .28, .56], "Bin": [7., .25, .80], "Plank": [.8, .25, .024]}
var kind := "TinA"
var game: Game
var wide := .1
var held := false
var hot := 0.0                             # seconds during which it still hurts whoever it meets
var last_v := Vector3.ZERO
var quiet := 0.0
var broken := false

static func make(k: String, at: Vector3, g: Game) -> Prop:
	var p := Prop.new()
	p.kind = k
	p.game = g
	p.position = at
	g.loose.add_child(p)
	return p

func _ready() -> void:
	game.props.append(self)
	var k: Array = KIND[kind]
	mass = k[0]
	wide = k[1]
	collision_layer = 2
	collision_mask = 1 | 2 | 32
	add_child(Mats.pick(GEAR, kind))
	Lean.still(self)
	var c := CollisionShape3D.new()
	if kind == "Crate":
		c.shape = BoxShape3D.new()
		c.shape.size = Vector3(.56, .56, .56)
	elif kind == "Plank":
		c.shape = BoxShape3D.new()
		c.shape.size = Vector3(.5, .03, .13)
	else:
		c.shape = CylinderShape3D.new()
		c.shape.radius = k[1]
		c.shape.height = k[2]
	add_child(c)
	continuous_cd = mass < 2
	angular_damp = .8
	contact_monitor = true
	max_contacts_reported = 2
	body_entered.connect(_bump)
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = .7
	physics_material_override.bounce = .25 if mass < 2 else .05
	sleeping_state_changed.connect(func() -> void: set_physics_process(not sleeping))

func _exit_tree() -> void: game.props.erase(self)

func push(impulse: Vector3) -> void:
	sleeping = false
	apply_central_impulse(impulse)
	set_physics_process(true)

func take() -> void:
	held = true
	gravity_scale = 0
	sleeping = false
	set_physics_process(true)

func let_go() -> void:
	held = false
	gravity_scale = 1

func shot(at: Vector3, dir: Vector3, power := 1.0) -> void:
	sleeping = false
	set_physics_process(true)
	apply_impulse(dir * minf(mass * 6, 9) * power + Vector3.UP * mass * 1.2, at - global_position)
	_noise(3.0)
	if kind == "Crate" or kind == "Bottle": smash(dir)

## The Fan goes through it: along the plane with this normal, through this point.
func cut(_at: Vector3, _normal: Vector3, dir: Vector3) -> void:
	if kind in ["Crate", "Bottle"]: smash(dir)
	else: push((dir + Vector3.UP * .3) * mass * 6)

func smash(dir: Vector3) -> void:
	if broken: return
	broken = true
	game.player.lost(self)
	if kind == "Bottle":
		Fx.play("glass", global_position, -8)
		Fx.burst(global_position, dir, 12, Color("58b0b0"), 3)
	else:
		Fx.play("wood", global_position, -1)
		Fx.burst(global_position, dir, 10, Color("8a7488"), 4, 1.3)
		_planks.call_deferred(dir)
	queue_free()

func _planks(dir: Vector3) -> void:
	for i in 5:
		var p := Prop.make("Plank", global_position + Vector3(randf_range(-.15, .15), i * .09 - .15, randf_range(-.15, .15)), game)
		p.rotation = Vector3(randf(), randf() * 6, randf())
		p.linear_velocity = dir * randf_range(1, 4.5) + Vector3(randf_range(-1, 1), randf_range(1, 2.5), randf_range(-1, 1))
		p.angular_velocity = Vector3(randf(), randf(), randf()) * 8

func _physics_process(d: float) -> void:
	last_v = linear_velocity
	hot = maxf(0, hot - d)
	quiet = maxf(0, quiet - d)
	if hot > 0 and not held and last_v.length() > 5:
		for l in game.street.lamps:
			if l.alive and l.head.global_position.distance_to(global_position) < .7: l.smash(last_v.normalized())
		for e in game.men:
			if e.middle().distance_to(global_position) < .75:
				e.hurt(60.0 if mass > 2 else 25.0, last_v.normalized(), global_position, "prop")
				hot = 0
				if kind == "Crate": smash(last_v.normalized())
				return

func _bump(_b: Node) -> void:
	var v := last_v.length()
	if v > 1.2: _noise(v)
	if v > 7 and kind in ["Crate", "Bottle"] and not held: smash(last_v.normalized() * .4)

func _noise(v: float) -> void:
	if quiet > 0 or game.time < 1.0: return
	quiet = .12
	Fx.play("wood" if kind in ["Crate", "Plank"] else "tin%d" % (randi() % 2), global_position, clampf(-24 + v * 2.2, -24, -6), .15)

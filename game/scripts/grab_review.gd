extends Node3D
## Can the claw take what you look at, and do throws land where you look?  godot --headless ... res://grab_review.tscn -- --lab
var g: Game
func _ready() -> void:
	g = Game.new()
	add_child(g)
	for c in g.get_children():
		if c.get_script() and String(c.get_script().resource_path).ends_with("lab.gd"): c.queue_free()
	await _ticks(30)
	var p := g.player
	seed(3)
	p.hp = 1e9
	var n := 0; var ok := {"old": 0, "new": 0}; var none := {"old": 0, "new": 0}
	for q: Prop in g.props.duplicate():
		for k in 4:
			var a := randf() * TAU
			var at := q.global_position + Vector3(cos(a), 0, sin(a)) * randf_range(1.6, 4.5)
			if absf(at.x) > 5.0 or at.z > -1 or at.z < -50: continue
			at.y = Game.ground(at)
			var eye := at + Vector3.UP * 1.62
			var spot := q.global_transform.orthonormalized() * (q.room * .5 * Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)))
			var space := g.get_world_3d().direct_space_state
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, spot + (spot - eye).normalized() * .3, 3))
			if hit.is_empty() or hit.collider != q: continue
			p.global_position = at
			p.cam.global_transform = Transform3D(Basis.looking_at(spot - eye), eye)
			n += 1
			p.target = null
			for w: String in ok:
				var got: Node = p._pick(6.0) if w == "new" else _old(p, 6.0)
				if got == q: ok[w] += 1
				elif got == null: none[w] += 1
	print("LAB grab: looks ", n, "  right one: ", ok, "  nothing at all: ", none)
	for m: Array in [["TinA", 12], ["Bottle", 12], ["Crate", 10], ["Drum", 10], ["Barrel", 8]]:
		var far: float = m[1]
		var q := Prop.make(m[0], Vector3(0, 1.4, -5), g) if m[0] in ["TinA", "Bottle", "Crate"] else null
		if q == null:
			for o in g.props:
				if o.kind == m[0]: q = o
			if q == null: continue
			q.take()
			q.global_position = Vector3(0, 1.4, -5)
		await _ticks(2)
		var goal := Vector3(0, 1.2, -5 - far)
		p.global_position = Vector3(0, 0, -4)
		p.cam.global_transform = Transform3D(Basis.looking_at(goal - Vector3(0, 1.62, -4)), Vector3(0, 1.62, -4))
		p.holding = q
		var v := Prop.pace(q.mass)
		var from := q.global_position
		q.let_go()
		q.linear_velocity = p._throw_way(from, v) * v
		p.holding = null
		var best := 99.0; var end := from
		for t in 260:
			await _ticks(1)
			if not is_instance_valid(q): break
			best = minf(best, q.global_position.distance_to(goal)); end = q.global_position
		print("LAB throw %s %.1f kg: %.1f m/s, passes the aim point at %.2f m, comes to rest %.1f m away" % [m[0], q.mass if is_instance_valid(q) else 0.0, v, best, Vector2(end.x - from.x, end.z - from.z).length()])
	var e := g.spawn([[0, -6]])
	await _ticks(5)
	e.grab(Vector3(0, 1.6, -6))
	await _ticks(10)
	var s := e.middle()
	e.release(Vector3(0, .12, -1).normalized() * Player.THROW)
	await _ticks(300)
	print("LAB throw man: %.1f m" % s.distance_to(e.middle()))
	get_tree().quit()
func _ticks(n: int) -> void:
	for i in n: await get_tree().physics_frame
## As it was in playable 3, for comparison.
func _old(p: Player, far: float) -> Node:
	var best: Node = null
	var score := 1.0
	var all: Array = g.men + g.street.lamps + g.props
	for n: Node in all:
		if n is Lamp and not n.alive or n is Prop and n.kind == "Plank": continue
		var c := p._point(n)
		var v := c - p.cam.global_position
		var L := v.length()
		if L > (far + 1.5 if n is Lamp else far): continue
		var a := v.angle_to(p.ahead())
		var lim := (.42 if L < 3 else .24) if n is Clockman else .15
		if a > lim: continue
		var s := a / lim + L * .03 + (0.0 if n is Clockman else .25)
		if s < score and p._open(c, n):
			score = s
			best = n
	return best

class_name Limbs extends Node3D
## The two limbs: a real machine (study and part list in docs/LIMBS.md). Rigid links, never stretched or curved.
## Shoulder of three pins, elbow hinge 0 to 142 degrees with a drive cylinder, ring bearing, wrist, tool.
## The player gives a target for each wrist (want), a direction for the tool (aim) and where the elbow should stand (elbow).
## Order of work each frame: the target point glides, is kept out of walls, the elbow finds free room, then every joint turns
## towards its place no faster than its drive allows. Same movement at 45, 60 and 120 frames a second.
const GEAR := preload("res://assets/gear.glb")
const UP_L := .86                   # shoulder hinge to elbow hinge
const FORE_L := .80                 # elbow hinge to wrist
const REACH := 1.63                 # arm as good as straight
const NEAR := .60                   # and folded to its stop at 142 degrees
const EYE_U := Vector3(0, .085, -.30)     # rear eye of the drive cylinder on the upper link
const EYE_F := Vector3(0, .038, .112)     # eye of the crank on the forearm
const WINCH := Vector3(0, .07, -.36)
const BONE: Array[float] = [.20, .17, .19]
const SHUT := .036                  # angle between two blades of the closed Fan
const OPEN := .280                  # and of the open one
const TOOL := .92                   # wrist to the end of the Fan
const CLAW := .46                   # wrist to the end of the Clasp
const SHOULDER := Vector3(.46, .0, -.02)
const REST: Array[Vector3] = [Vector3(-1.10, -.14, -1.16), Vector3(1.16, -.02, -1.16)]
const REST_AIM: Array[Vector3] = [Vector3(.22, -.45, -1), Vector3(-.10, -.80, -1)]
const REST_UP := Vector3(.62, .62, .48)   # the closed Fan turns its broad side to you
const ELBOW := .14                        # resting elbow: this far outward from straight up
const TRY: Array[float] = [.6, -.6, 1.2, -1.2, 1.9, -1.9]
const HOSE := 32                    # pieces in each hanging cable
const HOSE_LEN := .62                # the free loop round the elbow; the rest is clamped to the links
const LINE := 90                    # pieces of the fired cable
var cam: Camera3D
var want := [null, null]            # world targets of the wrists while the limb is busy
var aim := [null, null]             # where the tool points (world) while the player says so
var elbow := [ELBOW, ELBOW]         # where the elbow stands: 0 above, + outward, - over your head
var pull := [29.0, 72.0]            # how hard a busy limb goes for its target (1/s)
var carry := [Vector2(1, .5), Vector2(1, 1)]  # share of your own step and turn a busy limb rides along with
var quick := [0.0, 0.0]             # 0 the drives work at their normal speed, 1 the latch is off: a strike
var home := [8.5, 8.5]              # how fast each limb goes back to rest (1/s); drops after a blow, then recovers
var tip := [Vector3.ZERO, Vector3.ZERO]      # where claw and Fan hub really are
var vel := [Vector3.ZERO, Vector3.ZERO]
var dirs := [Vector3.FORWARD, Vector3.FORWARD]
var fired := false                  # the claw is off its arm, on the cable
var fly := 0.0                      # speed of the flying claw in m/s; 0: it is being pulled
var body := 0.0                     # half width of what hangs in the claw: it is kept out of walls
var close := .25; var close_want := .25; var spread := .0; var spread_want := .0; var fan_up := Vector3.UP; var fan_up_want = null
var size := .06                     # half width of what the claw closes on
var gait := Vector3.ZERO            # small shift from your own steps, in view space
var t := 0.0; var lit := .2; var crack := 0.0; var glow: ShaderMaterial
var touch := Vector3.ZERO; var touch_n := Vector3.ZERO     # filled by strike()
# parts
var yoke: Array[Node3D] = []; var drum: Array[Node3D] = []; var fork: Array[Node3D] = []; var upper: Array[Node3D] = []; var fore: Array[Node3D] = []
var cyl: Array[Node3D] = []; var rod: Array[Node3D] = []; var ring: Array[Node3D] = []; var wheel: Array[Node3D] = []
var palm: Node3D; var winch: Node3D; var winch2: Node3D; var fingers := []; var hub: Node3D; var blades: Array[Node3D] = []
var hoses := MultiMeshInstance3D.new(); var line := MultiMeshInstance3D.new(); var eye := RayCast3D.new()
var seams: Array[Array] = [[], [], [], []]    # lights of claw, forearm, upper link, shoulder: the gulp runs along them
# state, in view space
var pos: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]     # the gliding target, before walls (world)
var goal_was: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var shift: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]   # how far walls push it away (world)
var pole: Array[Vector3] = [Vector3.UP, Vector3.UP]
var u_: Array[Vector3] = [Vector3.FORWARD, Vector3.FORWARD]
var f_: Array[Vector3] = [Vector3.FORWARD, Vector3.FORWARD]
var elb: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]; var sho: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]; var wri: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var off: Array[float] = [0.0, 0.0]; var off_want: Array[float] = [0.0, 0.0]; var turn_try: Array[int] = [0, 0]; var free_t: Array[float] = [0.0, 0.0]; var tight: Array[float] = [0.0, 0.0]
var narrow: Array[float] = [1.0, 1.0]
var drag: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]; var local: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var swing: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]; var swing_v: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]   # the harness gives: one after-swing
var hang: Array[Vector3] = [Vector3.DOWN, Vector3.DOWN]; var hang_v: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var bend_was: Array[float] = [1.0, 1.0]; var spin: Array[float] = [0.0, 0.0]; var roll: Array[Vector3] = [Vector3.UP, Vector3.UP]
var reel := 0.0; var paid := 0.0; var taut := 0.0; var taut_v := 0.0; var gap := Vector3.ZERO; var blow := 9.0
var fing := PackedFloat32Array([.25, .25, .25]); var fing_v := PackedFloat32Array([0, 0, 0])
var blade_a := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0, 0]); var blade_v := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0, 0])
var cam_was := Transform3D.IDENTITY; var grip_size := .06; var sag := 0.0; var swallow := -1.0; var claw_b := Basis.IDENTITY

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY          # so every part can be placed in world space directly
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 10
	for s in 2:
		yoke.append(_part("Yoke", 3)); drum.append(_part("ShDrum", 3)); fork.append(_part("ShFork", 3)); upper.append(_part("Upper", 2)); fore.append(_part("Fore", 1))
		cyl.append(_part("Cyl", 2)); rod.append(_part("Rod", 2)); ring.append(_part("Ring", 1))
		for i in 2: wheel.append(_part("Pulley", 1))
	winch = _part("Winch", 1)
	winch2 = _part("Winch", 1)
	palm = _part("Palm", 0)
	for f in 3:
		var ch := []
		for k in 3: ch.append(_part("Finger%d" % k, 0))
		fingers.append(ch)
	hub = _part("FanHub", 0)
	for i in 9:
		var b := _part("Blade", 0)
		remove_child(b)
		hub.add_child(b)
		blades.append(b)
		blade_a[i] = (i - 4) * SHUT
	_string(hoses, "HoseBit", HOSE * 4)
	_string(line, "CableBit", LINE)
	line.material_override = Mats.get_mat("glow_hush").duplicate()   # steel with the Hush running in it: it must be seen against the night
	line.material_override.set_shader_parameter("color", Color("a4b6f4"))
	line.material_override.set_shader_parameter("power", .55)
	for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.layers = 4
	eye.enabled = false
	eye.collision_mask = 1
	eye.hit_from_inside = false
	add_child(eye)
	glow = Mats.get_mat("glow_hush")

func _part(n: String, seam: int) -> Node3D:
	var g := Mats.pick(GEAR, n)
	add_child(g)
	for m: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			if m.get_surface_override_material(i) == Mats.get_mat("glow_hush"): seams[seam].append(m)
	return g

## One picture for all pieces of a cable.
func _string(mi: MultiMeshInstance3D, n: String, count: int) -> void:
	var src := Mats.pick(GEAR, n)
	for m: MeshInstance3D in src.get_children():
		if m.name.contains("_line"): continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m.mesh
		mm.instance_count = count
		mi.multimesh = mm
		mi.material_override = m.get_surface_override_material(0)
	src.free()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = 4
	mi.custom_aabb = AABB(Vector3(-100, -20, -150), Vector3(200, 80, 250))
	add_child(mi)

# ---------------------------------------------------------------- what the player asks for
## Slow and small, each limb in its own time, like breathing. View space.
func _rest(s: int) -> Vector3:
	var p := REST[s] + Vector3(sin(t * .53 + s * 2.1) * .016 + sin(t * .31) * .010, sin(t * .71 + s * 1.3) * .022 - sag * .20, sin(t * .43 + s) * .024) + gait
	var x := -1.0 if s == 0 else 1.0
	# in a narrow place the arm folds up in front of the shoulder instead of being squeezed flat
	return p.lerp(Vector3(x * .50, .20, -.86), 1 - narrow[s])

func rest_point(s: int) -> Vector3: return cam.global_transform * _rest(s)

func snap() -> void:
	cam_was = cam.global_transform
	for s in 2:
		var x := -1.0 if s == 0 else 1.0
		pos[s] = rest_point(s)
		goal_was[s] = pos[s]
		vel[s] = Vector3.ZERO
		drag[s] = Vector3.ZERO
		shift[s] = Vector3.ZERO
		swing[s] = Vector3.ZERO
		swing_v[s] = Vector3.ZERO
		pole[s] = Vector3(x * .3, 1, 0).normalized()
		_solve(s, _rest(s), Vector3(x * SHOULDER.x, SHOULDER.y, SHOULDER.z))
		u_[s] = ik_u
		f_[s] = ik_f
		tip[s] = pos[s]
		wri[s] = pos[s]
		local[s] = _rest(s)
		dirs[s] = (cam.global_basis * REST_AIM[s]).normalized()
	fired = false

## Light running up the left limb to the back, 0..1.
func gulp(k: float) -> void: swallow = k

## A push from outside (landing, a blow), in view space.
func jolt(v: Vector3) -> void:
	for s in 2: swing_v[s] += v * .55

## A hard stop of one limb: it swings on once, in the given direction (view space).
func shock(s: int, v: Vector3) -> void: swing_v[s] += v

## Slow, heavy way home after a blow.
func tired(s: int) -> void: home[s] = 4.4

## Does the Fan run into something solid between the last frame and this one? Then touch and touch_n say where, and when (0..1).
## start: the blade may still come out of a wall beside you.
func strike(way: Vector3, start: bool) -> bool:
	var a: Vector3 = want[1] if want[1] != null else tip[1]      # where the blade is about to be: it stops before it is seen inside
	var b: Vector3 = a + (aim[1] if aim[1] != null else dirs[1]) * TOOL
	var first := 2 if blade_was == Vector3.ZERO else 0
	for i in range(first, 3):
		var k := (i + 1) / 3.0
		var q := a if first else hub_was.lerp(a, k)
		var e := b if first else blade_was.lerp(b, k)
		if not _ray(q, e) or eye.get_collider() is Prop: continue        # loose things are cut, not hit like a wall
		var nn := eye.get_collision_normal()
		var at := eye.get_collision_point()
		if nn.y > .7 and at.y < Game.ground(at) + .1: continue            # the street itself never stops it
		var goes := nn.dot(way)
		if goes > .25 and start or e.distance_to(at) < .10 and goes > -.25: continue
		touch = at
		touch_n = nn
		touch_k = k
		return true
	blade_was = b
	hub_was = a
	return false
var touch_k := 1.0
var hub_was := Vector3.ZERO
var blade_was := Vector3.ZERO

func _ray(a: Vector3, b: Vector3) -> bool:
	eye.position = a
	eye.target_position = b - a
	eye.force_raycast_update()
	if not eye.is_colliding(): return false
	var c := eye.get_collider()
	if c is Prop and c.wide < .15:                    # tins and bottles are no obstacle
		eye.add_exception(c)
		eye.force_raycast_update()
		return eye.is_colliding()
	return true

# ---------------------------------------------------------------- every frame
func _process(d: float) -> void:
	if cam == null: return
	d = minf(d, .05)
	if d <= 0: return
	t += d
	crack = maxf(0, crack - d)
	sag = lerpf(sag, 1.0 if crack > 0 else 0.0, 1 - exp(-6 * d))
	grip_size = lerpf(grip_size, size, 1 - exp(-20 * d))
	var cb := cam.global_basis
	var up: Vector3 = fan_up_want if fan_up_want != null else cb * REST_UP
	fan_up = _toward(fan_up, up, 1 - exp(-(30.0 if fan_up_want != null else 5.0) * d))
	_lights(d)
	_small(d)
	var X := cam.global_transform
	var inv := X.affine_inverse()
	var turn := Quaternion(cb.orthonormalized() * cam_was.basis.orthonormalized().inverse())
	var step := X.origin - cam_was.origin
	var n := ceili(d * 240 - .01)
	var h := d / n
	for s in 2:
		var busy: bool = want[s] != null
		home[s] = move_toward(home[s], 8.5, d * 5.5)
		var goal: Vector3 = want[s] if busy else X * _rest(s)
		var w: float = pull[s] if busy else home[s]
		var ride: Vector2 = carry[s] if busy else Vector2(1, .84)
		var arm := Quaternion.IDENTITY.slerp(turn, ride.y)
		var o: Vector3 = cam_was.origin + step * ride.x + arm * (pos[s] - cam_was.origin)
		var p := o
		if s == 0 and fired and fly > 0:              # shot out: straight and fast
			var v := goal - p
			var L := v.length()
			vel[0] = v / maxf(L, .001) * fly
			p = goal if L < fly * d else p + vel[0] * d
		else:                                         # critically damped, exact step: cannot overshoot or jitter at any frame rate
			var v: Vector3 = arm * vel[s]
			var from: Vector3 = cam_was.origin + step * ride.x + arm * (goal_was[s] - cam_was.origin)
			var e := exp(-w * h)
			for i in n:
				var x := p - from.lerp(goal, float(i + 1) / n)
				var c := v + x * w
				p += (x + c * h) * e - x
				v = (v - c * w * h) * e
			vel[s] = v
		goal_was[s] = goal
		if s == 0 and body > 0:                       # what hangs in the claw does not go through walls
			var v := p - pos[0]
			var L := v.length()
			if L > .001 and _ray(pos[0], p + v / L * body):
				var nn := eye.get_collision_normal()
				var deep := body - (p - eye.get_collision_point()).dot(nn)
				if deep > 0:
					p += nn * minf(deep, L + .05)
					var into: float = vel[0].dot(nn)
					if into < 0: vel[0] -= nn * into
		pos[s] = p
		for i in n:
			swing_v[s] += (-swing[s] * 130.0 - swing_v[s] * 8.5) * h     # about 1.8 Hz, dies after one swing
			swing[s] += swing_v[s] * h
		_arm(s, X, inv, d, busy)
	_hang_all(X, d)
	cam_was = X

## Keeps point p (with this much room round it) on this side of whatever is solid. Returns the push it needs.
func _clear(o: Vector3, p: Vector3, room: float) -> Vector3:
	var v := p - o
	var L := v.length()
	if L < .01 or not _ray(o, p + v / L * room): return Vector3.ZERO
	var nn := eye.get_collision_normal()
	var deep := room - (p - eye.get_collision_point()).dot(nn)
	return nn * maxf(0, deep)

var ik_u := Vector3.ZERO; var ik_f := Vector3.ZERO; var ik_e := Vector3.ZERO
## Two rigid links from a to b, elbow on the side of pole[s].
func _solve(s: int, b: Vector3, a: Vector3) -> void:
	var v := b - a
	var L := clampf(v.length(), NEAR, REACH)
	var k := v.normalized()
	var o: Vector3 = pole[s] - k * pole[s].dot(k)
	o = o.normalized() if o.length_squared() > .0004 else k.cross(Vector3.RIGHT).normalized()
	var c := (UP_L * UP_L + L * L - FORE_L * FORE_L) / (2 * UP_L * L)
	ik_u = k * c + o * sqrt(maxf(0, 1 - c * c))
	ik_e = a + ik_u * UP_L
	ik_f = (a + k * L - ik_e) / FORE_L

func _arm(s: int, X: Transform3D, inv: Transform3D, d: float, busy: bool) -> void:
	var x := -1.0 if s == 0 else 1.0
	var eye_at := X.origin
	var k1 := 1 - exp(-10 * d)
	# ---- room beside you: is there space for the shoulder and the resting elbow?
	var side := X * Vector3(x * 1.12, .10, -.55)
	var room := 1.0
	if _ray(eye_at, side): room = clampf((eye_at.distance_to(eye.get_collision_point()) - .42) / .80, 0, 1)
	narrow[s] = lerpf(narrow[s], room, 1 - exp(-(14.0 if room < narrow[s] else 4.0) * d))
	var a := Vector3(x * lerpf(.20, SHOULDER.x, clampf(narrow[s] * 1.6, 0, 1)), SHOULDER.y - .06 * (1 - narrow[s]), SHOULDER.z) + swing[s] * .25
	# ---- target: kept out of walls, tool and all
	var far := s == 0 and fired
	var p: Vector3 = pos[s] + X.basis * swing[s]
	var S := X * a
	if far: p = S + (p - S).limit_length(REACH - .06)
	var need := _clear(eye_at, p, .13)
	var len := TOOL if s == 1 else CLAW
	var to: Vector3 = _tool_dir(s, X, busy, p)
	if not far:
		var q := p + need
		if _ray(q, q + to * len):                     # the tool lies along the wall instead of in it
			var nn := eye.get_collision_normal()
			var deep := len * absf(to.dot(nn)) - (q - eye.get_collision_point()).dot(nn) + .04
			to = (to + nn * clampf(deep / len, 0, 1.2)).normalized()
			if quick[s] < .5: need += nn * clampf(deep * .35, 0, .3)
	shift[s] = shift[s].lerp(need, 1 - exp(-(90.0 if need.length_squared() > shift[s].length_squared() else 7.0) * d))
	p += shift[s]
	p = p.lerp(S + X.basis * Vector3(0, .05, -.55), tight[s] * .8)
	var b := inv * p
	var ab := b - a
	if ab.length_squared() < NEAR * NEAR and shift[s].length_squared() > .0004:
		# too close to fold any further: slips along the wall, upwards, instead of being pushed into it
		var g2 := ab.cross(inv.basis * shift[s]).normalized()
		b += g2 * (1.0 if g2.y >= 0 else -1.0) * sqrt(NEAR * NEAR - ab.length_squared())
	# ---- elbow: where it looks best, or the nearest place that is free
	var ax := (b - a).normalized()
	var ang: float = (elbow[s] if busy else ELBOW) + off[s]
	var g := Vector3(sin(ang) * x, cos(ang), .12)
	g = (g - ax * g.dot(ax)).normalized()
	pole[s] = _toward(pole[s], g, 1 - exp(-(20.0 if quick[s] > .5 else 9.0) * d))
	_solve(s, b, a)
	_room(s, X, a, ax, b, x, d, ang)
	# ---- the drives: shoulder first, elbow a moment later, none faster than it can
	var fast: float = quick[s]
	u_[s] = _turn(u_[s], ik_u, lerpf(9.0, 30.0, fast) * d)
	var e := a + u_[s] * UP_L
	var L := clampf((b - a).length(), NEAR, REACH)
	var f := (a + ax * L - e).normalized()
	f_[s] = _turn(f_[s], f, lerpf(15.0, 46.0, fast) * d)
	# hinge: the forearm turns in the plane of the elbow pin, from straight to its stop
	var pin := u_[s].cross(pole[s])
	pin = pin.normalized() if pin.length_squared() > .0001 else X.basis.x
	var bend := u_[s].angle_to(f_[s])
	# the pin itself stands square to both links, so nothing ever twists
	var both := u_[s].cross(f_[s])
	if both.length() > .06:
		both = both.normalized()
		if both.dot(pin) > 0: both = -both
		pin = _toward(pin, -both, clampf((bend - .06) * 5, 0, 1))
	_place(s, X, a, e, pin, bend, d, to, far)

## Free room for both links? If not, tries other places for the elbow, one per frame; if none is free the arm folds closer.
func _room(s: int, X: Transform3D, a: Vector3, ax: Vector3, b: Vector3, x: float, d: float, ang: float) -> void:
	var S := X * a
	var E := X * ik_e
	var W := X * b
	var out := (E - S.lerp(W, .5)).normalized() * .10
	var hit := _ray(X.origin, E + out) or _ray(E + out * .5, W)
	if not hit:
		tight[s] = move_toward(tight[s], 0, d * 1.5)
		if off_want[s] != 0:
			free_t[s] += d
			if free_t[s] > .35 and _fits(s, X, a, ax, b, x, ang - off[s]):
				free_t[s] = 0
				off_want[s] = 0
	else:
		free_t[s] = 0
		turn_try[s] = (turn_try[s] + 1) % TRY.size()
		var o := TRY[turn_try[s]]
		if _fits(s, X, a, ax, b, x, ang - off[s] + o): off_want[s] = o
		else: tight[s] = move_toward(tight[s], .75, d * 3.0)
	off[s] = lerpf(off[s], off_want[s], 1 - exp(-11 * d))

func _fits(s: int, X: Transform3D, a: Vector3, ax: Vector3, b: Vector3, x: float, ang: float) -> bool:
	var keep := pole[s]
	var ku := ik_u
	var kf := ik_f
	var g := Vector3(sin(ang) * x, cos(ang), .12)
	pole[s] = (g - ax * g.dot(ax)).normalized()
	_solve(s, b, a)
	var E := X * ik_e
	var out := (E - (X * a).lerp(X * b, .5)).normalized() * .12
	pole[s] = keep
	ik_u = ku
	ik_f = kf
	return not _ray(X.origin, E + out) and not _ray(E + out * .5, X * b)

func _tool_dir(s: int, X: Transform3D, busy: bool, p: Vector3) -> Vector3:
	var cb := X.basis
	var to: Vector3
	if aim[s] != null: to = aim[s]
	elif s == 0 and fired: to = (pos[0] - p).normalized() if pos[0].distance_to(p) > .3 else dirs[0]
	elif busy: to = (cb * f_[s] * .5 - cb.z * .5).normalized()
	else:                                             # the hand hangs from the wrist
		var o := REST_AIM[s]
		to = (cb * (Vector3(o.x + sin(t * .59 + s * 1.7) * .04, o.y + sin(t * .41) * .03, o.z).lerp(Vector3(0, .5, -1), 1 - narrow[s]))).normalized()
	return (to - cb * (drag[s] * .07).limit_length(.4 if quick[s] < .5 else .15)).normalized()

func _place(s: int, X: Transform3D, a: Vector3, e: Vector3, pin: Vector3, bend: float, d: float, to: Vector3, far: bool) -> void:
	var cb := X.basis.orthonormalized()
	var u := cb * u_[s]
	var f := cb * f_[s]
	var P := cb * pin
	var S := X * a
	var E := X * e
	var W := E + f * FORE_L
	sho[s] = S
	elb[s] = E
	wri[s] = W
	var x := -1.0 if s == 0 else 1.0
	# ---- shoulder: the drum turns round its upright pin, the fork leans, the link rolls and lifts in the fork
	yoke[s].transform = Transform3D(cb, S)
	var fl := u - cb.y * u.dot(cb.y)
	drum[s].transform = Transform3D(_face(fl.normalized() if fl.length_squared() > .01 else -cb.z, cb.y), S)
	var UB := Basis(P, P.cross(u), -u)
	fork[s].transform = Transform3D(_face((-cb.z - P * -cb.z.dot(P)).normalized().slerp(u, .5), UB.y), S)
	upper[s].transform = Transform3D(UB, S)
	var FB := Basis(P, P.cross(f), -f)
	fore[s].transform = Transform3D(FB.orthonormalized(), E)
	# ---- drive: cylinder and rod look at each other
	var c0 := S + UB * EYE_U
	var c1 := E + FB * EYE_F
	var cv := (c1 - c0).normalized()
	var CB := _face(cv, UB.y)
	cyl[s].transform = Transform3D(CB, c0)
	rod[s].transform = Transform3D(CB, c1)
	# ---- cable wheels turn with the elbow
	spin[s] += (bend - bend_was[s]) * 2.6
	bend_was[s] = bend
	var RB := Basis(Vector3.RIGHT, spin[s])
	wheel[s * 2].transform = Transform3D(UB * RB, E + P * x * -.066)
	wheel[s * 2 + 1].transform = Transform3D(FB * RB, E + FB * Vector3(0, .055, -.70))
	# ---- wrist: at most 100 degrees from the forearm, and no faster than its drive
	if f.dot(to) < -.17:
		var o := (to - f * to.dot(f))
		to = (o.normalized() * .985 - f * .17).normalized() if o.length_squared() > .001 else FB.y
	dirs[s] = _turn(dirs[s], to, lerpf(11.0, 52.0, quick[s]) * d)
	dirs[s] = _toward(dirs[s], to, 1 - exp(-(30.0 if aim[s] != null else 9.0) * d))
	var at := W
	if s == 0:
		if far:
			at = pos[0]
			gap = Vector3.ZERO
			if fly <= 0 and at.distance_to(W) < .10:  # home: the claw locks onto its bearing
				fired = false
				gap = at - W
				paid = 0
				Fx.ui("dry", -9)
				shock(0, Vector3(0, -.15, .5))
				at = W + gap
		else:
			gap *= exp(-26 * d)
			at = W + gap
	tip[s] = at
	var l := cb.inverse() * (at - X.origin)
	drag[s] = drag[s].lerp(((l - local[s]) / d).limit_length(9), 1 - exp(-13 * d))
	local[s] = l
	var tool: Basis
	if s == 0:
		_claw(at, dirs[0], cb)
		tool = claw_b
		winch.transform = Transform3D(FB * Basis(Vector3.RIGHT, -reel), E + FB * WINCH)
	else:
		winch2.transform = Transform3D(FB, E + FB * WINCH)
		tool = _face(dirs[1], fan_up)
		hub.transform = Transform3D(tool, at)
		for i in 9: blades[i].transform = Transform3D(Basis(Vector3.UP, blade_a[i]), Vector3(0, .004 * (i - 4), -.055))
	# ---- the ring bearing carries the roll of the hand; it never jumps when hand and forearm are in line
	var r := tool.y - f * tool.y.dot(f)
	roll[s] = _toward(roll[s] - f * roll[s].dot(f), r, (1 - exp(-20 * d)) * clampf(r.length() * 2, 0, 1))
	ring[s].transform = Transform3D(_face(f, roll[s].normalized()), W - f * .045)

func _claw(b: Vector3, dir: Vector3, cb: Basis) -> void:
	# two fingers above, one below like a thumb; the wrist rolls a little by itself
	claw_b = _face(dir, cb.y) * Basis(Vector3.BACK, PI - .30 * (1 - clampf(close, 0, 1)) + sin(t * .33) * .05)
	palm.transform = Transform3D(claw_b, b)
	var big := clampf((grip_size - .06) / .20, 0, 1)
	for f in 3:
		var a := f * TAU / 3 + PI / 2
		var r := claw_b * Vector3(cos(a), sin(a), 0)
		var p := b + dir * .075 + r * .055
		var side := dir.cross(r).normalized()
		var c := fing[f]
		var open := lerpf(1.0, lerpf(.30, 1.15, big), c)
		for k in 3:
			var late := clampf(c - fing_v[f] * .012 * k, -.3, 1.3)       # outer bones curl a moment later than the inner one
			var v := dir.rotated(side, open + lerpf(-.42, lerpf(-.80, -.66, big), late) * k)
			fingers[f][k].transform = Transform3D(_face(v, r), p)
			p += v * BONE[k]

## Fingers and blades: each on its own spring, one after the other.
func _small(d: float) -> void:
	var n := ceili(d * 240 - .01)
	var h := d / n
	var calm := 1.0 - clampf(absf(close_want - .25) * 4, 0, 1)
	var opening := spread_want > .1
	for i in n:
		for f in 3:
			var w := 34.0 - f * 8.0
			var g := close_want + calm * (sin(t * .83 + f * 2.2) * .08 + sin(t * .37 + f * 1.1) * .06)
			fing_v[f] += ((g - fing[f]) * w * w - fing_v[f] * w * 1.7) * h
			fing[f] += fing_v[f] * h
		for b in 9:
			# opens from the leading blade to the last, shuts all together with a snap
			var w := 58.0 - b * 3.6 if opening else 44.0 + b * 1.5
			var g := (b - 4) * lerpf(SHUT, OPEN, spread_want)
			blade_v[b] += ((g - blade_a[b]) * w * w - blade_v[b] * w * 1.6) * h
			blade_a[b] += blade_v[b] * h
	close = (fing[0] + fing[1] + fing[2]) / 3
	spread = clampf((blade_a[8] / 4 - SHUT) / (OPEN - SHUT), 0, 1)

func _lights(_d: float) -> void:
	var pw := .55 + lit * 2.4
	if crack > 0: pw = 3.0 if fmod(crack, .23) < .06 else .25
	if swallow >= 0: pw = 2.6
	glow.set_shader_parameter("power", pw)
	glow.set_shader_parameter("core", lit * .25)
	if swallow == -1.0: return
	# three swallows of light run from the claw to the back
	var k := fposmod(swallow * 3, 1.0) * 5 - .5
	for i in 4:
		var on := 1.0 if swallow < 0 else .22 + .78 * exp(-(k - i) * (k - i) * 1.6)
		for m: MeshInstance3D in seams[i]: m.set_instance_shader_parameter("on", on)
	swallow = -1.0 if swallow < 0 else -2.0           # must be asked for again every frame

# ---------------------------------------------------------------- cables
func _hang_all(X: Transform3D, d: float) -> void:
	var cb := X.basis
	var n := ceili(d * 240 - .01)
	var h := d / n
	for s in 2:
		# their weight hangs down and lags behind the arm's movement
		var to := Vector3.DOWN - cb * drag[s] * .11 + X.basis * swing[s] * -1.5
		for i in n:
			hang_v[s] += ((to - hang[s]) * 95 - hang_v[s] * 9) * h
			hang[s] += hang_v[s] * h
		var U := upper[s].transform
		var F := fore[s].transform
		for q in 2:
			var y := -1.0 if q == 0 else 1.0
			# clamped along both links, free round the elbow
			var a0 := U * Vector3(y * .060, 0, -.24)
			var a := U * Vector3(y * .060, 0, -.66)
			var b := F * Vector3(y * .046, -.005, -.20)
			var b1 := F * Vector3(y * .042, -.005, -.66)
			var v := b - a
			var c := v.length()
			var deep := sqrt(maxf(0, .375 * c * (HOSE_LEN + q * .06 - c)))      # a parabola as long as the cable
			var o: Vector3 = hang[s] * deep
			var last := a0
			for i in HOSE:
				var p: Vector3
				if i < 8: p = a0.lerp(a, (i + 1) / 8.0)
				elif i < 23:
					var k := (i - 7) / 15.0
					p = a + v * k + o * (4 * k * (1 - k))
				else: p = b.lerp(b1, (i - 22) / 9.0)
				var w := p - last
				var l := maxf(w.length(), .001)
				var B := _face(w / l, cb.x)
				B.z *= l / .05
				hoses.multimesh.set_instance_transform((s * 2 + q) * HOSE + i, Transform3D(B, last))
				last = p
	# ---- the fired cable: a little slack, and it snaps tight when the claw bites
	var at: Vector3 = tip[0] - dirs[0] * .02
	var a: Vector3 = wri[0]
	var v := at - a
	var L := v.length()
	line.visible = fired and L > .05
	reel += (L - paid) / .034 if fired else 0.0
	paid = L if fired else 0.0
	if not line.visible: return
	var goal := .055 if fly > 0 else .012
	for i in n:
		taut_v += ((goal - taut) * 900 - taut_v * 14) * h
		taut += taut_v * h
	var count := mini(LINE, ceili(L / .05))
	var sd := v.cross(Vector3.UP).normalized()
	var last := a
	for i in count:
		var k := float(i + 1) / count
		var p := a + v * k + (Vector3.DOWN * taut * 4 * k * (1 - k) + sd * taut_v * .010 * sin(k * TAU)) * L * .5
		var w := p - last
		var l := w.length()
		var B := _face(w / l, sd)
		var fat := 2.2 + L * k * .55                  # stays visible far away
		B.x *= fat
		B.y *= fat
		B.z *= l / .05
		line.multimesh.set_instance_transform(i, Transform3D(B, last))
		last = p
	line.multimesh.visible_instance_count = count

## The claw bites: the slack comes out of the cable with a jerk.
func bite() -> void:
	fly = 0
	taut_v -= 1.4
	shock(0, Vector3(.1, -.1, -.9))

# ---------------------------------------------------------------- small helpers
static func _face(v: Vector3, up: Vector3) -> Basis:
	if absf(v.dot(up)) > .995: up = Vector3(up.y, up.z, up.x)
	return Basis.looking_at(v, up)

static func _toward(a: Vector3, b: Vector3, k: float) -> Vector3:
	var v := a.lerp(b, k)
	return v.normalized() if v.length_squared() > .01 else b

## Turns a towards b, by no more than this angle.
static func _turn(a: Vector3, b: Vector3, most: float) -> Vector3:
	var w := a.angle_to(b)
	if w <= most or w < .0001: return b
	var ax := a.cross(b)
	if ax.length_squared() < 1e-6: ax = a.cross(Vector3(.31, .8, .5))
	return a.rotated(ax.normalized(), most)

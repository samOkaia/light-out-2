class_name Limbs extends Node3D
## The two limbs. Each is four hard segments laid along an arch of fixed length, so they never flicker.
## Points are in world space; the shoulders ride behind the camera.
## How it moves: the player sets a goal (want). The tip follows on a damped spring, the elbow goes ahead of it,
## the hand trails behind it, and fingers and blades come last. All springs run in small fixed steps,
## so 45, 60 and 120 frames a second give the same movement.
const GEAR := preload("res://assets/gear.glb")
const LEN := [.62, .62, .58, .50]
const BONE: Array[float] = [.20, .17, .19]
const SHUT := .036                  # angle between two blades of the closed Fan
const OPEN := .280                  # and of the open one
const REST_UP := Vector3(.62, .62, .48)      # the closed Fan turns its broad side to you
var cam: Camera3D
var seg := [[], []]; var palm: Node3D; var fingers := []; var hub: Node3D; var blades: Array[Node3D] = []
var tip := [Vector3.ZERO, Vector3.ZERO]; var vel := [Vector3.ZERO, Vector3.ZERO]; var dirs := [Vector3.FORWARD, Vector3.FORWARD]
var want := [null, null]            # world targets while the limb is busy
var aim := [null, null]             # where the hand points (world) while the player says so
var pull := [29.0, 72.0]            # how hard a busy limb goes for its target (1/s)
var carry := [Vector2(1, .5), Vector2(1, 1)]  # share of your own step and turn a busy limb rides along with
var over := 0.0; var cam_was := Transform3D.IDENTITY; var P := PackedVector3Array(); var pts := PackedVector3Array()
var close := .25; var close_want := .25; var spread := .0; var spread_want := .0; var fan_up := Vector3.UP; var fan_up_want = null
var size := .06                     # half width of what the claw closes on
var gait := Vector3.ZERO            # small shift from your own steps, in view space
var fing := PackedFloat32Array([.25, .25, .25]); var fing_v := PackedFloat32Array([0, 0, 0])
var blade_a := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0, 0]); var blade_v := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0, 0])
var drag := [Vector3.ZERO, Vector3.ZERO]     # smoothed speed of the tip in view space: elbow, hand and fingers use it
var local := [Vector3.ZERO, Vector3.ZERO]; var goal_was := [Vector3.ZERO, Vector3.ZERO]; var rise := [.3, .3]
var grip_size := .06;
var t := 0.0; var lit := .2; var glow: ShaderMaterial; var crack := 0.0; var sag := 0.0

func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 10
	P.resize(17)
	pts.resize(5)
	for s in 2:
		for i in 4:
			var g := Mats.pick(GEAR, "Seg%d" % i)
			add_child(g)
			seg[s].append(g)
	palm = Mats.pick(GEAR, "Palm")
	add_child(palm)
	for f in 3:
		var ch := []
		for k in 3:
			var g := Mats.pick(GEAR, "Finger%d" % k)
			add_child(g)
			ch.append(g)
		fingers.append(ch)
	hub = Mats.pick(GEAR, "FanHub")
	add_child(hub)
	for i in 9:
		var b := Mats.pick(GEAR, "Blade")
		hub.add_child(b)
		blades.append(b)
	for i in 9: blade_a[i] = (i - 4) * SHUT
	for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.layers = 4
	glow = Mats.get_mat("glow_hush")

## Slow and small, each limb in its own time, like breathing.
func rest_point(s: int) -> Vector3:
	var o := Vector3(sin(t * .53 + s * 2.1) * .030 + sin(t * .31) * .016, sin(t * .71 + s * 1.3) * .036, sin(t * .43 + s) * .045)
	var base := Vector3(-1.02, .33, -1.36) if s == 0 else Vector3(1.15, .46, -1.36)
	base.y -= sag * .18
	return cam.global_transform * (base + o + gait)

func snap() -> void:
	cam_was = cam.global_transform
	for s in 2:
		tip[s] = rest_point(s)
		goal_was[s] = tip[s]
		local[s] = cam_was.affine_inverse() * tip[s]
		vel[s] = Vector3.ZERO
		drag[s] = Vector3.ZERO

func gulp(_k: float) -> void: pass

## A push from outside (landing, a blow), in view space.
func jolt(v: Vector3) -> void:
	for s in 2: vel[s] += cam.global_basis * v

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
	fan_up = _toward(fan_up, up, 1 - exp(-(24.0 if fan_up_want != null else 7.0) * d))
	var pw := .55 + lit * 2.4
	if crack > 0: pw = 3.0 if fmod(crack, .23) < .06 else .25
	glow.set_shader_parameter("power", pw)
	glow.set_shader_parameter("core", lit * .25)
	_small(d)
	var turn := Quaternion(cb.orthonormalized() * cam_was.basis.orthonormalized().inverse())
	var step := cam.global_position - cam_was.origin
	var inv := cam.global_transform.affine_inverse()
	var n := ceili(d * 240 - .01)
	var h := d / n
	for s in 2:
		var busy: bool = want[s] != null
		var goal: Vector3 = want[s] if busy else rest_point(s)
		# critically damped, exact step: cannot overshoot or jitter at any frame rate
		var w: float = pull[s] if busy else 8.5
		var ride: Vector2 = carry[s] if busy else Vector2(1, .84)
		var arm := Quaternion.IDENTITY.slerp(turn, ride.y)
		tip[s] = cam_was.origin + step * ride.x + arm * (tip[s] - cam_was.origin)
		vel[s] = arm * vel[s]
		var from: Vector3 = cam_was.origin + step * ride.x + arm * (goal_was[s] - cam_was.origin)
		var p: Vector3 = tip[s]
		var v: Vector3 = vel[s]
		var e := exp(-w * h)
		for i in n:
			var g := from.lerp(goal, float(i + 1) / n)
			var x := p - g
			var c := v + x * w
			p = g + (x + c * h) * e
			v = (v - c * w * h) * e
		tip[s] = p
		vel[s] = v
		goal_was[s] = goal
		var l := inv * p
		drag[s] = drag[s].lerp(((l - local[s]) / d).limit_length(9), 1 - exp(-13 * d))
		local[s] = l
		_arch(s, d)
	cam_was = cam.global_transform

## Fingers and blades: each on its own spring, one after the other.
func _small(d: float) -> void:
	var n := ceili(d * 240 - .01)
	var h := d / n
	var calm := 1.0 - clampf(absf(close_want - .25) * 4, 0, 1)
	var opening := spread_want > .5
	for i in n:
		for f in 3:
			var w := 34.0 - f * 8.0
			var g := close_want + calm * (sin(t * .83 + f * 2.2) * .10 + sin(t * .37 + f * 1.1) * .07)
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

func _curve(a: Vector3, chord: Vector3, out: Vector3, side: Vector3, h: float) -> float:
	var sum := 0.0
	for i in 17:
		var q := i / 16.0
		var k := 4 * q * (1 - q)
		P[i] = a + chord * q + (out * h * (1.25 - .5 * q) + side * (1.3 - .6 * q)) * k
		if i > 0: sum += P[i].distance_to(P[i - 1])
	return sum

func _arch(s: int, d: float) -> void:
	var x := -1.0 if s == 0 else 1.0
	var cb := cam.global_transform
	# a slashing Fan comes over the shoulder from above, so its thick end never fills the view
	if s == 1: over = lerpf(over, 1.0 if want[1] != null else 0.0, 1 - exp(-(16.0 if want[1] != null else 5.0) * d))
	var a := cb * Vector3(x * .62, -.10, .55).lerp(Vector3(x * .80, .56, .02), over if s == 1 else 0.0)
	var b: Vector3 = tip[s]
	var chord := b - a
	var L := chord.length()
	var total := 2.32
	var goal := maxf(total, L * 1.04)
	var out := (cb.basis * Vector3(x * .75, .85 + sin(t * .47 + s * 1.9) * .06, 0)).normalized()
	out = (out - chord.normalized() * out.dot(chord.normalized())).normalized()
	var dv: Vector3 = drag[s]
	var side := cb.basis * (dv * .035).limit_length(.20)          # the elbow goes first, the tip follows
	side -= chord.normalized() * side.dot(chord.normalized())
	# height of the arch so that its length fits the segments: length is nearly straight in h squared
	var u1: float = rise[s]
	var l1 := _curve(a, chord, out, side, sqrt(u1))
	for it in 4:
		if absf(l1 - goal) < .0004: break
		var u2 := maxf(0, u1 + (goal - l1) * L * .22)
		var l2 := _curve(a, chord, out, side, sqrt(u2))
		if absf(l2 - l1) > .00001:
			u2 = clampf(u2 + (goal - l2) * (u2 - u1) / (l2 - l1), 0, 4)
			l2 = _curve(a, chord, out, side, sqrt(u2))
		u1 = u2
		l1 = l2
		if u1 <= 0: break
	rise[s] = maxf(u1, .0001)
	var all := l1
	var acc := 0.0
	var j := 0
	var need := 0.0
	pts[0] = P[0]
	for i in range(1, 17):
		var st := P[i].distance_to(P[i - 1])
		while j < 3 and acc + st >= (need + LEN[j]) / total * all:
			need += LEN[j]
			j += 1
			pts[j] = P[i - 1].lerp(P[i], ((need / total * all) - acc) / st)
		acc += st
	while j < 3:
		j += 1
		pts[j] = b
	pts[4] = b
	for i in 4:
		var g: Node3D = seg[s][i]
		var v := pts[i + 1] - pts[i]
		var l := v.length()
		if l < .001: continue
		g.global_transform = Transform3D(_face(v / l, out).scaled_local(Vector3(1, 1, l / LEN[i])), pts[i])
	var to: Vector3
	if aim[s] != null: to = aim[s]
	elif want[s] != null: to = ((b - pts[3]).normalized() * .5 - cb.basis.z * .5).normalized()
	else:                                                         # the hand hangs from the wrist
		var sway := sin(t * .59 + s * 1.7) * .05
		to = cb.basis * (Vector3(.20 + sway, -.30 + sin(t * .41) * .04, -1) if s == 0 else Vector3(-.44 + sway, -.56, -1)).normalized()
	to = (to - cb.basis * (dv * .10).limit_length(.55)).normalized()   # and trails behind it
	dirs[s] = _toward(dirs[s], to, 1 - exp(-(26.0 if aim[s] != null else 13.0) * d))
	if s == 0: _claw(b, dirs[0], cb.basis)
	else:
		hub.global_transform = Transform3D(_face(dirs[1], fan_up), b)
		for i in 9: blades[i].transform = Transform3D(Basis(Vector3.UP, blade_a[i]), Vector3(0, .004 * (i - 4), 0))

func _claw(b: Vector3, dir: Vector3, cb: Basis) -> void:
	# two fingers above, one below like a thumb; the wrist rolls a little by itself
	var B := _face(dir, cb.y) * Basis(Vector3.BACK, PI - .30 * (1 - clampf(close, 0, 1)) + sin(t * .33) * .05)
	palm.global_transform = Transform3D(B, b)
	var big := clampf((grip_size - .06) / .20, 0, 1)
	for f in 3:
		var a := f * TAU / 3 + PI / 2
		var r := B * Vector3(cos(a), sin(a), 0)
		var p := b + dir * .075 + r * .055
		var side := dir.cross(r).normalized()
		var c := fing[f]
		var open := lerpf(1.0, lerpf(.30, 1.15, big), c)
		for k in 3:
			# outer bones curl a moment later than the inner one
			var late := clampf(c - fing_v[f] * .012 * k, -.3, 1.3)
			var bend := lerpf(-.42, lerpf(-.80, -.66, big), late)
			var v := dir.rotated(side, open + bend * k)
			fingers[f][k].global_transform = Transform3D(_face(v, r), p)
			p += v * BONE[k]

static func _face(v: Vector3, up: Vector3) -> Basis:
	if absf(v.dot(up)) > .995: up = Vector3(up.y, up.z, up.x)
	return Basis.looking_at(v, up)

static func _toward(a: Vector3, b: Vector3, k: float) -> Vector3:
	var v := a.lerp(b, k)
	return v.normalized() if v.length_squared() > .01 else b

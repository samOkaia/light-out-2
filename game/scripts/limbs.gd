class_name Limbs extends Node3D
## The two limbs. Each is four hard segments laid along an arch of fixed length, so they never flicker.
## Points are in world space; the shoulders ride behind the camera.
const GEAR := preload("res://assets/gear.glb")
const LEN := [.62, .62, .58, .50]
var cam: Camera3D
var seg := [[], []]; var palm: Node3D; var fingers := []; var hub: Node3D; var blades: Array[Node3D] = []
var tip := [Vector3.ZERO, Vector3.ZERO]; var vel := [Vector3.ZERO, Vector3.ZERO]; var dirs := [Vector3.FORWARD, Vector3.FORWARD]
var want := [null, null]          # world targets while the limb is busy
var stiff := [90.0, 90.0]; var close := .25; var close_want := .25; var spread := .0; var spread_want := .0; var fan_up := Vector3.UP; var fan_up_want := Vector3.UP
var t := 0.0; var lit := .2; var glow: ShaderMaterial; var crack := 0.0; var sag := 0.0
func _ready() -> void:
	top_level = true
	for s in 2: for i in 4: var g := Mats.pick(GEAR, "Seg%d" % i); add_child(g); seg[s].append(g)
	palm = Mats.pick(GEAR, "Palm"); add_child(palm)
	for f in 3: var ch := []; for k in 3: var g := Mats.pick(GEAR, "Finger%d" % k); add_child(g); ch.append(g)
		fingers.append(ch)
	hub = Mats.pick(GEAR, "FanHub"); add_child(hub)
	for i in 9: var b := Mats.pick(GEAR, "Blade"); hub.add_child(b); blades.append(b)
	for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false): m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.layers = 4
	glow = Mats.get_mat("glow_hush")
func rest_point(s: int) -> Vector3:
	var x := -1.0 if s == 0 else 1.0
	var o := Vector3(sin(t * .53 + s * 2.1) * .035 + sin(t * .31) * .02, sin(t * .71 + s * 1.3) * .04, sin(t * .43 + s) * .05)
	return cam.global_transform * (Vector3(x * .80, .20 - sag * .35, -1.42) + o)
func snap() -> void:
	for s in 2: tip[s] = rest_point(s); vel[s] = Vector3.ZERO
func _process(d: float) -> void:
	if cam == null: return
	d = minf(d, .033); t += d; crack = maxf(0, crack - d); sag = lerpf(sag, 1.0 if crack > 0 else 0.0, 1 - exp(-6 * d))
	close = lerpf(close, close_want, 1 - exp(-16 * d)); spread = lerpf(spread, spread_want, 1 - exp(-(30 if spread_want > spread else 9) * d)); fan_up = fan_up.slerp(fan_up_want, 1 - exp(-18 * d)).normalized() if fan_up.dot(fan_up_want) > -.95 else fan_up_want
	var pw := .55 + lit * 2.4
	if crack > 0: pw = 3.0 if fmod(crack, .23) < .06 else .25
	glow.set_shader_parameter("power", pw); glow.set_shader_parameter("core", lit * .7)
	for s in 2:
		var busy: bool = want[s] != null
		var goal: Vector3 = want[s] if busy else rest_point(s)
		var k: float = stiff[s] if busy else 70.0
		# critically damped, exact step: cannot overshoot or jitter at any frame rate
		var w := sqrt(k) * (2.4 if busy else 1.35); var x: Vector3 = tip[s] - goal; var e := exp(-w * d); var c: Vector3 = vel[s] + x * w
		tip[s] = goal + (x + c * d) * e; vel[s] = (vel[s] - c * w * d) * e
		_arch(s, d)
func _arch(s: int, d: float) -> void:
	var x := -1.0 if s == 0 else 1.0
	var cb := cam.global_transform; var a := cb * Vector3(x * .62, -.10, .55); var b: Vector3 = tip[s]
	var chord := b - a; var L := chord.length(); var total := 2.32; var k := maxf(1.0, L * 1.04 / total)
	var out := (cb.basis * Vector3(x * .75, .85, 0)).normalized(); out = (out - chord.normalized() * out.dot(chord.normalized())).normalized()
	# height of the arch so that its length fits the segments
	var lo := 0.0; var hi := 2.0; var P := PackedVector3Array(); P.resize(17)
	for it in 9:
		var h := (lo + hi) * .5; var sum := 0.0
		for i in 17: var q := i / 16.0; P[i] = a + chord * q + out * h * 4 * q * (1 - q) * (1.25 - .5 * q); if i > 0: sum += P[i].distance_to(P[i - 1])
		if sum > total * k: hi = h
		else: lo = h
	var acc := 0.0; var j := 0; var need := 0.0; var start := P[0]; var pts: Array[Vector3] = [P[0]]
	var all := 0.0
	for i in range(1, 17): all += P[i].distance_to(P[i - 1])
	for i in range(1, 17):
		var st := P[i].distance_to(P[i - 1])
		while j < 3 and acc + st >= (need + LEN[j]) / total * all: need += LEN[j]; pts.append(P[i - 1].lerp(P[i], ((need / total * all) - acc) / st)); j += 1
		acc += st
	while pts.size() < 5: pts.append(b)
	pts[4] = b
	for i in 4:
		var g: Node3D = seg[s][i]; var v := pts[i + 1] - pts[i]; var l := v.length()
		if l < .001: continue
		g.global_transform = Transform3D(_face(v / l, out).scaled_local(Vector3(1, 1, l / LEN[i])), pts[i])
	var aim := (cb.basis * Vector3(-x * .18, -.10, -1)).normalized() if want[s] == null else ((b - pts[3]).normalized() * .5 - cb.basis.z * .5).normalized()
	dirs[s] = dirs[s].slerp(aim, 1 - exp(-14 * d)).normalized() if dirs[s].dot(aim) > -.9 else aim
	if s == 0: _claw(b, dirs[0], out, cb.basis)
	else:
		hub.global_transform = Transform3D(_face(dirs[1], fan_up), b)
		for i in 9: blades[i].transform = Transform3D(Basis(Vector3.UP, (i - 4) * (.035 + spread * .245)), Vector3(0, .004 * (i - 4), 0))
func _claw(b: Vector3, dir: Vector3, _o: Vector3, cb: Basis) -> void:
	var B := _face(dir, cb.y); palm.global_transform = Transform3D(B, b)
	for f in 3:
		var a := f * TAU / 3 + PI / 2; var r := B * Vector3(cos(a), sin(a), 0); var p := b + dir * .075 + r * .055
		var side := dir.cross(r).normalized()
		var open := lerpf(1.0, .30, close) + sin(t * 1.1 + f * 1.7) * .035 * (1 - close); var bend := lerpf(-.42, -.80, close)
		for k in 3:
			var v := dir.rotated(side, open + bend * k); fingers[f][k].global_transform = Transform3D(_face(v, r), p); p += v * [.20, .17, .19][k]
static func _face(v: Vector3, up: Vector3) -> Basis:
	if absf(v.dot(up)) > .995: up = Vector3(up.y, up.z, up.x)
	return Basis.looking_at(v, up)

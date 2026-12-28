class_name Body extends RefCounted
## Poses the Clockman's skeleton every frame from a few targets (feet, hands, hips, chest, gaze).
## Feet stay planted because the foot targets move exactly as fast as the ground.
var sk: Skeleton3D; var id := {}; var rest := {}
# pose, all in body space (feet at y = 0, facing -Z)
var hip := Vector3.ZERO; var hip_rot := Vector3.ZERO; var chest_rot := Vector3.ZERO; var head_rot := Vector3.ZERO
var hand_r := Vector3(.36, .95, 0); var gun_dir := Vector3.DOWN; var gun_top := Vector3.FORWARD
var hand_l := Vector3(-.36, .95, 0); var fing_l := Vector3.DOWN; var two := 1.0
var foot := [Vector3(-.135, .10, .02), Vector3(.135, .10, .02)]; var foot_pitch := [0.0, 0.0]; var foot_yaw := [0.0, 0.0]
var knee_out := .12
var drop := 0.0                        # how far the hips come down so the legs reach
var grip := {"handL": Basis(), "handR": Basis()}   # undoes the way each hand rests in the model
var vels := {}                         # speed of every gliding value
# springs that carry hits and swings
var kick := Vector3.ZERO; var kick_v := Vector3.ZERO; var push := Vector3.ZERO; var push_v := Vector3.ZERO

func setup(s: Skeleton3D) -> void:
	sk = s
	for i in s.get_bone_count():
		id[s.get_bone_name(i)] = i
		rest[s.get_bone_name(i)] = s.get_bone_global_rest(i)
	# some people are modelled with their arms out to the side: their hands rest sideways, not down
	for n: String in grip:
		var y: Vector3 = rest[n].basis.y.normalized()
		grip[n] = frame(y if y.y > -.7 else Vector3.DOWN, Vector3.FORWARD).inverse()

## Critically damped glide: starts and stops softly, never overshoots, same at any frame rate.
func glide(n: String, to: Variant, k: float, d: float) -> void:
	var w := k * 1.7
	var x: Variant = get(n) - to
	var e := exp(-w * d)
	var c: Variant = vels.get(n, x * 0.0) + x * w
	set(n, to + (x + c * d) * e)
	vels[n] = (vels.get(n, x * 0.0) - c * w * d) * e

func impulse(rot: Vector3, mv: Vector3) -> void:
	kick_v += rot
	push_v += mv

func springs(d: float) -> void:
	for i in 2:
		var h := d * .5
		kick_v += (-kick * 130 - kick_v * 13) * h
		kick += kick_v * h
		push_v += (-push * 110 - push_v * 14) * h
		push += push_v * h
	kick = kick.limit_length(.9)
	push = push.limit_length(.35)

static func frame(d: Vector3, pole: Vector3) -> Basis:
	var y := d.normalized()
	var x := y.cross(pole)
	if x.length_squared() < 1e-6: x = y.cross(Vector3(.3, .5, .8))
	x = x.normalized()
	return Basis(x, y, x.cross(y))

func _bone(n: String, D: Basis, o: Vector3) -> void:
	sk.set_bone_global_pose(id[n], Transform3D(D * rest[n].basis, o))

func _r(n: String) -> Vector3: return rest[n].origin

func _ik(a: Vector3, b: Vector3, l1: float, l2: float, pole: Vector3) -> Array:
	var v := b - a
	var L := clampf(v.length(), .12, (l1 + l2) * .998)
	var u := v.normalized()
	b = a + u * L
	var p := (pole - u * pole.dot(u)).normalized()
	var c := (l1 * l1 + L * L - l2 * l2) / (2 * l1 * L)
	return [a + u * l1 * c + p * l1 * sqrt(maxf(0, 1 - c * c)), b, p]

func apply() -> void:
	var Dh := Basis.from_euler(hip_rot + kick * .25)
	var Dc := Basis.from_euler(chest_rot + kick)
	var Ds := Dh.slerp(Dc, .5)
	var Dk := Dc.slerp(Basis.from_euler(head_rot + kick * .4), .85)
	var oh := _r("hips") + hip + push + Vector3(0, drop, 0)
	_bone("hips", Dh, oh)
	var os := oh + Dh * (_r("spine") - _r("hips"))
	_bone("spine", Ds, os)
	var oc := os + Ds * (_r("chest") - _r("spine"))
	_bone("chest", Dc, oc)
	_bone("head", Dk, oc + Dc * (_r("head") - _r("chest")))
	for i in 2:
		var s := "L" if i == 0 else "R"
		var x := -1.0 if i == 0 else 1.0
		var sh := oc + Dc * (_r("arm" + s) - _r("chest"))
		var goal: Vector3 = (hand_l if i == 0 else hand_r) + push * .8
		if i == 0 and two > .01: goal = goal.lerp(_support(), two)
		var l1 := _r("arm" + s).distance_to(_r("fore" + s))
		var l2 := _r("fore" + s).distance_to(_r("hand" + s))
		var q := _ik(sh, goal, l1, l2, Dc * Vector3(x * .75, -1.0, .45))
		var rb := frame(_r("fore" + s) - _r("arm" + s), Vector3.BACK)
		var rf := frame(_r("hand" + s) - _r("fore" + s), Vector3.BACK)
		_bone("arm" + s, frame(q[0] - sh, q[2]) * rb.inverse(), sh)
		_bone("fore" + s, frame(q[1] - q[0], q[2]) * rf.inverse(), q[0])
		if i == 1:
			_bone("handR", frame(gun_dir, gun_top) * grip.handR, q[1])
		else:
			# the free hand lies under the fore-end: palm up, fingers across and round it, thumb along the barrel
			var fd := fing_l.slerp(_across(), two) if two > .01 else fing_l
			_bone("handL", frame(fd, gun_dir if two > .5 else Vector3.FORWARD) * grip.handL, q[1])
		var hj := oh + Dh * (_r("thigh" + s) - _r("hips"))
		var g: Vector3 = foot[i]
		var m1 := _r("thigh" + s).distance_to(_r("shin" + s))
		var m2 := _r("shin" + s).distance_to(_r("foot" + s))
		var k := _ik(hj, g, m1, m2, Vector3(x * knee_out, 0, -1).rotated(Vector3.UP, hip_rot.y))
		_bone("thigh" + s, frame(k[0] - hj, k[2]) * frame(_r("shin" + s) - _r("thigh" + s), Vector3.FORWARD).inverse(), hj)
		_bone("shin" + s, frame(k[1] - k[0], k[2]) * frame(_r("foot" + s) - _r("shin" + s), Vector3.FORWARD).inverse(), k[0])
		_bone("foot" + s, Basis.from_euler(Vector3(foot_pitch[i], foot_yaw[i], 0)), k[1])

func _across() -> Vector3:
	return (gun_dir.cross(gun_top).normalized() + gun_dir.normalized() * .45).normalized()

func _support() -> Vector3:
	return hand_r + gun_dir.normalized() * .36 - gun_top.normalized() * .055 - _across() * .085

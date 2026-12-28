class_name Body extends RefCounted
## Poses the Clockman's skeleton every frame from a few targets (feet, hands, hips, chest, gaze).
## Feet stay planted because the foot targets move exactly as fast as the ground.
const HIPS := .99
var sk: Skeleton3D; var id := {}; var rest := {}
# pose, all in body space (feet at y = 0, facing -Z)
var hip := Vector3.ZERO; var hip_rot := Vector3.ZERO; var chest_rot := Vector3.ZERO; var head_rot := Vector3.ZERO
var hand_r := Vector3(.36, .95, 0); var gun_dir := Vector3.DOWN; var gun_top := Vector3.FORWARD
var hand_l := Vector3(-.36, .95, 0); var fing_l := Vector3.DOWN; var two := 1.0
var foot := [Vector3(-.135, .10, .02), Vector3(.135, .10, .02)]; var foot_pitch := [0.0, 0.0]; var foot_yaw := [0.0, 0.0]
var knee_out := .12
var tall := 1.0                        # against a Clockman: every hand and foot target is given in his measure
var drop := 0.0                        # how far the hips come down so the legs reach
var grip := {"handL": Basis(), "handR": Basis()}   # undoes the way each hand rests in the model
var vels := {}                         # speed of every gliding value
# the resting skeleton, measured once
var turn: Array[Basis] = []
var limb: Array[Array] = []            # for left and right: arm, fore, hand, thigh, shin, foot
var undo: Array[Array] = []
var to_arm: Array[Vector3] = []; var to_leg: Array[Vector3] = []; var arm_l: Array[Vector2] = []; var leg_l: Array[Vector2] = []
var to_spine := Vector3.ZERO; var to_chest := Vector3.ZERO; var to_head := Vector3.ZERO
var b_hips := 0; var b_spine := 0; var b_chest := 0; var b_head := 0
var ik_mid := Vector3.ZERO; var ik_end := Vector3.ZERO; var ik_pole := Vector3.ZERO
var tug := {}                          # what the limbs pull at (a cut's name) -> how far the joint gives, in body space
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
	_measure()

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

func _bone(b: int, D: Basis, o: Vector3) -> void:
	sk.set_bone_global_pose(b, Transform3D(D * turn[b], o))

## Where the second bone starts, and the direction in which the joint bends.
func _ik(a: Vector3, b: Vector3, l1: float, l2: float, pole: Vector3) -> void:
	var v := b - a
	var L := clampf(v.length(), .12, (l1 + l2) * .998)
	var u := v.normalized()
	ik_end = a + u * L
	ik_pole = (pole - u * pole.dot(u)).normalized()
	var c := (l1 * l1 + L * L - l2 * l2) / (2 * l1 * L)
	ik_mid = a + u * l1 * c + ik_pole * l1 * sqrt(maxf(0, 1 - c * c))

## Everything about the resting skeleton that never changes, looked up once.
func _measure() -> void:
	turn.resize(sk.get_bone_count())
	for n: String in id: turn[id[n]] = rest[n].basis
	b_hips = id.hips
	tall = snappedf(_r("hips").y / HIPS, .005) if absf(_r("hips").y / HIPS - 1) > .035 else 1.0
	b_spine = id.spine
	b_chest = id.chest
	b_head = id.head
	to_spine = _r("spine") - _r("hips")
	to_chest = _r("chest") - _r("spine")
	to_head = _r("head") - _r("chest")
	for i in 2:
		var s := "L" if i == 0 else "R"
		limb.append([id["arm" + s], id["fore" + s], id["hand" + s], id["thigh" + s], id["shin" + s], id["foot" + s]] as Array[int])
		to_arm.append(_r("arm" + s) - _r("chest"))
		to_leg.append(_r("thigh" + s) - _r("hips"))
		arm_l.append(Vector2(_r("arm" + s).distance_to(_r("fore" + s)), _r("fore" + s).distance_to(_r("hand" + s))))
		leg_l.append(Vector2(_r("thigh" + s).distance_to(_r("shin" + s)), _r("shin" + s).distance_to(_r("foot" + s))))
		undo.append([frame(_r("fore" + s) - _r("arm" + s), Vector3.BACK).inverse(), frame(_r("hand" + s) - _r("fore" + s), Vector3.BACK).inverse(),
			frame(_r("shin" + s) - _r("thigh" + s), Vector3.FORWARD).inverse(), frame(_r("foot" + s) - _r("shin" + s), Vector3.FORWARD).inverse()] as Array[Basis])

func _r(n: String) -> Vector3: return rest[n].origin

func apply() -> void:
	var Dh := Basis.from_euler(hip_rot + kick * .25)
	var Dc := Basis.from_euler(chest_rot + kick)
	var Ds := Dh.slerp(Dc, .5)
	var Dk := Dc.slerp(Basis.from_euler(head_rot + kick * .4), .85)
	var oh := _r("hips") + hip + push + Vector3(0, drop, 0)
	var low: Vector3 = tug.get("waist", Vector3.ZERO)
	_bone(b_hips, Dh, oh + low)
	var os := oh + Dh * to_spine + low * .45
	_bone(b_spine, Ds, os)
	var oc := os + Ds * to_chest - low * .45
	_bone(b_chest, Dc, oc)
	_bone(b_head, Dk, oc + Dc * to_head + tug.get("head", Vector3.ZERO))
	oh += low
	for i in 2:
		var x := -1.0 if i == 0 else 1.0
		var j := limb[i]
		var back := undo[i]
		var arm: Vector3 = tug.get("armL" if i == 0 else "armR", Vector3.ZERO)
		var thigh: Vector3 = tug.get("legL" if i == 0 else "legR", Vector3.ZERO)
		var sh := oc + Dc * to_arm[i] + arm
		var goal: Vector3 = (hand_l if i == 0 else hand_r) * tall + push * .8 + arm * 2.5
		if i == 0 and two > .01: goal = goal.lerp(_support(), two)
		_ik(sh, goal, arm_l[i].x, arm_l[i].y, Dc * Vector3(x * .75, -1.0, .45))
		_bone(j[0], frame(ik_mid - sh, ik_pole) * back[0], sh)
		_bone(j[1], frame(ik_end - ik_mid, ik_pole) * back[1], ik_mid)
		if i == 1:
			_bone(j[2], frame(gun_dir, gun_top) * grip.handR, ik_end)
		else:
			# the free hand lies under the fore-end: palm up, fingers across and round it, thumb along the barrel
			var fd := fing_l.slerp(_across(), two) if two > .01 else fing_l
			_bone(j[2], frame(fd, gun_dir if two > .5 else Vector3.FORWARD) * grip.handL, ik_end)
		var hj := oh + Dh * to_leg[i] + thigh
		_ik(hj, foot[i] + low + thigh * 1.6, leg_l[i].x, leg_l[i].y, Vector3(x * knee_out, 0, -1).rotated(Vector3.UP, hip_rot.y))
		_bone(j[3], frame(ik_mid - hj, ik_pole) * back[2], hj)
		_bone(j[4], frame(ik_end - ik_mid, ik_pole) * back[3], ik_mid)
		_bone(j[5], Basis.from_euler(Vector3(foot_pitch[i], foot_yaw[i], 0)), ik_end)

func _across() -> Vector3:
	return (gun_dir.cross(gun_top).normalized() + gun_dir.normalized() * .45).normalized()

func _support() -> Vector3:
	return hand_r * tall + gun_dir.normalized() * .36 - gun_top.normalized() * .055 - _across() * .085

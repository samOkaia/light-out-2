class_name Severed extends Node3D
## What came off a man: an arm, a leg, a head, or everything below the belt. His own meshes and pose of that moment,
## falling on the engine's own physics with only its own bones. At rest it costs nothing.
var sk := Skeleton3D.new()
var sim: PhysicalBoneSimulator3D
var bones := {}
var ids := {}
var smooth := Settle.new()
var meshes: Array[MeshInstance3D] = []
var cut := ""
var st := 0.0
var lying := false
var pooled := false
var slid := Vector3.ZERO
var lead := ""
var beat := randi() % 4
var speed_was := Vector3.ZERO

static func make(man: Clockman, c: String, v: Vector3, spin: Vector3) -> Severed:
	var p := Severed.new()
	p.cut = c
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	man.game.loose.add_child(p)
	p._build(man, v, spin)
	return p

func _build(man: Clockman, v: Vector3, spin: Vector3) -> void:
	var from := man.sk
	for i in from.get_bone_count():
		sk.add_bone(from.get_bone_name(i))
		ids[from.get_bone_name(i)] = i
	for i in from.get_bone_count():
		sk.set_bone_parent(i, from.get_bone_parent(i))
		sk.set_bone_rest(i, from.get_bone_rest(i))
		sk.set_bone_pose(i, from.get_bone_pose(i))
	add_child(sk)
	sk.global_transform = from.global_transform
	var off: Dictionary = man.kit.off
	var skin: Skin = null
	for m in man.meshes:
		skin = m.skin if skin == null else skin
		var n := String(m.name)
		var o: Mesh = null
		if n == "Shade": o = off.shade.get(cut)
		elif n == "Own" and cut == "head" or n == "OwnGun" and cut == "armR":
			o = m.mesh
			m.visible = false
		elif off.has(n): o = off[n].get(cut)
		if o == null: continue
		var i := _mesh(o, m.skin)
		i.layers = m.layers
		i.cast_shadow = m.cast_shadow
		i.material_override = m.material_override
		if m.material_override == null:
			for s in o.get_surface_count(): i.set_surface_override_material(s, m.get_active_material(s))
		i.set_instance_shader_parameter("on", 0.0)
		i.set_instance_shader_parameter("gone", float(man.gone))
	if man.kit.caps.has(cut + "B"):
		var e := _mesh(man.kit.caps[cut + "B"], skin)
		e.material_override = Gore.me.flesh
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if cut == "waist":                         # a leg that was already off leaves its torn end here
		for l: String in ["legL", "legR"]:
			if man.whole(l) or not man.kit.caps.has(l + "A"): continue
			var e := _mesh(man.kit.caps[l + "A"], skin)
			e.material_override = Gore.me.flesh
			e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Gore.paint_wounds(meshes, man.wounds)
	var names: Array[String] = []
	for n: String in Parts.CUTS[cut][3]:
		if not man.gone >> Parts.OF[n] & 1: names.append(n)
	lead = names[0]
	var r := Clockman.rag(sk, names)
	sim = r[0]
	bones = r[1]
	for n: String in names:
		smooth.add(bones[n], ids[n])
		bones[n].linear_velocity = v * randf_range(.85, 1.1)
		bones[n].angular_velocity = spin
	smooth.lead(sk)
	sk.add_child(smooth)
	_wrap()
	slid = middle()

func _mesh(o: Mesh, skin: Skin) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = o
	i.skin = skin
	sk.add_child(i)
	i.skeleton = NodePath("..")
	meshes.append(i)
	return i

func middle() -> Vector3: return bones[lead].global_position
func bone_at(n: String) -> Transform3D:
	if bones.has(n): return bones[n].global_transform * bones[n].body_offset.affine_inverse()
	return sk.global_transform * sk.get_bone_global_pose(ids[n])

func _wrap() -> void:
	var inv := sk.global_transform.affine_inverse()
	var a := AABB(inv * middle(), Vector3.ZERO)
	for b: PhysicalBone3D in bones.values(): a = a.expand(inv * b.global_position)
	a = a.grow(.55 + minf(bones[lead].linear_velocity.length() * .07, 1.0) + (.35 if bones.size() > 2 else 0.0))
	for m in meshes: m.custom_aabb = a

func _physics_process(d: float) -> void:
	st += d
	beat += 1
	if lying:
		if beat % 4 == 0 and not PhysicsServer3D.body_get_state(bones[lead].get_rid(), PhysicsServer3D.BODY_STATE_SLEEPING):
			lying = false
			smooth.fresh()
			sk.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_IDLE
		return
	smooth.step()
	if beat % 4 == 0: _wrap()
	var v: Vector3 = bones[lead].linear_velocity
	var c := middle()
	if speed_was.length() > 3.0 and (speed_was - v).length() > 2.2 and st > .1: Gore.slap(c, speed_was, .45 if bones.size() < 3 else .9)
	speed_was = speed_was.lerp(v, .5)
	var low := c.y - Game.ground(c) < .35
	if low and v.length() > .6 and slid.distance_to(c) > .32:
		Gore.smear(slid, c, .6)
		slid = c
	elif not low: slid = c
	if not pooled and low and st > .6 and v.length() < .4:
		pooled = true
		var hole: Vector3 = man_hole()
		Gore.pool(hole, .95 if cut == "waist" else .5)
	if smooth.still > 20 and pooled and PhysicsServer3D.body_get_state(bones[lead].get_rid(), PhysicsServer3D.BODY_STATE_SLEEPING):
		lying = true
		_wrap()
		sk.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
		smooth.place(sk)

## The middle of the torn end.
func man_hole() -> Vector3: return bone_at(lead).origin

func shove(at: Vector3, dir: Vector3) -> void:
	for b: PhysicalBone3D in bones.values(): b.apply_central_impulse(dir * b.mass * 1.6)

func _exit_tree() -> void:
	if not smooth.is_inside_tree() and is_queued_for_deletion(): pass

class_name Settle extends SkeletonModifier3D
## The physics moves a fallen man in steps of 1/120 s. This draws him between two steps, so he falls smoothly at any frame rate.
var bones: Array[PhysicalBone3D] = []
var ids := PackedInt32Array()
var was: Array[Transform3D] = []
var now: Array[Transform3D] = []
var still := 0
# half a man: the bones above the one that leads now ride along with it
var above := PackedInt32Array()
var ride: Array[Transform3D] = []

## Tells which bone leads (the first one added), after its pose is set.
func lead(sk: Skeleton3D) -> void:
	above.clear()
	ride.clear()
	var top := sk.get_bone_global_pose(ids[0]).affine_inverse()
	var b := sk.get_bone_parent(ids[0])
	while b >= 0:
		above.insert(0, b)
		ride.insert(0, top * sk.get_bone_global_pose(b))
		b = sk.get_bone_parent(b)

## Writes the pose for good, as it lies now.
func place(sk: Skeleton3D) -> void:
	var inv := sk.global_transform.affine_inverse()
	for i in bones.size():
		var t := inv * bones[i].global_transform * bones[i].body_offset.affine_inverse()
		if i == 0:
			for k in above.size(): sk.set_bone_global_pose(above[k], t * ride[k])
		sk.set_bone_global_pose(ids[i], t)

func add(b: PhysicalBone3D, id: int) -> void:
	bones.append(b)
	ids.append(id)
	was.append(b.global_transform)
	now.append(b.global_transform)

## Once per physics step.
func step() -> void:
	var move := 0.0
	for i in bones.size():
		was[i] = now[i]
		now[i] = bones[i].global_transform
		move = maxf(move, was[i].origin.distance_squared_to(now[i].origin))
	still = still + 1 if move < 1e-9 else 0
	active = still < 3 or not above.is_empty()                        # at rest the engine's own pose is the same one

## He was moved again after lying still.
func fresh() -> void:
	still = 0
	for i in bones.size():
		was[i] = bones[i].global_transform
		now[i] = was[i]

func _process_modification_with_delta(_d: float) -> void:
	var sk := get_skeleton()
	var inv := sk.global_transform.affine_inverse()
	var f := Engine.get_physics_interpolation_fraction()
	for i in bones.size():
		var t := inv * was[i].interpolate_with(now[i], f) * bones[i].body_offset.affine_inverse()
		if i == 0:
			for k in above.size(): sk.set_bone_global_pose(above[k], t * ride[k])
		sk.set_bone_global_pose(ids[i], t)

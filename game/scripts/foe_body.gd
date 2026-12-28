extends Body
## A body whose left hand is its own: it can turn freely instead of only following a gun's fore-end.
var top_l := Vector3.FORWARD             # where the thumb side of the left hand points

func apply() -> void:
	super()
	if two > .5: return
	var b: int = limb[0][2]
	_bone(b, frame(fing_l, top_l) * grip.handL, sk.get_bone_global_pose(b).origin)

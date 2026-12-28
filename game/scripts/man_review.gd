extends Node3D
## Pictures of the Clockman in the street's own light. Arguments: names of the shots wanted (none = all).
const AT := Vector3(-2.0, 0, -8.6)
# name: [pose, yaw of the man (0 = faces the camera), camera distance, camera height, look height, side shift, field of view]
const SHOTS := {
	"front": ["rest", 0.0, 3.6, 1.35, .96, 0., 36.], "back": ["rest", PI - .25, 3.6, 1.35, .96, 0., 36.], "side": ["rest", 1.35, 3.6, 1.35, .96, 0., 36.],
	"face": ["rest", -.25, 1.2, 1.70, 1.62, 0., 36.], "chest": ["rest", .30, 1.5, 1.45, 1.22, 0., 36.], "legs": ["rest", .5, 1.6, .75, .32, 0., 36.],
	"hand": ["rest", .75, 1.1, 1.05, .72, .22, 36.], "aim": ["aim", .5, 2.9, 1.40, 1.0, 0., 36.], "aimfront": ["aim", -.15, 2.3, 1.55, 1.25, 0., 36.], "gun": ["aim", -1.0, 1.25, 1.45, 1.30, -.30, 40.], "gunr": ["aim", .75, 1.35, 1.50, 1.33, .22, 40.],
	"walk": ["walk", .8, 3.4, 1.35, .95, 0., 36.], "walkback": ["walk", 2.4, 3.4, 1.35, .95, 0., 36.], "hang": ["hang", -.4, 3.4, 1.35, 1.0, 0., 36.], "far": ["aim", .0, 25., 1.65, 1.5, 0., 60.], "dark": ["aim", .3, 12., 1.65, 1.3, 0., 60.]}
var man: Node3D; var b: Body
func _ready() -> void:
	var s := Street.new(); add_child(s); var c := Camera3D.new(); add_child(c); c.current = true
	var want := Array(OS.get_cmdline_user_args()); var file := "clockman"; var pre := "man"
	for a: String in want.duplicate():
		if a.begins_with("cast="): pre = a.trim_prefix("cast="); file = "cast/" + pre; want.erase(a)
	for n: String in SHOTS:
		if not want.is_empty() and not n in want: continue
		var q: Array = SHOTS[n]; if man: man.queue_free()
		man = (load("res://assets/%s.glb" % file) as PackedScene).instantiate(); add_child(man); Mats.apply(man)
		var at := AT if q[2] < 20 else Vector3(-1.2, 0, -26.5); if n == "dark": at = Vector3(.2, 0, -20.2)
		man.position = at; man.rotation.y = PI + q[1]; b = Body.new(); b.setup(man.find_children("*", "Skeleton3D", true, false)[0])
		if q[0] != "rest": _pose(q[0]); b.apply()
		c.fov = q[6]; c.look_at_from_position(at + Vector3(q[5], q[3], q[2]), at + Vector3(q[5], q[4], 0)); s.mirror.follow(c)
		for i in 3: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../review/tmp/%s_%s.png" % [pre, n]))
	get_tree().quit()
func _pose(p: String) -> void:
	b.hip = Vector3(0, -.06, 0); b.hand_r = Vector3(.15, 1.30, -.20); b.gun_dir = Vector3(-.10, -.28, -1).normalized(); b.gun_top = Vector3(0, 1, -.2)
	match p:
		"aim":
			b.chest_rot = Vector3(-.13, -.34, 0); b.head_rot = Vector3(-.04, -.04, -.08); b.hand_r = Vector3(.15, 1.375, -.20); b.gun_dir = Vector3(0, 0, -1); b.gun_top = Vector3(0, 1, .05); b.foot = [Vector3(-.17, .10, -.10), Vector3(.17, .10, .16)]
		"walk":
			b.hip = Vector3(0, -.07, 0); b.hip_rot = Vector3(-.05, .10, 0); b.chest_rot = Vector3(-.10, -.13, 0); b.hand_r = Vector3(.20, 1.02, -.17); b.gun_dir = Vector3(-.62, -.48, -.45); b.gun_top = Vector3(-.2, .5, -.8)
			b.foot = [Vector3(-.135, .12, -.36), Vector3(.135, .24, .34)]; b.foot_pitch = [.2, -.65]
		"hang":
			b.two = 0; b.hip = Vector3(.02, .25, .05); b.hip_rot = Vector3(.2, .1, .05); b.chest_rot = Vector3(.12, -.08, -.03); b.head_rot = Vector3(-.2, .25, .1); b.hand_l = Vector3(-.13, 1.80, -.22); b.fing_l = Vector3(.35, .9, -.1)
			b.hand_r = Vector3(.48, 1.25, -.12); b.gun_dir = Vector3(.3, -1, -.3); b.gun_top = Vector3(0, -.2, -1); b.foot = [Vector3(-.13, .30, -.10), Vector3(.13, .38, .22)]; b.foot_pitch = [-.6, -.7]; b.knee_out = .25

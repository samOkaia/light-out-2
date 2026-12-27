extends Node3D
## Pictures of gun, hands, limbs and props in the street's own light. Arguments: names of shots (none = all).
const GEAR := preload("res://assets/gear.glb")
const EYE := Vector3(.3, 1.66, -12.6)
var street := Street.new(); var c := Camera3D.new(); var gun: Node3D; var limbs: Node3D; var shots: Array; var pre := "gear_"
func _ready() -> void:
	shots = Array(OS.get_cmdline_user_args()); add_child(street); add_child(c); c.current = true; c.fov = 74; c.near = .04
	for a: String in shots: if a.begins_with("pre="): pre = a.trim_prefix("pre=")
	shots = shots.filter(func(a: String) -> bool: return not a.contains("="))
	c.position = EYE; gun = _gun(); c.add_child(gun)
	if _on("fp"): await _fp("fp", Vector3(.20, -.185, -.42), Vector3(0, .03, 0), 74)
	if _on("aim"): await _fp("aim", Vector3(0, -.090, -.36), Vector3.ZERO, 60)
	if _on("rec"): await _fp("rec", Vector3(.12, -.12, -.36), Vector3(.5, .5, -.3), 74)
	c.remove_child(gun); add_child(gun); gun.position = Vector3(-2.1, 1.7, -7.9); gun.rotation = Vector3.ZERO; c.fov = 40
	for v: Array in [["gl", Vector3(-.62, .16, .10), .04], ["gr", Vector3(.62, .16, .12), .04], ["gt", Vector3(-.18, .55, .32), .0], ["gb", Vector3(-.2, .12, .75), .0], ["gu", Vector3(-.5, -.45, -.1), .0], ["gf", Vector3(-.4, .1, -.75), .0], ["gc", Vector3(-.26, .10, .06), .0], ["gh", Vector3(-.34, .06, .16), .06], ["gd", Vector3(.24, .12, .08), .0]]:
		if _on(v[0]): await _look(gun.position + v[1], gun.position + Vector3(0, -.05, v[2]), v[0])
	gun.visible = false; c.fov = 74
	if _on("limbs") or _on("fan") or _on("clasp") or _on("full") or _on("limbs2") or _on("limbc"): await _limbs()
	c.fov = 40
	var kit := Node3D.new(); add_child(kit); kit.position = Vector3(-2.1, 1.7, -7.9)
	var y := .32
	for s: Array in [["Seg0", 0, 0], ["Seg1", 0, .7], ["Seg2", -.22, 0], ["Seg3", -.22, .7], ["Palm", -.45, 0], ["Finger0", -.45, .2], ["Finger1", -.45, .5], ["Finger2", -.45, .75], ["Blade", -.68, 0], ["FanHub", -.68, 1.15], ["Ember", -.45, 1.15]]:
		var g := Mats.pick(GEAR, s[0]); kit.add_child(g); g.position = Vector3(s[2] - .65, y + s[1], 0); g.rotation.y = -PI / 2
		if s[0] == "Blade": g.rotation = Vector3(PI / 2, 0, -PI / 2)
	if _on("parts"): await _look(kit.position + Vector3(0, .1, 2.2), kit.position, "parts")
	if _on("partc"): await _look(kit.position + Vector3(-.75, .35, .75), kit.position + Vector3(-.45, .12, 0), "partc")
	for g in kit.get_children(): g.visible = g.name == "Blade"
	if _on("blade"):
		var b0 := kit.get_node("Blade"); b0.rotation = Vector3(PI / 2, 0, 0); b0.position.x = -.3; for i in 8: var b := Mats.pick(GEAR, "Blade"); kit.add_child(b); b.transform = Transform3D(b0.basis.rotated(Vector3.BACK, (i + 1) * .25), b0.position + Vector3(0, 0, .004 * i))
		await _look(kit.position + Vector3(-.5, .0, 1.5), kit.position + Vector3(-.5, .0, 0), "blade")
	kit.visible = false
	var P := {"Crate": Vector3(-2.7, .28, -8.2), "Bin": Vector3(-2.0, .40, -8.7), "Bollard": Vector3(-1.4, 0, -8.6), "Cabinet": Vector3(-3.0, 0, -9.6), "Barrier": Vector3(-.2, 0, -9.0), "TinA": Vector3(-2.75, .626, -8.2), "TinB": Vector3(-2.58, .611, -8.1), "TinC": Vector3(-1.95, .12, -7.9), "Bottle": Vector3(-1.65, .14, -7.7), "Plank": Vector3(-1.2, .02, -7.7)}
	for n: String in P: var g := Mats.pick(GEAR, n); add_child(g); g.name = "p" + n; g.position = P[n]; g.rotation.y = {"Cabinet": .5, "Crate": .35, "Plank": .4, "TinC": .5}.get(n, 0.0)
	if _on("props"): await _look(Vector3(-1.5, 1.45, -5.4), Vector3(-1.7, .55, -8.8), "props")
	if _on("propc"): await _look(Vector3(-2.0, 1.05, -6.7), Vector3(-2.25, .4, -8.2), "propc")
	if _on("propd"): await _look(Vector3(-1.9, .55, -6.8), Vector3(-1.75, .1, -7.8), "propd")
	if _on("cab"): await _look(Vector3(-2.2, 1.3, -7.9), Vector3(-3.0, .8, -9.6), "cab")
	if _on("bar"): await _look(Vector3(-.6, 1.2, -7.2), Vector3(-.4, .6, -9.0), "bar")
	for n: String in P: get_node("p" + n).visible = false
	for n: Array in [["Stall", Vector3(-1.5, 0, -8.4), .35], ["Skip", Vector3(1.6, 0, -8.8), -.3]]: var g := Mats.pick(GEAR, n[0]); add_child(g); g.position = n[1]; g.rotation.y = n[2]
	if _on("big"): await _look(Vector3(-.2, 1.6, -3.6), Vector3(-.1, 1.1, -8.6), "big")
	if _on("stall"): await _look(Vector3(-2.2, 1.6, -5.4), Vector3(-1.6, 1.35, -8.4), "stall")
	if _on("skip"): await _look(Vector3(.6, 1.5, -6.2), Vector3(1.5, .6, -8.8), "skip")
	get_tree().quit()
func _on(n: String) -> bool: return shots.is_empty() or shots.has(n)
func _gun() -> Node3D:
	var g := Node3D.new(); for n in ["Gun", "HandR", "HandL"]: g.add_child(Mats.pick(GEAR, n, 4))
	var d := Mats.pick(GEAR, "Drum", 4); d.position = Vector3(0, .012, -.045); g.add_child(d)
	var h := Mats.pick(GEAR, "Hammer", 4); h.position = Vector3(0, .03, .062); g.add_child(h)
	for m: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false): m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return g
func _fp(n: String, p: Vector3, r: Vector3, fov: float) -> void:
	gun.position = p; gun.rotation = r; c.fov = fov; c.position = EYE; c.rotation = Vector3.ZERO; await _snap(n)
func _limbs() -> void:
	limbs = (load("res://scripts/limbs.gd") as GDScript).new(); limbs.cam = c; c.position = EYE; c.rotation = Vector3.ZERO; add_child(limbs); limbs.snap()
	remove_child(gun); c.add_child(gun); gun.visible = true; gun.position = Vector3(.20, -.185, -.42); gun.rotation = Vector3(0, .03, 0)
	for i in 30: limbs._process(.03)
	if _on("limbs"): await _snap("limbs")
	if _on("limbs2"): c.fov = 34; c.rotation = Vector3(.05, .36, 0); limbs.set_process(false); await _snap("limbs2"); c.rotation = Vector3(.05, -.36, 0); await _snap("limbs3"); c.rotation = Vector3.ZERO; c.fov = 74; limbs.set_process(true)
	if _on("limbc"): c.fov = 24; limbs.set_process(false); c.rotation = Vector3(.16, .56, 0); await _snap("limbc"); c.rotation = Vector3(.12, -.50, 0); await _snap("limbd"); c.rotation = Vector3.ZERO; c.fov = 74; limbs.set_process(true)
	if _on("full"): limbs.lit = 1.0; for i in 10: limbs._process(.03)
	if _on("full"): await _snap("full"); limbs.lit = .2
	if _on("clasp"):
		limbs.want[0] = c.global_position + Vector3(-.35, -.05, -1.35); limbs.close_want = .7; for i in 30: limbs._process(.03)
		await _snap("clasp"); limbs.want[0] = null
	if _on("fan"):
		limbs.want[1] = c.global_position + Vector3(.35, .05, -1.6); limbs.spread_want = 1.0; limbs.fan_up_want = Vector3(.28, 1, .15).normalized(); for i in 30: limbs._process(.03)
		await _snap("fan")
	limbs.set_process(false); limbs.visible = false; gun.visible = false
func _look(a: Vector3, b: Vector3, n: String) -> void: c.look_at_from_position(a, b); await _snap(n)
var turned := {}
func _snap(n: String) -> void:
	if OS.get_cmdline_user_args().has("relief=1"):   # preview: what every surface looks like with the sign of the relief put right in tone.gdshaderinc
		for k: String in Mats.cache:
			var m: ShaderMaterial = Mats.cache[k]
			if m.shader == Mats.INK and not turned.has(k): turned[k] = true; m.set_shader_parameter("slope", -float(m.get_shader_parameter("slope")))
	street.mirror.follow(c)
	for i in 3: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../review/tmp/%s%s.png" % [pre, n]))

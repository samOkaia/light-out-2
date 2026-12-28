extends Node3D
## Review of the limb parts, put together by the numbers in docs/LIMBS.md, in the street's own light.
## Arguments: names of shots (none = all), pre=<prefix>. Pictures go to review/tmp.
const GEAR := preload("res://assets/gear.glb")
const EYE := Vector3(.3, 1.66, -12.6)
var street := Street.new(); var c := Camera3D.new(); var shots: Array; var pre := "lmw_"
func _ready() -> void:
	shots = Array(OS.get_cmdline_user_args())
	for a: String in shots: if a.begins_with("pre="): pre = a.trim_prefix("pre=")
	shots = shots.filter(func(a: String) -> bool: return not a.contains("="))
	add_child(street); add_child(c); c.current = true; c.near = .04; c.fov = 74
	c.position = EYE
	var at := EYE + Vector3(-.35, -.15, -1.1)
	var a := arm(1.40, true, .55); add_child(a); a.position = at
	a.rotation.y = -.45
	if on("bent"): c.fov = 50; await look(at + Vector3(-1.0, .22, .20), at + Vector3(.20, .04, -.62), "bent")
	if on("elbow"): c.fov = 34; await look(at + Vector3(-.55, .42, -.25), at + Vector3(.33, .02, -.72), "elbow")
	if on("under"): c.fov = 50; await look(at + Vector3(1.0, -.42, -.75), at + Vector3(.28, -.05, -.55), "under")
	a.free()
	a = arm(.12, true, .2); add_child(a); a.position = at + Vector3(0, 0, .3)
	if on("straight"): c.fov = 60; await look(at + Vector3(-1.05, .45, -.50), at + Vector3(0, 0, -.62), "straight")
	if on("wrist"): c.fov = 36; await look(at + Vector3(-.60, .28, -1.0), at + Vector3(0, .0, -1.42), "wrist")
	if on("shoulder"): c.fov = 50; await look(at + Vector3(-.60, .30, -.15), at + Vector3(0, -.05, .28), "shoulder")
	a.free()
	a = arm(.5, false, 1.); add_child(a); a.position = at + Vector3(0, 0, .5)
	if on("fan"): c.fov = 60; await look(at + Vector3(-.9, .75, -.45), at + Vector3(0, -.25, -1.35), "fan")
	if on("hub"): c.fov = 34; await look(at + Vector3(-.55, .35, -.50), at + Vector3(0, -.36, -1.05), "hub")
	a.free()
	a = arm(.3, false, 0.); add_child(a); a.position = at + Vector3(0, 0, .5)
	if on("shut"): c.fov = 60; await look(at + Vector3(-.9, .75, -.45), at + Vector3(0, -.25, -1.35), "shut")
	a.free()
	# what the player sees: both limbs at rest, shoulders behind and beside the head
	c.fov = 74; c.position = EYE; c.rotation = Vector3.ZERO
	var l := reach(true, EYE + Vector3(-.42, -.20, .22), EYE + Vector3(-.88, .10, -1.10), Vector3(-.8, .75, .1), .3)
	var r := reach(false, EYE + Vector3(.42, -.20, .22), EYE + Vector3(1.00, .16, -1.10), Vector3(.8, .75, .1), .1)
	add_child(l); add_child(r)
	if on("eye"): await snap("eye")
	if on("eye2"): c.rotation = Vector3(.12, .42, 0); c.fov = 45; await snap("eye2")
	if on("eye3"): c.rotation = Vector3(.12, -.42, 0); c.fov = 45; await snap("eye3")
	get_tree().quit()
## Two rigid links to a wrist point. pole: where the elbow should go. The arm's up side always faces the pole (the cylinder lies outside the bend).
func reach(clasp: bool, s: Vector3, w: Vector3, pole: Vector3, grip: float) -> Node3D:
	var v := w - s; var d := clampf(v.length(), .56, 1.655); var ax := v.normalized(); var up := (pole - ax * pole.dot(ax)).normalized()
	var k := (.86 * .86 + d * d - .80 * .80) / (2 * d); var h := sqrt(maxf(0, .86 * .86 - k * k)); var e := ax * k + up * h
	var bend := acos(clampf(e.normalized().dot((ax * d - e).normalized()), -1, 1)); var y := e.normalized(); print("bend ", rad_to_deg(bend))
	var a := arm(bend, clasp, grip); a.transform = Transform3D(Basis.looking_at(y, up), s); return a
func on(n: String) -> bool: return shots.is_empty() or shots.has(n)
func pick(n: String, to: Node3D, p := Vector3.ZERO) -> Node3D: var g := Mats.pick(GEAR, n); to.add_child(g); g.position = p; return g
## One whole arm; root = shoulder point, looking along -Z. grip: how far fingers close / fan opens, 0..1
func arm(bend: float, clasp: bool, grip: float) -> Node3D:
	var a := Node3D.new(); for n in ["Yoke", "ShDrum", "ShFork"]: pick(n, a)
	var u := pick("Upper", a); var f := pick("Fore", u, Vector3(0, 0, -.86)); f.rotation.x = -bend
	var e0 := Vector3(0, .085, -.30); var e1: Vector3 = f.transform * Vector3(0, .038, .112); var d := (e1 - e0).normalized()
	for s in [-1, 1]: pick("Pulley", f, Vector3(s * .066, 0, 0))
	var b := Basis.looking_at(d, Vector3.UP); pick("Cyl", u, e0).basis = b; pick("Rod", u, e1).basis = b
	for s in [-1, 1]:
		var p := [Vector3(s * .060, 0, -.10), Vector3(s * .060, 0, -.24), Vector3(s * .060, 0, -.66), f.transform * Vector3(s * .046, -.005, -.20), f.transform * Vector3(s * .042, -.005, -.66), f.transform * Vector3(s * .040, -.005, -.78)]
		var sag := .05 * bend
		hose(u, p[1], p[2], .010); hose(u, p[3], p[4], .006); loop(u, p[2], Vector3(0, 0, -1), p[3], f.basis * Vector3(0, 0, -1), .16 + sag)
	pick("Pulley", f, Vector3(0, .055, -.70)); pick("Winch", f, Vector3(0, .07, -.36)); var w := pick("Ring", f, Vector3(0, 0, -.80)); w.rotation.z = .3
	if clasp:
		var pm := pick("Palm", w)
		for k in 3:
			var an := TAU * k / 3 + PI / 2; var r := Vector3(cos(an), sin(an), 0); var par: Node3D = pm; var pos := Vector3(0, 0, -.075) + r * .055; var L := [.20, .17, .19]
			for q in 3:
				var g := Mats.pick(GEAR, "Finger%d" % q); par.add_child(g); g.position = pos
				if q == 0: g.basis = Basis(Vector3(0, 0, -1).cross(r), r, Vector3(0, 0, 1)) * Basis(Vector3.RIGHT, .75 - grip * .9)
				else: g.rotation.x = -.25 - grip * .75
				par = g; pos = Vector3(0, 0, -L[q])
	else:
		var h := pick("FanHub", w)
		for i in 9: var bl := pick("Blade", h, Vector3(0, .004 * (i - 4), -.055)); bl.rotation.y = (i - 4) * lerpf(.036, .28, grip)
	return a
func hose(u: Node3D, a: Vector3, b: Vector3, sag: float) -> void: loop(u, a, (b - a).normalized(), b, (b - a).normalized(), 0., sag)
func loop(u: Node3D, a: Vector3, da: Vector3, b: Vector3, db: Vector3, k: float, sag := 0.) -> void:
	var p := a; var n := 40; var run := 0.; var last := a
	for i in n + 1:
		var t := float(i) / n; var q := a.bezier_interpolate(a + da * k, b - db * k, b, t) if k > 0 else a.lerp(b, t) + Vector3.DOWN * sag * sin(t * PI); run += p.distance_to(q); p = q
		if run >= .049 or i == n:
			if last.distance_to(q) < .004: break
			var g := pick("HoseBit", u, last); g.basis = Basis.looking_at((q - last).normalized(), Vector3(.2, 1, .1).normalized()).scaled_local(Vector3(1, 1, last.distance_to(q) / .05)); last = q; run = 0
func look(a: Vector3, b: Vector3, n: String) -> void: c.look_at_from_position(a, b); await snap(n)
func snap(n: String) -> void:
	street.mirror.follow(c)
	for i in 3: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../review/tmp/%s%s.png" % [pre, n]))

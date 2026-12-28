class_name Bench extends Control
## The built-in speed test: from the menu ("Speed test") or with -- --bench. Under 45 seconds, never touches the mouse.
## Three fixed views, then the heaviest one again with one thing changed at a time. The table at the end fits in one picture.
const REST := .55                          # seconds to settle before each measurement
const SPAN := 2.0                          # seconds measured
# x, z, yaw and pitch of the player in degrees
const VIEWS := {"start": [0.0, -1.2, 0.0, 0.0], "alley": [2.4, -26.5, 38.0, -2.0], "heavy": [0.4, -17.2, 4.0, -4.0]}
# where eight men stand round the lamp in the middle of the row, all within a few steps
const CROWD := [[-1.9, -20.4], [1.6, -20.0], [-.3, -21.6], [2.6, -22.4], [-2.7, -23.2], [.9, -23.8], [-1.2, -25.4], [2.0, -26.2]]
# name in the table, view, what is changed
const ROWS := [["Start of the street", "start", ""], ["Alley corner", "alley", ""], ["8 men near, lamps on", "heavy", ""],
	["   reflection off", "heavy", "mirror"], ["   moon shadow off", "heavy", "moon"], ["   lamp shadows off", "heavy", "lamps"], ["   edges 2x instead of 4x", "heavy", "msaa"],
	["   no ink outlines", "heavy", "lines"], ["   men hidden", "heavy", "men"], ["   drawn 15% smaller", "heavy", "scale"], ["8 men near, once more", "heavy", ""], ["8 men falling at once", "heavy", "fall"]]
static var on := false                     # the next start of the street is a speed test
static var back := false                   # just finished: come back with the menu open
static var done := false                   # --bench runs only once
var g: Game
var moon: DirectionalLight3D
var row := -1
var t := 0.0
var last := 0
var n := 0
var frames := PackedFloat32Array()
var sums := {}
var out: Array[Array] = []
var vsync := DisplayServer.VSYNC_ENABLED
var finished := false
var began := 0
var font: Font

static func wanted() -> bool:
	if not done and OS.get_cmdline_user_args().has("--bench"): on = true
	return on

func _ready() -> void:
	on = false
	done = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -50
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	font = g.hud.font
	moon = g.street.find_children("*", "DirectionalLight3D", true, false)[0]
	for c: Array in CROWD:
		var e := g.spawn([c], false, Foes.ALL[CROWD.find(c)])      # one of each: the heaviest crowd the street can hold
		e.dummy = true
		e.wait = 1e9
		e.yaw = PI + atan2(c[0] - .4, 6.0)
	Pace.draw(get_window(), 1.0)      # whatever the safety net had done
	vsync = DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for v in _pictures(): RenderingServer.viewport_set_measure_render_time(v, true)
	began = Time.get_ticks_msec()
	_next()

func _pictures() -> Array[RID]: return [get_viewport().get_viewport_rid(), g.street.mirror.get_viewport_rid()]

func _next() -> void:
	if row >= 0:
		_change(ROWS[row][2], false)
		_keep()
	row += 1
	if row >= ROWS.size():
		_end()
		return
	var v: Array = VIEWS[ROWS[row][1]]
	g.player.global_position = Vector3(v[0], .02, v[1])
	g.player.velocity = Vector3.ZERO
	g.player.yaw = deg_to_rad(v[2])
	g.player.pitch = deg_to_rad(v[3])
	g.player.reset_physics_interpolation()
	_change(ROWS[row][2], true)
	t = 0
	n = 0
	frames.clear()
	sums = {"gpu": 0.0, "cpu": 0.0, "tri": 0.0, "draws": 0.0, "script": 0.0, "physics": 0.0}

func _exit_tree() -> void: Engine.time_scale = 1.0

func _change(what: String, yes: bool) -> void:
	var m := g.street.mirror
	var w := get_viewport()
	match what:
		"mirror": m.render_target_update_mode = SubViewport.UPDATE_DISABLED if yes else SubViewport.UPDATE_ALWAYS
		"moon": moon.shadow_enabled = not yes
		"lamps":
			for l in g.street.lamps: l.light.shadow_enabled = not yes
		"msaa": w.msaa_3d = Viewport.MSAA_2X if yes else Viewport.MSAA_4X
		"lines": g.player.cam.set_cull_mask_value(4, not yes)
		"men":
			for e in g.men: e.model.visible = not yes
		"scale": Pace.draw(get_window(), .85 if yes else 1.0)
		"fall":
			if yes:
				for e in g.men.duplicate(): e.die(Vector3(randf_range(-3, 3), 1.5, -4), "test")

func _process(_d: float) -> void:
	if finished: return
	g.player.hp = 100
	var now := Time.get_ticks_usec()
	var d := (now - last) / 1000.0
	last = now
	n += 1
	if n < 3: return                          # the change itself is not measured
	t += d / 1000.0
	if t < REST and ROWS[row][2] != "fall": return
	frames.append(d)
	for v in _pictures():
		if v != get_viewport().get_viewport_rid() and g.street.mirror.render_target_update_mode == SubViewport.UPDATE_DISABLED: continue
		sums.gpu += RenderingServer.viewport_get_measured_render_time_gpu(v)
		sums.cpu += RenderingServer.viewport_get_measured_render_time_cpu(v)
		for k in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
			sums.tri += RenderingServer.viewport_get_render_info(v, k, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
			sums.draws += RenderingServer.viewport_get_render_info(v, k, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	sums.cpu += RenderingServer.get_frame_setup_time_cpu()
	sums.script = maxf(sums.script, Performance.get_monitor(Performance.TIME_PROCESS) * 1000)       # Godot gives the worst of the last second here
	sums.physics = maxf(sums.physics, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000)
	if t > REST + SPAN and frames.size() >= 3: _next()
	queue_redraw()

func _keep() -> void:
	var c := frames.size()
	var sum := 0.0
	for f in frames: sum += f
	frames.sort()
	var k := maxi(1, roundi(c * .01))
	var worst := 0.0
	for i in k: worst += frames[c - 1 - i]
	out.append([ROWS[row][0], c / sum * 1000, sum / c, worst / k, sums.gpu / c, sums.cpu / c, sums.script, sums.physics, sums.tri / c / 1e6, sums.draws / c])

const HEAD := ["", "fps", "average", "worst 1%", "GPU", "draw CPU", "script *", "physics *", "M triangles", "draw calls"]

func _cells(r: Array) -> Array[String]:
	return [r[0], "%d" % roundi(r[1]), "%.1f" % r[2], "%.1f" % r[3], "%.1f" % r[4] if r[4] > 0 else "–", "%.1f" % r[5], "%.1f" % r[6], "%.1f" % r[7], "%.2f" % r[8], "%d" % r[9]]

func _about() -> String:
	var w := get_window().size
	return "%s   ·   %d x %d   ·   Godot %s, %s   ·   %d s   ·   times in ms" % [RenderingServer.get_video_adapter_name(), w.x, w.y, Engine.get_version_info().string, RenderingServer.get_current_rendering_driver_name(), (Time.get_ticks_msec() - began) / 1000]

func _end() -> void:
	finished = true
	DisplayServer.window_set_vsync_mode(vsync)
	for v in _pictures(): RenderingServer.viewport_set_measure_render_time(v, false)
	var s := "Lights Out 2 speed test   " + _about() + "\n"
	for r: Array in [HEAD] + out.map(_cells):
		s += r[0].rpad(28)
		for i in range(1, HEAD.size()): s += r[i].lpad(13)
		s += "\n"
	s += "* worst frame of the last second\n"
	var f := FileAccess.open("user://bench.txt", FileAccess.WRITE)
	if f: f.store_string(s)
	print(s)
	g.hud.visible = false
	_words = _about()
	queue_redraw()
	if OS.get_cmdline_user_args().has("--bench-pic"):          # for our own check in the cloud
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../review/tmp/perf_bench.png"))
		get_tree().quit()

var _words := ""

func _input(e: InputEvent) -> void:
	if not finished: return
	if (e is InputEventKey and e.pressed and not e.echo) or (e is InputEventJoypadButton and e.pressed):
		get_viewport().set_input_as_handled()
		back = true
		get_tree().paused = false
		get_tree().reload_current_scene()

func _say(p: Vector2, s: String, z: int, c: Color, al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void: draw_string(font, p, s, al, w, z, c)

func _draw() -> void:
	var W := size.x
	var H := size.y
	if not finished:
		draw_rect(Rect2(0, H - 128, W, 40), Color(.01, .02, .07, .7))
		_say(Vector2(0, H - 101), "speed test  %d of %d:  %s" % [row + 1, ROWS.size(), String(ROWS[mini(row, ROWS.size() - 1)][0]).strip_edges()], 22, Hud.PALE, HORIZONTAL_ALIGNMENT_CENTER, W)
		return
	draw_rect(Rect2(0, 0, W, H), Color(.01, .02, .06, .96))
	_say(Vector2(40, 66), "SPEED TEST", 40, Hud.PALE)
	_say(Vector2(40, 100), _words, 18, Hud.SOFT)
	var step := minf(46, (H - 260) / (out.size() + 1))
	var x0 := 40.0
	var name_w := W * .23
	var col := (W - x0 * 2 - name_w) / (HEAD.size() - 1)
	var y := 150.0
	for i in range(1, HEAD.size()): _say(Vector2(x0 + name_w + (i - 1) * col, y), HEAD[i], 17, Hud.DIM, HORIZONTAL_ALIGNMENT_RIGHT, col)
	for r in out:
		y += step
		var c := _cells(r)
		var main: bool = not c[0].begins_with(" ")
		if main: draw_rect(Rect2(x0 - 10, y - step * .70, W - x0 * 2 + 20, step * .94), Color(.10, .14, .30, .55))
		_say(Vector2(x0, y), c[0], 25, Hud.PALE if main else Hud.SOFT)
		for i in range(1, c.size()):
			var tone := Hud.PALE if i > 2 else (Color("7fe0a0") if r[1] >= 60 else (Hud.AMBER if r[1] >= 55 else Hud.RED))
			_say(Vector2(x0 + name_w + (i - 1) * col, y), c[i], 27, tone, HORIZONTAL_ALIGNMENT_RIGHT, col)
	_say(Vector2(40, H - 58), "* worst frame of the last second.   Saved as " + ProjectSettings.globalize_path("user://bench.txt"), 16, Hud.DIM)
	_say(Vector2(40, H - 26), "Take a picture of this screen. Any key goes back.", 22, Hud.AMBER)

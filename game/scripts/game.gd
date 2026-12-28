class_name Game extends Node3D
## One minute on Tinsel Row: put the lamps out, deal with the shift, walk into the Hotel Adequate.
var street := Street.new(); var player := Player.new(); var hud := Hud.new(); var fx := Fx.new(); var nav := NavigationRegion3D.new(); var loose := Node3D.new(); var embers: Array[Node3D] = []
var goal := ""; var sub := ""; var alarmed := false; var over := false; var won := false; var over_t := 0.0; var time := 0.0; var kills := 0; var drunk := 0; var broke := 0; var help_t := 9.0; var pad := false; var menu := false; var menu_i := 0; var show_fps := true; var auto := false; var rain: ShaderMaterial; var pulse := AudioStreamPlayer.new(); var stop_t := 0.0; static var sens := 1.0; static var volume := .8; static var intro := true
var pace := Pace.new()                 # steps down a little when the machine cannot keep up
var men: Array[Clockman] = []          # on their feet or in the claw
var fallen: Array[Clockman] = []
var waiting: Array[Array] = []         # men built in advance: two shifts from the alley, one from the hotel
var props: Array[Prop] = []
var beams: Array[Glazier] = []         # hand lamps: whoever stands in one is lit
var dress: Dress                       # knows what stands where: marks, breakage, paths
var by := {}                           # kills by means
var struck := -9.0                     # when the last rifle butt came down
var bold := 0.0                         # the whistle has gone: more of them dare at once
var late := 0.0
var met := {}                          # kinds you have been told about -> seconds shown
var taken := 0.0                       # damage you took
var ray := PhysicsRayQueryParameters3D.new()
# who stands where: kind, then the points of his round. Each new kind first meets you nearly alone, then they mix.
const MEN := [["clockman", [1.6, -14], [2.2, -20]], ["glazier", [-2.0, -21.5], [-1.4, -25]], ["clockman", [-1.8, -28.5], [-1.2, -31]], ["bulwark", [1.0, -29], [2.4, -24.5]], ["ticker", [-9, -30], [-13, -29.6]],
	["lineman", [2.4, -34], [-2.2, -37]], ["clockman", [-4.9, -37], [-1.5, -34]], ["fuseman", [-2, -45], [2.6, -43]], ["clockman", [4.9, -41], [4.9, -46]], ["clockman", [.8, -48.5]]]
const MOON_WET := .6                    # most of the row stands in the moon's shadow: the reflection gets the average
# out of the alley when three lamps are left, and at one; out of the hotel when the row is dark
const SHIFTS := [[["ticker", [-14.5, -30.6]], ["clockman", [-16, -30.2]]],
	[["stoker", [-14.5, -30.4]], ["ticker", [-17.0, -30.0]], ["clockman", [-18.5, -30.6]]],
	[["foreman", [0, -51.7]], ["clockman", [-.8, -52.2]], ["bulwark", [.8, -52.2]], ["glazier", [0, -52.6]]]]
const BOLD := 18.0                       # seconds the Foreman's whistle keeps the others going

func _ready() -> void:
	_keys()
	var args := OS.get_cmdline_user_args()
	var lab := args.has("--lab")
	auto = args.has("--auto") or lab
	if auto:                                  # same number, same run: before and after can be compared
		var sd := 1
		for a in args:
			if a.begins_with("--seed="): sd = int(a.get_slice("=", 1))
		seed(sd)
	var bench := Bench.wanted()
	auto = auto or bench                      # nobody plays during the speed test, and the mouse is left alone
	process_priority = 30                 # after the camera has moved: mirror, rain and HUD must match it
	add_child(street)
	add_child(fx); add_child(Gore.new())
	add_child(loose)
	street.add_child(nav)
	_dress()
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_EXPLICIT
	nm.geometry_source_group_name = "solid"
	NavigationServer3D.map_set_cell_height(get_world_3d().navigation_map, .125)
	nm.agent_radius = .5
	nm.agent_max_climb = .25
	nm.agent_height = 1.75
	nm.cell_size = .25
	nm.cell_height = .125
	nm.filter_baking_aabb = AABB(Vector3(-20, -1, -55), Vector3(28, 4, 54))
	nav.navigation_mesh = nm
	dress.paths(nav)
	player.game = self
	player.position = Vector3(0, .05, -1.2)
	add_child(player)
	if not lab and not bench:
		for m: Array in MEN: spawn(m.slice(1), false, m[0])
		for who: Array in SHIFTS: waiting.append(_reserve(who))
	_two_moons()
	Lean.still(street)
	var cl := CanvasLayer.new()
	hud.g = self
	cl.add_child(hud)
	add_child(cl)
	_rain()
	_sound("rain", -15)
	_sound("drone", -17)
	pulse.stream = Fx.stream("pulse")
	pulse.volume_db = -60
	pulse.finished.connect(pulse.play)
	add_child(pulse)
	pulse.play()
	for l in street.lamps: l.went_dark.connect(_dark)
	AudioServer.set_bus_volume_db(0, linear_to_db(volume))
	Engine.time_scale = 1.0
	if not auto:
		if not Bench.back: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		if intro:
			intro = false
			_window()
	get_tree().create_timer(2.5, false).timeout.connect(whisper.bind("five little suns. put them out."))
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not auto or args.has("--pace"):
		pace.g = self
		add_child(pace)
	if bench:
		var b := Bench.new()
		b.g = self
		cl.add_child(b)
	elif auto: add_child(load("res://scripts/%s.gd" % ("lab" if lab else "auto")).new())
	for n in [street, player, fx, loose]: n.process_mode = Node.PROCESS_MODE_PAUSABLE
	if Bench.back and not auto: toggle_menu(true)     # back from the speed test: the menu, not the middle of the street
	Bench.back = false

## Every picture draws its own moon shadows, the reflection too. In the wet ground nobody can see them, so it gets a moon without.
func _two_moons() -> void:
	for m: DirectionalLight3D in street.find_children("*", "DirectionalLight3D", true, false):
		var o: DirectionalLight3D = m.duplicate()
		o.shadow_enabled = false
		o.light_energy *= MOON_WET
		o.layers = 1 << 18
		m.layers = 1 << 19
		m.get_parent().add_child(o)
	street.mirror.cam.cull_mask |= 1 << 18
	player.cam.cull_mask &= ~(1 << 18)

func _exit_tree() -> void:
	if not pace.is_inside_tree(): pace.free()

func _window() -> void:
	if OS.has_feature("template"): get_window().mode = Window.MODE_MAXIMIZED

func spawn(pts: Array, asleep := false, kind := "clockman") -> Clockman:
	var e := Foes.make(kind)
	e.asleep = asleep
	e.game = self
	e.player = player
	for p: Array in pts:
		e.route.append(Vector3(p[0], 0, p[1]))
	e.position = e.route[0] + Vector3.UP * .05
	e.yaw = randf_range(-.6, .6)
	e.wait = randf_range(0, 2)
	loose.add_child(e)
	return e

func _sound(n: String, db: float) -> void:
	var a := AudioStreamPlayer.new()
	a.stream = Fx.stream(n)
	a.volume_db = db
	a.finished.connect(a.play)
	add_child(a)
	a.play()

func _dress() -> void:
	dress = Dress.new()                       # the furniture of the street, loose and fixed, with its colliders
	dress.game = self
	street.add_child(dress)
	for c: Array in [["Crate", 4.9, .43, -5.2], ["Crate", 5.2, .43, -5.85], ["Crate", 5.0, 1.0, -5.5], ["Bin", -5.2, .55, -3.2], ["Bin", 5.2, .55, -21.8], ["Bin", -9.5, .56, -28.6], ["Crate", -11.2, .43, -31.4], ["Crate", -10.6, .43, -31.5], ["Crate", -10.9, 1.0, -31.4], ["Crate", -3.0, .30, -40.5], ["Crate", -3.6, .30, -40.1], ["Bin", 5.3, .55, -46.5], ["Crate", 5.1, .43, -36.9],
		["TinA", 4.8, 1.36, -5.4], ["TinB", 5.1, 1.36, -5.6], ["TinC", 4.6, 1.17, -25.2], ["TinA", 4.5, 1.12, -25.7], ["TinB", 4.7, 1.12, -26.1], ["TinA", 4.4, 1.12, -26.5], ["Bottle", 4.6, 1.19, -26.9], ["TinC", -4.6, 1.17, -20.1], ["TinA", -4.5, 1.12, -20.6], ["TinB", -4.6, 1.12, -21.0], ["Bottle", -4.7, 1.19, -21.4], ["Bottle", -4.5, 1.19, -21.6], ["TinA", -1.0, .08, -9.0], ["TinB", 1.9, .06, -11.5], ["TinC", -2.7, .13, -33.6], ["TinA", 1.2, .08, -30.5], ["Bottle", -10.8, 1.44, -31.4], ["TinA", -3.0, .66, -40.5]]:
		var p := Prop.make(c[0], Vector3(c[1], c[2], c[3]), self)
		p.rotation.y = randf() * TAU if c[0] != "Crate" else randf_range(-.3, .3)

func _rain() -> void:
	var m := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = QuadMesh.new()
	mm.instance_count = 1100
	rain = ShaderMaterial.new()
	rain.shader = preload("res://shaders/rain.gdshader")
	for i in 1100:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(randf() * 18, randf() * 11, randf() * 18)))
	m.multimesh = mm
	m.material_override = rain
	m.custom_aabb = AABB(Vector3(-100, -20, -150), Vector3(200, 80, 250))
	m.layers = 4
	add_child(m)

# ---------------------------------------------------------------- rules
func left() -> int:
	return men.size()

func lit() -> int:
	var n := 0
	for l in street.lamps: n += int(l.alive)
	return n

func light_at(p: Vector3) -> float:
	var v := 0.0
	var sp := get_world_3d().direct_space_state
	ray.collision_mask = 1
	ray.to = p
	for l in street.lamps:
		if not l.alive: continue
		var g := l.ground_point()
		var d := Vector2(g.x - p.x, g.z - p.z).length()
		if d > Lamp.RADIUS: continue
		ray.from = l.head.global_position + Vector3.DOWN * .3
		if sp.intersect_ray(ray).is_empty():
			v = maxf(v, 1.15 * l.strength * (1 - d / Lamp.RADIUS))
	for b in beams: v = maxf(v, b.beam_at(p))
	v = maxf(v, .45 * (1 - p.distance_to(Vector3(0, 1, -52)) / 5))
	return clampf(v, 0, 1)

## Height of the street and pavement: feet use it.
static func ground(p: Vector3) -> float: return .14 if absf(p.x) > 3.62 else 0.0

## Whoever walks here pushes loose things out of the way.
func shove_props(at: Vector3, r: float, v: Vector3) -> void:
	for p in dress.near:
		if not is_instance_valid(p) or p.held or p.rested and (p.bars or p.heap >= 0): continue
		var o := p.global_position - at
		if absf(o.y) > 1.3: continue
		o.y = 0
		var l := o.length()
		if l > r + p.wide or l < .01: continue
		o /= l
		var gain := v.dot(o) * (1.15 if p.mass < 2 else .8) - p.linear_velocity.dot(o)
		if gain > .05: p.push((o + Vector3.UP * .12) * gain * minf(p.mass, 14))

## One short line that teaches the next move. Each goes away once you have done it twice.
func tip() -> String:
	if over or menu or auto: return ""
	if player.holding is Clockman:
		if player.did.throw < 2 or player.did.tear < 2: return "%s: throw him      %s: tear him apart  (flick the view up, down, left or right to choose what comes off)" % (["L1", "R1"] if pad else ["Q", "E"])
	elif _meets() != "": return HINT[_meets()] % (["L1", "R1"][int(_meets() in EDGE)] if pad else ["Q", "E"][int(_meets() in EDGE)])
	elif player.gloam >= 80 and player.did.blast < 1: return "%s: let the light out" % ("Triangle" if pad else "F")
	elif player.target != null and time > 4:
		if player.target is Clockman and player.did.grab < 2: return "%s: grab him" % ("L1" if pad else "Q")
		if player.target is Lamp and player.did.drink < 2: return "%s: drink the light" % ("L1" if pad else "Q")
		if player.target is Prop and player.did.toss < 1: return "%s: pick it up, and again to throw it" % ("L1" if pad else "Q")
	if player.since < 4 and player.did.left + player.did.right + player.did.over > 3:
		if player.did.up + player.did.low < 1: return "flick the view while you slash: the cut goes that way"
		if player.did.thrust < 1: return "hold %s and let go: a long thrust" % ("R1" if pad else "E")
	return ""

## What beats a kind, said the first time you stand before one. Static: once per kind for as long as the game is open.
const HINT := {"glazier": "Glazier: his lamp shows you to everyone. Shoot the lamp, or %s to grab him", "bulwark": "Bulwark: %s tears the shield out of his hands",
	"lineman": "Lineman: %s cuts his pole, or get in close", "fuseman": "Fuseman: %s catches a charge. Throw it back", "ticker": "Ticker: %s cuts it out of the air",
	"stoker": "Stoker: too heavy for the claw. Let him run into a wall, then %s", "foreman": "Foreman: he parries from the front. Throw things at him, and %s when he staggers"}
const EDGE := ["lineman", "ticker"]
static var told := {}
func _meets() -> String:
	return meet if told.get(meet, 0.0) < 6.0 and HINT.has(meet) else ""
var meet := ""
func _meeting(d: float) -> void:
	var near := 13.0
	var was := meet
	meet = ""
	for e in men:
		if e.kind == "clockman" or not e.fighting() or e.state == Clockman.S.HELD: continue
		var v := e.middle() - player.cam.global_position
		if v.length() < near and v.normalized().dot(player.ahead()) > .8 and told.get(e.kind, 0.0) < 6.0:
			near = v.length() if e.kind != was else 1.0
			meet = e.kind
	if meet != "": told[meet] = told.get(meet, 0.0) + d

func may_press(e: Clockman) -> bool: return _rank(e) < (3 if bold > 0 else 2)

func may_shoot(e: Clockman) -> bool:
	var n := 0
	for o in men:
		if o.state == Clockman.S.STRIKE: return false
		n += int(o != e and (o.aiming > 0 or o.burst > 0))
	return n < (3 if bold > 0 else 2)

## One blow at a time, with a breath between: you can always answer.
func may_strike() -> bool:
	if time - struck < 1.0: return false
	for o in men:
		if o.state == Clockman.S.STRIKE: return false
	return true

func _rank(e: Clockman) -> int:
	var r := 0
	var d := e.global_position.distance_to(player.global_position)
	for o in men:
		if o != e and o.state in [Clockman.S.FIGHT, Clockman.S.STRIKE, Clockman.S.ACT] and o.global_position.distance_to(player.global_position) < d:
			r += 1
	return r

func on_alert(e: Clockman) -> void:
	if not alarmed:
		alarmed = true
		whisper("they see you.")
	for o in men:
		if o != e and o.state < Clockman.S.FIGHT and o.global_position.distance_to(e.global_position) < 9 and o.alert_in <= 0:
			o.alert_in = randf_range(.5, 1.3)

## The Foreman blows his whistle: the lead decides which waiting men come. Called at the moment you hear it.
func whistle(by: Clockman) -> void:
	bold = BOLD
	for e in men:
		if e != by: e.cool = minf(e.cool, .8)
	_shift(waiting[2], .2, .9)
	whisper("he calls the others.")

func on_lost() -> void:
	for o in men:
		if o.state >= Clockman.S.FIGHT: return
	alarmed = false
	whisper("they lost you.")

func on_noise(p: Vector3, r: float) -> void:
	for o in men:
		if o.state < Clockman.S.FIGHT and o.global_position.distance_to(p) < r:
			if o.global_position.distance_to(p) < 6:
				o.alert(true)
				continue
			o.suspect(p)
			o.look = p
			o.seen = maxf(o.seen, .5)

func on_kill(_e: Clockman, how: String) -> void:
	kills += 1
	by[how] = by.get(how, 0) + 1
	if how == "throw":
		whisper("again.", .4)

func _dark(l: Lamp, how: String) -> void:
	if how == "drunk": drunk += 1
	else: broke += 1
	on_noise(l.global_position, 9.0)
	var n := lit()
	whisper(["the row is ours. go inside.", "you left one on.", "two. they hum so loudly.", "better. quieter.", "yes. like that."][n])
	if n == 3: _shift(waiting[0], 1.0, 2.0)
	if n == 1: _shift(waiting[1], 1.0, 2.5)
	if n == 0:
		var boss: Array[Clockman] = [waiting[2].pop_front()]     # he comes alone; the rest wait for his whistle, but not for ever
		_shift(boss, .8, 0)
		late = 14.0

## Fresh men come running to where you are.
func _shift(who: Array[Clockman], after: float, gap: float) -> void:
	for e in who:
		e.wake()
		e.alert_in = after
		after += gap
	who.clear()

func _reserve(who: Array) -> Array[Clockman]:
	var out: Array[Clockman] = []
	for m: Array in who:
		var e := spawn(m.slice(1), true, m[0])
		e.wait = 99
		e.sleep()
		out.append(e)
	return out

func drop_ember(p: Vector3) -> void:
	var e := Mats.pick(Prop.GEAR, "Ember")
	loose.add_child(e)
	e.position = Vector3(p.x, .45, p.z)
	embers.append(e)

func whisper(t: String, chance := 1.0) -> void:
	if randf() > chance or hud.word_t > 2.2: return
	hud.word = t
	hud.word_t = 3.6
	Fx.ui("whisper%d" % (randi() % 2), -9)

func mark(k: bool) -> void:
	hud.mark = 1
	hud.killm = k

func hitstop(t: float) -> void:
	stop_t = t
	Engine.time_scale = .08

func flash_screen(a: float) -> void: hud.white = a

func lose() -> void:
	over = true
	won = false
	over_t = 0

func win() -> void:
	over = true
	won = true
	over_t = 0
	Fx.ui("ember", -4)

func _process(d: float) -> void:
	var rd := d / maxf(Engine.time_scale, .01)
	if stop_t > 0:
		stop_t -= rd
		if stop_t <= 0:
			Engine.time_scale = 1.0
	if menu: return
	street.mirror.follow(player.cam)
	rain.set_shader_parameter("eye", player.cam.global_position)
	help_t = maxf(0, help_t - d)
	if over:
		over_t += d
		if over_t > 1.2 and not auto and Input.is_action_just_pressed("accept"):
			get_tree().reload_current_scene()
		return
	time += d
	bold -= d
	if late > 0:
		late -= d
		if late <= 0: _shift(waiting[2], .2, 2.0)
	if not auto: _meeting(d)
	var n := lit()
	var hot := false
	for e in men: hot = hot or e.state >= Clockman.S.FIGHT or e.alert_in > 0
	if n > 0:
		goal = "Put out the lamps on Tinsel Row"
		sub = "%d still burning" % n
	else:
		goal = "Go into the Hotel Adequate"
		sub = "%d m" % maxi(0, int(player.global_position.distance_to(Vector3(0, 0, -52.6))))
	var door := n == 0 and player.global_position.z < -51.2 and absf(player.global_position.x) < 2.2
	if door and hot: sub = "not with them behind you"      # the door stays shut while someone is after you
	if door and not hot:
		win()
	for i in range(embers.size() - 1, -1, -1):
		var e := embers[i]
		e.rotation.y += d * 1.6
		e.position.y = .45 + sin(time * 2 + i) * .05
		var v := player.global_position + Vector3.UP * .9 - e.position
		if v.length() < 2.3 and (player.hp < 100 or player.gloam < 70):
			e.position += v.normalized() * d * 9
		if v.length() < .8:
			player.hp = minf(100, player.hp + 25)
			player.gloam = minf(95, player.gloam + 10)
			Fx.ui("ember", -8)
			e.queue_free()
			embers.remove_at(i)
	pulse.volume_db = lerpf(pulse.volume_db, -13.0 if hot else -60.0, 1 - exp(-(3.0 if hot else .5) * d))

# ---------------------------------------------------------------- keys, pad, menu
func menu_rows() -> Array:
	return ["Continue", "Start again", "Look speed  %d" % roundi(sens * 10), "Sound  %d" % roundi(volume * 10), "Full screen  " + ("on" if get_window().mode == Window.MODE_FULLSCREEN else "off"), "Show frame rate  " + ("on" if show_fps else "off"), "Speed test  (half a minute)", "Quit"]

func toggle_menu(on: bool) -> void:
	menu = on
	get_tree().paused = on
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED
	menu_i = 0

func full() -> void:
	get_window().mode = Window.MODE_MAXIMIZED if get_window().mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN

## Leaving the window pauses the game instead of letting the shift shoot you.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not auto and not over and not menu and is_node_ready(): toggle_menu(true)

func _input(e: InputEvent) -> void:
	if auto: return
	if e is InputEventJoypadButton or e is InputEventJoypadMotion and absf(e.axis_value) > .5: pad = true
	elif e is InputEventKey or e is InputEventMouseButton: pad = false
	if e.is_action_pressed("full"): full()
	if e.is_action_pressed("menu"):
		toggle_menu(not menu)
		return
	if not menu:
		player.sens = sens
		return
	var r := menu_rows().size()
	var side := 0
	if e is InputEventMouseMotion:
		menu_i = clampi(roundi((e.position.y - hud.size.y * Hud.MENU_Y + 9) / Hud.MENU_STEP), 0, r - 1)
	if e.is_action_pressed("ui_down"): menu_i = (menu_i + 1) % r
	if e.is_action_pressed("ui_up"): menu_i = (menu_i + r - 1) % r
	if e.is_action_pressed("ui_left"): side = -1
	if e.is_action_pressed("ui_right"): side = 1
	var go: bool = e.is_action_pressed("accept") or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT)
	if go and menu_i in [2, 3]: side = 1
	match menu_i:
		0:
			if go: toggle_menu(false)
		1:
			if go:
				toggle_menu(false)
				get_tree().reload_current_scene()
		2:
			if side != 0:
				sens = clampf(sens + side * .1, .2, 2.5) if not go or sens < 2.45 else .2
				player.sens = sens
		3:
			if side != 0:
				volume = clampf(volume + side * .1, 0, 1) if not go or volume < .95 else 0.0
				AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, .0001)))
		4:
			if go or side != 0: full()
		5:
			if go or side != 0: show_fps = not show_fps
		6:
			if go:
				Bench.on = true
				menu = false
				get_tree().paused = false
				get_tree().reload_current_scene()
		7:
			if go: get_tree().quit()
	if is_inside_tree(): get_viewport().set_input_as_handled()

func _keys() -> void:
	if InputMap.has_action("shoot"): return
	var K := {"forward": [KEY_W], "back": [KEY_S], "left": [KEY_A], "right": [KEY_D], "jump": [KEY_SPACE], "crouch": [KEY_C, KEY_CTRL], "run": [KEY_SHIFT], "reload": [KEY_R], "clasp": [KEY_Q], "blast": [KEY_F], "aim": [KEY_Z], "full": [KEY_F11], "menu": [KEY_ESCAPE], "accept": [KEY_ENTER, KEY_KP_ENTER], "shoot": [], "fan": [KEY_E, KEY_V], "look_left": [], "look_right": [], "look_up": [], "look_down": []}
	for a: String in K:
		InputMap.add_action(a, .18)
		for k: int in K[a]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(a, e)
	for m: Array in [["shoot", MOUSE_BUTTON_LEFT], ["aim", MOUSE_BUTTON_RIGHT], ["clasp", MOUSE_BUTTON_MIDDLE]]:
		var e := InputEventMouseButton.new()
		e.button_index = m[1]
		InputMap.action_add_event(m[0], e)
	for b: Array in [["jump", JOY_BUTTON_A], ["crouch", JOY_BUTTON_B], ["reload", JOY_BUTTON_X], ["blast", JOY_BUTTON_Y], ["clasp", JOY_BUTTON_LEFT_SHOULDER], ["fan", JOY_BUTTON_RIGHT_SHOULDER], ["run", JOY_BUTTON_LEFT_STICK], ["menu", JOY_BUTTON_START], ["accept", JOY_BUTTON_A]]:
		var e := InputEventJoypadButton.new()
		e.button_index = b[1]
		InputMap.action_add_event(b[0], e)
	for x: Array in [["left", 0, -1], ["right", 0, 1], ["forward", 1, -1], ["back", 1, 1], ["look_left", 2, -1], ["look_right", 2, 1], ["look_up", 3, -1], ["look_down", 3, 1], ["aim", 4, 1], ["shoot", 5, 1]]:
		var e := InputEventJoypadMotion.new()
		e.axis = x[1]
		e.axis_value = x[2]
		InputMap.action_add_event(x[0], e)

class_name Hud extends Control
## Drawn by hand: goal, health, gloam, shots, warnings. Never marks an enemy.
const INK := Color(.02, .03, .08, .92)
const PALE := Color("dfe8ff")
const BLUE := Color("4f74ff")
const SOFT := Color("8fa8ff")
const DIM := Color("7f92c8")
const AMBER := Color("ffa82e")
const RED := Color("ff5a5a")
const CROSS: Array[Vector2] = [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]
const CORNERS: Array[Vector2] = [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]
const MENU_Y := .26                        # first menu line, share of the height
const MENU_STEP := 44.0
# what, keyboard and mouse, PlayStation controller
const HELP := [["Shoot", "Left mouse", "R2"], ["Aim  /  reload", "Right mouse  /  R", "L2  /  Square"], ["Clasp: grab, throw", "Q", "L1"], ["Blast the light out", "F", "Triangle"],
	["Fan: slash", "E", "R1"], ["Cut in a direction", "flick the view + E", "flick the view + R1"], ["Thrust", "hold E, let go", "hold R1, let go"], ["Low cut  /  slam", "E crouched  /  in air", "R1 crouched  /  in air"],
	["Tear a held man", "E  (+ a direction)", "R1  (+ a direction)"], ["Run", "Shift", "L3"], ["Crouch  /  jump", "C  /  Space", "Circle  /  Cross"], ["Menu  /  full screen", "Esc  /  F11", "Options"]]
var g: Game
var font: Font
var white := 0.0
var mark := 0.0
var claw := 0.0
var killm := false
var word := ""
var word_t := 0.0
var bump := 0.0                            # the goal line lights up when it changes
var goal_was := ""
var tip := ""
var tip_a := 0.0
var quad := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	var f := SystemFont.new()
	f.font_names = ["Avenir Next Condensed", "Helvetica Neue", "sans-serif"]
	f.font_weight = 700
	font = f

func _process(d: float) -> void:
	white = maxf(0, white - d * 1.6)
	mark = maxf(0, mark - d * 4)
	word_t = maxf(0, word_t - d)
	bump = maxf(0, bump - d * .6)
	if g.goal != goal_was:
		goal_was = g.goal
		bump = 1
	var t := g.tip()
	if t != "": tip = t
	tip_a = move_toward(tip_a, 1.0 if t != "" else 0.0, d * 6)
	queue_redraw()

func say(p: Vector2, t: String, s: int, c: Color, al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	draw_string_outline(font, p, t, al, w, s, 7, Color(INK, c.a * .92))
	draw_string(font, p, t, al, w, s, c)

func _slab(p: Vector2, w: float, h: float, grow: float, c: Color) -> void:
	var sk := 7.0 * (h + grow * 2) / 15.0
	quad[0] = p + Vector2(sk - grow, -grow)
	quad[1] = p + Vector2(w + sk + grow, -grow)
	quad[2] = p + Vector2(w + grow, h + grow)
	quad[3] = p + Vector2(-grow, h + grow)
	draw_colored_polygon(quad, c)

func bar(p: Vector2, w: float, h: float, v: float, c: Color) -> void:
	_slab(p, w, h, 3, INK)
	if v > .01: _slab(p, w * minf(v, 1), h, 0, c)

func _draw() -> void:
	var W := size.x
	var H := size.y
	var p := g.player
	var c := Vector2(W, H) / 2
	if white > 0: draw_rect(Rect2(0, 0, W, H), Color(.72, .82, 1, white * .85))
	if p.hurt_t > 0 or p.hp <= 0:
		var a := p.hurt_t * .45 if p.hp > 0 else .45
		for i in 8:
			var k := i * 14.0
			draw_rect(Rect2(k / 2, k / 2, W - k, H - k), Color(.75, .10, .16, a * (1 - i / 8.0)), false, 7)
	if g.menu:
		_menu(W, H)
		return
	if g.over:
		_card(W, H)
		return
	# goal, always in view
	say(Vector2(34, 50), g.goal, 25, PALE.lerp(AMBER, bump * .8))
	say(Vector2(34, 77), g.sub, 17, Color("9db2ea"))
	for i in g.street.lamps.size():
		var o := Vector2(43 + i * 25, 98)
		draw_circle(o, 9, INK, true, -1, true)
		draw_circle(o, 6, AMBER if g.street.lamps[i].alive else Color("26325c"), true, -1, true)
	# you
	bar(Vector2(34, H - 58), 230, 14, p.hp / 100, PALE if p.hp > 30 else RED)
	bar(Vector2(34, H - 32), 230, 8, p.gloam / 100, BLUE if p.cracked <= 0 else Color("7d3ba0"))
	var tick := Vector2(34 + 230 * .25, H - 32)
	draw_line(tick + Vector2(4, -1), tick + Vector2(0, 9), INK, 2)          # enough light for a blast from here on
	if p.cracked > 0: say(Vector2(34, H - 72), "cracked", 17, Color("c58bff"))
	elif p.light < .16: say(Vector2(34, H - 72), "in the dark" + ("  ·  healing" if p.hp < 100 and p.hush > 1 else ""), 17, SOFT)
	for i in 6:
		var o := Vector2(W - 44 - i * 21, H - 42)
		draw_circle(o, 9, INK, true, -1, true)
		if p.reload <= 0 and i < p.ammo: draw_circle(o, 6, PALE, true, -1, true)
	if p.reload > 0: say(Vector2(W - 234, H - 64), "reloading", 17, PALE, HORIZONTAL_ALIGNMENT_RIGHT, 200)
	# sight
	var gap := lerpf(7, 3, p.aim) + clampf(p.rec.x, 0, .4) * 45
	for v in CROSS: draw_line(c + v * (gap - 1), c + v * (gap + 9), INK, 4)
	for v in CROSS: draw_line(c + v * gap, c + v * (gap + 8), PALE, 2)
	# the claw: two hooks beside the sight that close when there is something it can take
	claw = lerpf(claw, 1.0 if p.target != null and p.reach == null else 0.0, .35)
	if claw > .03:
		for x: float in [0.0, PI]:
			var r := lerpf(34, 24, claw)
			draw_arc(c, r, x - .62, x + .62, 12, Color(INK, claw * .9), 6, true)
			draw_arc(c, r, x - .56, x + .56, 12, Color(BLUE.lerp(PALE, .35), claw), 3, true)
	if mark > 0:
		for v in CORNERS:
			draw_line(c + v * 9, c + v * (15 + 5 * mark), INK, 5)
			draw_line(c + v * 9.5, c + v * (14.5 + 5 * mark), RED if killm else PALE, 2.5)
	# warning: an arc on the side where someone is noticing you, filling as he makes up his mind
	for e in g.men:
		if e.seen > .04 and e.state < Clockman.S.FIGHT:
			var a := _side(e.global_position)
			var show := minf(1, e.seen * 6)
			var sp := .04 + .30 * e.seen
			draw_arc(c, 128, a - .37, a + .37, 24, Color(INK, .7 * show), 11, true)
			draw_arc(c, 128, a - sp, a + sp, 24, Color(AMBER.lerp(Color("ff4030"), clampf(e.seen * 2 - 1, 0, 1)), show), 6, true)
	if p.hurt_t > 0:
		var a := _side(p.hurt_from)
		draw_arc(c, 156, a - .26, a + .26, 16, Color(1, .2, .25, p.hurt_t), 8, true)
	if word_t > 0:
		var a := minf(1, word_t)
		say(Vector2(0, H * .74), word, 25, Color(.56, .68, 1, a), HORIZONTAL_ALIGNMENT_CENTER, W)
	if tip_a > 0: say(Vector2(0, H * .82), tip, 18, Color(PALE, tip_a), HORIZONTAL_ALIGNMENT_CENTER, W)
	if g.help_t > 0 and not g.auto: _help(W - 500, H * .30, 240, HELP.size(), minf(1, g.help_t))
	if g.show_fps: say(Vector2(W - 834, 32), "%d frames per second   %d x %d%s" % [Engine.get_frames_per_second(), get_window().size.x, get_window().size.y, g.pace.words()], 15, DIM, HORIZONTAL_ALIGNMENT_RIGHT, 800)

func _side(at: Vector3) -> float:
	var v := at - g.player.global_position
	return atan2(v.x, -v.z) + g.player.yaw - PI / 2

## The keys, in columns of `rows` lines.
func _help(x: float, y: float, w: float, rows: int, a: float) -> void:
	for i in HELP.size():
		var at := Vector2(x + (i / rows) * 420.0, y + (i % rows) * 27.0)
		say(at, HELP[i][0], 17, Color(PALE, a), HORIZONTAL_ALIGNMENT_RIGHT, w)
		say(at + Vector2(w + 18, 0), HELP[i][2 if g.pad else 1], 17, Color(SOFT, a))

func _menu(W: float, H: float) -> void:
	draw_rect(Rect2(0, 0, W, H), Color(.01, .02, .07, .84))
	say(Vector2(0, H * .16), "LIGHTS OUT 2", 54, PALE, HORIZONTAL_ALIGNMENT_CENTER, W)
	var r := g.menu_rows()
	for i in r.size():
		var s := i == g.menu_i
		say(Vector2(0, H * MENU_Y + i * MENU_STEP), ("›  %s  ‹" % r[i]) if s else r[i], 26, PALE if s else DIM, HORIZONTAL_ALIGNMENT_CENTER, W)
	_help(W / 2 - 640, H * MENU_Y + r.size() * MENU_STEP + 36, 210, 4, 1)
	say(Vector2(0, H - 40), "arrows and Cross to choose, left and right to change" if g.pad else "mouse or arrows to choose, left and right to change", 16, DIM, HORIZONTAL_ALIGNMENT_CENTER, W)

func _card(W: float, H: float) -> void:
	draw_rect(Rect2(0, 0, W, H), Color(.01, .02, .07, clampf(g.over_t * .6, 0, .72)))
	var a := clampf(g.over_t - .5, 0, 1)
	say(Vector2(0, H * .42), "tinsel row is dark." if g.won else "the lamps are still on.", 50, Color(PALE, a), HORIZONTAL_ALIGNMENT_CENTER, W)
	say(Vector2(0, H * .42 + 46), "%d:%02d   ·   %d of noonday's crew   ·   %d lamps drunk, %d broken" % [int(g.time) / 60, int(g.time) % 60, g.kills, g.drunk, g.broke], 21, Color(SOFT, a), HORIZONTAL_ALIGNMENT_CENTER, W)
	say(Vector2(0, H * .42 + 120), "%s to go again" % ("Cross" if g.pad else "Enter"), 21, Color(PALE, clampf(g.over_t - 1.2, 0, 1)), HORIZONTAL_ALIGNMENT_CENTER, W)

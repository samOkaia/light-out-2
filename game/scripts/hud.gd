class_name Hud extends Control
## Drawn by hand: goal, health, gloam, shots, warnings. Never marks an enemy.
var g: Game; var font: Font; var white := 0.0; var mark := 0.0; var killm := false; var word := ""; var word_t := 0.0; var pop := 0.0
const INK := Color(.02, .03, .08, .92); const PALE := Color("dfe8ff"); const BLUE := Color("4f74ff"); const AMBER := Color("ffa82e")
func _ready() -> void: set_anchors_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE; var f := SystemFont.new(); f.font_names = ["Avenir Next Condensed", "Helvetica Neue", "sans-serif"]; f.font_weight = 700; font = f
func _process(d: float) -> void: white = maxf(0, white - d * 1.3); mark = maxf(0, mark - d * 4); word_t = maxf(0, word_t - d); pop = maxf(0, pop - d * 1.5); queue_redraw()
func say(p: Vector2, t: String, s: int, c: Color, al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	draw_string_outline(font, p, t, al, w, s, 8, INK); draw_string(font, p, t, al, w, s, c)
func bar(p: Vector2, w: float, h: float, v: float, c: Color) -> void:
	var sk := 7.0; var q := func(x0: float, x1: float, i: float) -> PackedVector2Array: return PackedVector2Array([p + Vector2(x0 + sk + i, i), p + Vector2(x1 + sk - i, i), p + Vector2(x1 - i, h - i), p + Vector2(x0 + i, h - i)])
	draw_colored_polygon(q.call(-4., w + 4., -3.), INK); if v > .02: draw_colored_polygon(q.call(0., w * v, 0.), c)
func _draw() -> void:
	var W := size.x; var H := size.y; var p := g.player; var c := Vector2(W, H) / 2
	if white > 0: draw_rect(Rect2(0, 0, W, H), Color(.72, .82, 1, white * .85))
	if p.hurt_t > 0 or p.hp <= 0:
		var a := p.hurt_t * .5 if p.hp > 0 else .55
		for i in 10: var k := i * 16.0; draw_rect(Rect2(k / 2, k / 2, W - k, H - k), Color(.75, .10, .16, a * (1 - i / 10.0)), false, 9)
	if g.over: _card(W, H); return
	say(Vector2(34, 50), g.goal, 25, PALE); say(Vector2(34, 78), g.sub, 17, AMBER if g.alarmed and g.left() > 0 else Color("9db2ea"))
	for i in g.street.lamps.size(): var l := g.street.lamps[i]; var o := Vector2(46 + i * 27, 101); draw_circle(o, 10, INK); draw_circle(o, 7, AMBER if l.alive else Color("26325c"))
	bar(Vector2(34, H - 52), 230, 15, p.hp / 100, PALE if p.hp > 30 else Color("ff5a5a")); bar(Vector2(34, H - 28), 230, 9, p.gloam / 100, BLUE if p.cracked <= 0 else Color("7d3ba0"))
	if p.light < .16: say(Vector2(34, H - 66), "in the dark" + ("  ·  healing" if p.hp < 100 else ""), 17, Color("8fa8ff"))
	for i in 6: var o := Vector2(W - 44 - i * 21, H - 38); draw_circle(o, 9, INK); if p.reload <= 0 and i < p.ammo: draw_circle(o, 6, PALE)
	if p.reload > 0: say(Vector2(W - 170, H - 58), "reloading", 17, PALE)
	var gap := lerpf(7, 3, p.aim) + p.rec.x * 60
	for v: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]: draw_line(c + v * gap, c + v * (gap + 9), INK, 5); draw_line(c + v * (gap + 1), c + v * (gap + 8), PALE, 2)
	if mark > 0: for v: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]: draw_line(c + v * 9, c + v * (16 + 5 * mark), INK, 6); draw_line(c + v * 9, c + v * (16 + 5 * mark), Color("ff5a5a") if killm else PALE, 3)
	# warning: an arc on the side where someone is noticing you, filling as he makes up his mind
	for e: Clockman in get_tree().get_nodes_in_group("enemies"):
		if e.alive() and e.seen > .04 and e.state < Clockman.S.FIGHT:
			var v := e.global_position - p.global_position; var a := atan2(v.x, -v.z) + p.yaw - PI / 2; var sp := .16 + .22 * e.seen; draw_arc(c, 128, a - .40, a + .40, 20, INK, 13, true); draw_arc(c, 128, a - sp, a + sp, 20, AMBER.lerp(Color("ff4030"), clampf(e.seen * 2 - 1, 0, 1)), 7, true)
	if p.hurt_t > 0: var v := p.hurt_from - p.global_position; var a := atan2(v.x, -v.z) + p.yaw - PI / 2; draw_arc(c, 160, a - .3, a + .3, 16, Color(1, .2, .25, p.hurt_t), 10, true)
	if word_t > 0: draw_string_outline(font, Vector2(0, H * .74), word, HORIZONTAL_ALIGNMENT_CENTER, W, 25, 7, Color(INK, minf(1, word_t) * .9)); draw_string(font, Vector2(0, H * .74), word, HORIZONTAL_ALIGNMENT_CENTER, W, 25, Color(.56, .68, 1, minf(1, word_t)))
	if g.help_t > 0 and not g.auto: _help(W, H, minf(1, g.help_t))
	if g.menu: _menu(W, H)
	if g.show_fps: say(Vector2(W - 330, 32), "%d frames per second   %d x %d" % [Engine.get_frames_per_second(), get_window().size.x, get_window().size.y], 16, PALE)
func _help(W: float, H: float, a: float) -> void:
	var pad := g.pad; var rows := [["Shoot", "Left mouse", "R2"], ["Fan: slash", "Right mouse", "R1"], ["Clasp: grab, again to throw", "Q", "L1"], ["Blast the light out", "F", "Triangle"], ["Aim", "Z", "L2"], ["Reload", "R", "Square"], ["Run  /  crouch  /  jump", "Shift  /  C  /  Space", "L3  /  Circle  /  Cross"], ["Full screen  /  menu", "F11  /  Esc", "Options"]]
	var y := H * .30; for r: Array in rows: say(Vector2(W - 520, y), r[0], 17, Color(PALE, a), HORIZONTAL_ALIGNMENT_RIGHT, 250); say(Vector2(W - 250, y), r[2] if pad else r[1], 17, Color(Color("8fa8ff"), a)); y += 27
func _menu(W: float, H: float) -> void:
	draw_rect(Rect2(0, 0, W, H), Color(.01, .02, .07, .80)); say(Vector2(0, H * .22), "LIGHTS OUT 2", 56, PALE, HORIZONTAL_ALIGNMENT_CENTER, W); var r := g.menu_rows()
	for i in r.size(): var s := i == g.menu_i; say(Vector2(0, H * .36 + i * 46), ("›  %s  ‹" % r[i]) if s else r[i], 27, PALE if s else Color("7f92c8"), HORIZONTAL_ALIGNMENT_CENTER, W)
	say(Vector2(0, H * .36 + r.size() * 46 + 30), "arrows or mouse to choose, left and right to change", 16, Color("7f92c8"), HORIZONTAL_ALIGNMENT_CENTER, W); g.help_t = 1; _help(W + 40, H * 1.62, 0.0)
func _card(W: float, H: float) -> void:
	draw_rect(Rect2(0, 0, W, H), Color(.01, .02, .07, clampf(g.over_t * .6, 0, .72))); var a := clampf(g.over_t - .5, 0, 1)
	say(Vector2(0, H * .40), "tinsel row is dark." if g.won else "the lamps are still on.", 50, Color(PALE, a), HORIZONTAL_ALIGNMENT_CENTER, W); say(Vector2(0, H * .47), "%d:%02d  ·  %d clockmen  ·  %d lamps drunk, %d broken" % [int(g.time) / 60, int(g.time) % 60, g.kills, g.drunk, g.broke], 21, Color(Color("8fa8ff"), a), HORIZONTAL_ALIGNMENT_CENTER, W)
	say(Vector2(0, H * .58), "Enter or Cross to go again", 21, Color(PALE, a), HORIZONTAL_ALIGNMENT_CENTER, W)

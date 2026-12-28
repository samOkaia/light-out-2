class_name Auto extends Node
## Plays the slice by itself to test it: -- --auto [--style=loud|dark] [--seed=3] [--shots=1.5] [--name=x]
## Uses only player.bot and the view angles. Never touches the mouse. Turns, aims and reacts like a person, not a machine.
var g: Game
var p: Player
var style := "loud"
var shots := 0.0
var tag := "auto"
var shot_t := 0.0
var shot_n := 0
var rng := RandomNumberGenerator.new()
var yv := 0.0
var pv := 0.0
var err := Vector2.ZERO
var err_t := 0.0
var fire_t := 0.0
var clasp_t := 0.0
var fan_t := 0.0
var hold := 0.0
var path := PackedVector3Array()
var path_i := 0
var path_t := 0.0
var strafe := 1.0
var old := Vector3.ZERO
var old_t := 0.0
var stuck := 0
var fight := 0.0
var close := 0.0
var grabs := 0
var seen_t := {}
var dark_t := 0.0
var low := 100.0
var held_was: Node
var react := 0.0
var fought := -9.0
var eyes_on: Clockman
var log_on := false
var log_t := 0.0
var cost := PackedInt32Array()              # microseconds of each frame (without a picture: script, physics, engine)
var tick := 0
var trick := ""                             # which cut the hands ask for now: keys, crouch, jump, a flick of the view, or a long press
var trick_t := -1.0
const TRICKS := ["", "", "", "left", "right", "up", "over", "low", "slam", "thrust", "flick"]
var twist := 1.0
var fetch_t := 3.0
var tears := false                          # what happens to the man in the claw this time

func _ready() -> void:
	g = get_parent()
	p = g.player
	process_priority = -10
	var sd := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--style="): style = a.get_slice("=", 1)
		if a.begins_with("--seed="): sd = int(a.get_slice("=", 1))
		if a.begins_with("--shots="): shots = float(a.get_slice("=", 1))
		if a.begins_with("--name="): tag = a.get_slice("=", 1)
		if a == "--log": log_on = true
	rng.seed = sd                            # game.gd has already seeded the men with the same number

func _process(d: float) -> void:
	if shots > 0:
		# software drawing is slow: draw only the frames that are kept
		shot_t -= d
		Auto.draw(g, shot_t <= 0)
		if shot_t <= 0:
			shot_t = shots
			_shot()
	if g.over:
		if g.over_t > 1.6: _report()
		return
	if g.time > 160:
		for e in g.men: print("LEFT ", Clockman.S.keys()[e.state], " at ", e.global_position, " hp ", e.hp, " sees ", _sees(e))
		print("ME at ", p.global_position, " holding ", p.holding, " ammo ", p.ammo, " pitch ", p.pitch, " yaw ", p.yaw, " reach ", p.reach, " bot ", p.bot)
		_report()
		return
	if d <= 0: return
	var now := Time.get_ticks_usec()
	if tick > 0: cost.append(now - tick)
	tick = now
	for k in ["shoot", "clasp", "fan", "blast", "jump", "reload"]: p.bot[k] = false
	fire_t -= d
	clasp_t -= d
	fan_t -= d
	err_t -= d
	if err_t <= 0:
		err_t = rng.randf_range(.25, .5)
		err = Vector2(rng.randfn(0, .045), rng.randfn(0, .035))
	low = minf(low, p.hp)
	if p.light < .18: dark_t += d
	if p.holding != held_was:
		held_was = p.holding
		hold = 0
		if held_was is Clockman: grabs += 1
		tears = rng.randf() < .5
	hold += d
	react -= d
	var hot: Clockman = null
	var best := 99.0
	var mad := false
	for e in g.men:
		if e == p.holding: continue
		var l := e.global_position.distance_to(p.global_position)
		if e.fighting():
			mad = true
			l -= 4
		if not _sees(e): l += 30
		if l < best:
			best = l
			hot = e
	if mad:
		fight += d
		fought = g.time
		var near := 99.0
		for e in g.men: near = minf(near, e.global_position.distance_to(p.global_position))
		if near < 4.0: close += d
	if hot != eyes_on:                       # a person needs a moment for a new face
		eyes_on = hot
		react = rng.randf_range(.25, .5)
	if react > 0:
		fire_t = maxf(fire_t, .05)
		clasp_t = maxf(clasp_t, .05)
		fan_t = maxf(fan_t, .05)
	if log_on:
		log_t -= d
		if log_t <= 0:
			log_t = 1
			print("%5.1f z %5.1f x %4.1f hp %3d gl %3d lit %d men %d light %.2f %s hold %s" % [g.time, p.global_position.z, p.global_position.x, p.hp, p.gloam, g.lit(), g.men.size(), p.light, " ".join(g.men.map(func(e: Clockman) -> String: return "%s%d%s" % [Clockman.S.keys()[e.state].substr(0, 2), int(e.global_position.distance_to(p.global_position)), "." if e.knows else ""])), p.holding != null])
	if style == "dark" and not mad: _sneak(d, hot)
	else: _brawl(d, hot, mad)
	if trick_t >= 0: _trick(d)
	# stuck: wants to walk but does not get anywhere
	old_t += d
	if mad or p.bot.get("move", Vector2.ZERO).length() < .5:        # only counts while he wants to walk all the time
		old_t = 0
		old = p.global_position
	if old_t > 2:
		var m: Vector2 = p.bot.get("move", Vector2.ZERO)
		if m.length() > .5 and old.distance_to(p.global_position) < .3 and not mad:
			stuck += 1
			print("STUCK at ", p.global_position, " time ", g.time, " vel ", p.velocity, " move ", m, " yaw ", p.yaw, " path ", path.slice(path_i, path_i + 3), " touches ", p.get_last_slide_collision().get_collider() if p.get_last_slide_collision() else null)
			p.bot.jump = true
			strafe = -strafe
		old = p.global_position
		old_t = 0

func _sees(e: Clockman) -> bool: return p._clear_line(p.cam.global_position, e.middle()).is_empty()

func _look(at: Vector3, d: float, exact := false) -> float:
	var v := at - p.cam.global_position
	var k := .3 if exact else 1.0
	var ty := atan2(-v.x, -v.z) + err.x * k
	var tp := atan2(v.y, Vector2(v.x, v.z).length()) + err.y * k
	yv += (angle_difference(p.yaw, ty) * 120 - yv * 20) * d
	pv += ((tp - p.pitch) * 120 - pv * 20) * d
	yv = clampf(yv, -6, 6)
	p.yaw += yv * d
	p.pitch = clampf(p.pitch + pv * d, -1.4, 1.4)
	return p.ahead().angle_to(v.normalized())

func _walk(to: Vector3, d: float, run := false) -> float:
	path_t -= d
	if path_t <= 0 or path_i >= path.size():
		path_t = .5
		path_i = 0
		path = NavigationServer3D.map_get_path(p.get_world_3d().navigation_map, p.global_position, to, true)
	while path_i < path.size() and Vector2(path[path_i].x - p.global_position.x, path[path_i].z - p.global_position.z).length() < .5: path_i += 1
	var v := (path[path_i] if path_i < path.size() else to) - p.global_position
	v.y = 0
	_move(v.normalized(), run)
	return Vector2(to.x - p.global_position.x, to.z - p.global_position.z).length()

func _move(v: Vector3, run := false) -> void:
	var l := Basis(Vector3.UP, -p.yaw) * v
	p.bot.move = Vector2(l.x, l.z)
	p.bot.run = run

func _anyone(r: float) -> bool:
	for e in g.men:
		if e.global_position.distance_to(p.global_position) < r: return true
	return false

func _lamp() -> Lamp:
	var best: Lamp = null
	for l in g.street.lamps:
		if l.alive and (best == null or l.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position)): best = l
	return best

func _travel(d: float) -> void:
	if g.time - fought < 1.6 and g.time - fought > 0 and not _anyone(16):       # catches breath and looks round after a fight
		_move(Vector3.ZERO)
		_look(p.cam.global_position + Vector3(sin(g.time * 2.5) * 6, 0, -5), d)
		return
	p.bot.crouch = false
	if _fetch(d): return
	var l := _lamp()
	if l == null:
		_walk(Vector3(0, 0, -52), d, true)
		_look(Vector3(0, 1.5, -56), d)
		return
	var head := l.head.global_position
	var off := _look(head, d, true)
	if p.cam.global_position.distance_to(head) > 11 or not p._clear_line(p.cam.global_position, head + Vector3.DOWN * .5).is_empty(): _walk(l.ground_point(), d, not _anyone(22))
	elif style == "dark" and p.gloam < 60:
		_walk(l.ground_point(), d)
		if head.distance_to(p.cam.global_position) < 6.5 and off < .12 and clasp_t <= 0 and p.reach == null and p.drinking == null and p.holding == null:
			p.bot.clasp = true
			clasp_t = 1.0
	else:
		_move(Vector3.ZERO)
		if off < .05 and fire_t <= 0:
			p.bot.shoot = true
			fire_t = rng.randf_range(.45, .7)

## Now and then picks something up, carries it a moment and throws it.
func _fetch(d: float) -> bool:
	fetch_t -= d
	if p.holding is Prop:
		if hold > .9: p.bot.clasp = true
		return false
	if fetch_t > 0 or p.holding != null or _anyone(9): return false
	if fetch_t < -3.0:
		fetch_t = 7
		return false
	var best: Prop = null
	for q in g.props:
		var l := q.global_position.distance_to(p.global_position)
		if q.wide > .09 and not q.held and l < 5 and (best == null or l < best.global_position.distance_to(p.global_position)): best = q
	if best == null: return false
	_move(Vector3.ZERO)
	if _look(best.global_position, d, true) < .10 and p.target is Prop and p.reach == null and clasp_t <= 0:
		p.bot.clasp = true
		clasp_t = 1.0
		fetch_t = 9
	return true

func _brawl(d: float, e: Clockman, mad: bool) -> void:
	p.bot.crouch = false
	if e == null or not _sees(e) or (not mad and e.global_position.distance_to(p.global_position) > 14):
		if p.holding is Clockman and hold > 1.2: p.bot.clasp = true
		if mad and e: _look(e.middle(), d)
		if mad and e and not _sees(e):
			_move(Vector3.ZERO)
			if g.time - seen_t.get("wait", 0.0) > 3.0: _travel(d)
			return
		_travel(d)
		return
	seen_t.wait = g.time
	var to := e.global_position - p.global_position
	to.y = 0
	var l := to.length()
	var off := _look(e.middle(), d)
	if rng.randf() < d * .7: strafe = -strafe
	var side := to.normalized().rotated(Vector3.UP, PI / 2) * strafe
	var go := side * .5
	if l > 4.5: go += to.normalized()
	elif l < 1.6: go -= to.normalized() * .6
	for o in g.men:                          # steps back from a raised rifle
		if o.state == Clockman.S.STRIKE and o.st < .5 and o.global_position.distance_to(p.global_position) < 2.8 and o.st > .22: go = p.global_position - o.global_position
	go.y = 0
	_move(go.limit_length(1))
	if p.gloam > 80 and l < 6: p.bot.blast = true
	if p.holding is Clockman:
		if hold > .8 and tears and trick_t < 0 and p.tear < 0:
			_cut(["", "up", "left", "right", "low"][rng.randi() % 5])
			hold = .1
			tears = false                     # once is enough: what is left of him is thrown
		elif not tears and hold > .9 and off < .10: p.bot.clasp = true          # throw him at the next one
		elif hold > .5 and off < .07 and fire_t <= 0: _fire()
	elif l < 5.5 and clasp_t <= 0 and off < .2 and e.st > .2:
		p.bot.clasp = true
		clasp_t = rng.randf_range(2.6, 4.0)
	if l < 2.9 and fan_t <= 0 and off < .5 and trick_t < 0 and not p.holding is Clockman:
		_cut(TRICKS[rng.randi() % TRICKS.size()])
		fan_t = rng.randf_range(.6, 1.0)
	elif off < .06 and fire_t <= 0 and l > 2.5: _fire()

func _cut(what: String) -> void:
	trick = what
	trick_t = 0
	twist = -twist

func _trick(d: float) -> void:
	var was := trick_t
	trick_t += d
	var tap := .10
	match trick:
		"left": p.bot.move = Vector2(-1, 0)
		"right": p.bot.move = Vector2(1, 0)
		"up": p.bot.move = Vector2(0, 1)
		"over":
			p.bot.move = Vector2(0, -1)
			p.bot.run = p.holding == null
		"low": p.bot.crouch = true
		"slam":
			p.bot.jump = was <= 0
			tap = .22
		"flick": p.yaw += 5.0 * twist * d
	p.bot.fan = trick_t >= tap and (was < tap or trick == "thrust")
	if trick_t > (tap + .4 if trick == "thrust" else tap + .02): trick_t = -1

func _fire() -> void:
	p.bot.shoot = true
	fire_t = rng.randf_range(.5, .95)

## Drinks lamps, keeps low, takes lone men from the dark, stands still while someone is getting suspicious.
func _sneak(d: float, e: Clockman) -> void:
	p.bot.crouch = true
	var worry := 0.0
	for o in g.men: worry = maxf(worry, o.seen if o != p.holding else 0.0)
	if p.holding is Clockman:
		_move(Vector3.ZERO)
		if hold > .8 and fan_t <= 0 and trick_t < 0:
			if p.holding.gone: p.bot.clasp = true
			else: _cut(["", "up", "left", "right", "low"][rng.randi() % 5])
			fan_t = 1.3
		return
	if e and _sees(e):
		var l := e.global_position.distance_to(p.global_position)
		var far := 8.0 if p.light < .2 else 5.6
		if l < far:
			var off := _look(e.middle(), d, true)
			_move(Vector3.ZERO)
			if off < .15 and clasp_t <= 0:
				p.bot.clasp = true
				clasp_t = 1.2
			return
		if worry > .15 and p.light < .2 and l < 16:                    # wait it out in the dark
			_look(e.middle(), d)
			_move(Vector3.ZERO)
			return
	var t := _lamp()
	if t == null:
		_walk(Vector3(0, 0, -52), d)
		_look(Vector3(0, 1.5, -56), d)
		return
	var head := t.head.global_position
	var off := _look(head, d, true)
	var l := p.cam.global_position.distance_to(head)
	p.bot.crouch = l < 16 or worry > 0
	if l > 9.2 or not p._clear_line(p.cam.global_position, head + Vector3.DOWN * .3).is_empty(): _walk(t.ground_point(), d)
	else:
		_move(Vector3.ZERO)
		if off < .08 and clasp_t <= 0 and p.drinking == null and p.reach == null:
			if l > (9.0 if p.light < .2 else 7.2): _walk(t.ground_point(), d)
			else:
				if p.gloam > 60: p.bot.blast = true
				p.bot.clasp = true
				clasp_t = 1.0

func _shot() -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	print("pic %d at %.1f game, %.1f clock" % [shot_n, g.time, Time.get_ticks_msec() / 1000.0])
	img.save_png(ProjectSettings.globalize_path("res://../review/tmp/play_%s_%02d.png" % [tag, shot_n]))
	shot_n += 1

func _report() -> void:
	# TIME_PROCESS and TIME_PHYSICS_PROCESS only give the worst frame of each second, so frames are timed here
	cost.sort()
	var sum := 0
	for c in cost: sum += c
	if cost.size() > 0: print("COST whole frame without drawing: average %.2f ms, middle %.2f, worst 1%% %.2f, worst %.2f (%d frames)" % [sum / 1000.0 / cost.size(), cost[cost.size() / 2] / 1000.0, cost[cost.size() * 99 / 100] / 1000.0, cost[-1] / 1000.0, cost.size()])
	var guns := 0
	for k: String in g.by: guns += g.by[k]
	print("AUTO %s: %s in %.1f s | kills %d %s, left %d | lamps drunk %d broken %d | damage %d, lowest health %d | fighting %.1f s, within 4 m %d%% | grabs %d | in the dark %.0f s | stuck %d" % [style, "WON" if g.won else ("LOST" if g.over else "TIME OUT"), g.time, g.kills, g.by, g.men.size(), g.drunk, g.broke, g.taken, low, fight, roundi(100 * close / maxf(fight, .01)), grabs, dark_t, stuck])
	print("AUTO moves %s, parts torn off %s" % [str(p.did).replace('"', ""), str(p.tears).replace('"', "")])
	set_process(false)
	get_tree().quit()

## Software drawing is slow, so tests draw only the frames they keep: both pictures (street and mirror) are switched off between.
static func draw(game: Game, on: bool) -> void:
	var m := RenderingServer.VIEWPORT_UPDATE_ALWAYS if on else RenderingServer.VIEWPORT_UPDATE_DISABLED
	RenderingServer.viewport_set_update_mode(game.get_viewport().get_viewport_rid(), m)
	RenderingServer.viewport_set_update_mode(game.street.mirror.get_viewport_rid(), m)

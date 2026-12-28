class_name Pace extends Node
## Safety net. When frames stay slow for a while it takes one small step, in this order: reflection every second frame,
## fewer lamp shadows, then a slightly smaller picture (never under 85%). It gives a step back only after a long quiet time,
## and if that turns out too early it never tries again: no flickering back and forth.
const SLOW := 18.0                         # milliseconds
const PATIENCE := 1.5                      # seconds
const NAMES := ["", "reflection at half rate", "fewer lamp shadows", "drawn at 92%", "drawn at 85%"]
static var level := 0                      # survives "start again"
static var fixed := false                  # giving back did not work: stay
var g: Game
var ms := 14.0                             # smoothed frame time
var slow := 0.0
var calm := 0.0
var gave := 99.0                           # seconds since a step was given back
var last := 0
var odd := false
var near_t := 0.0

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	process_priority = 40                    # after the reflection's camera has been placed
	_apply()

func _process(_d: float) -> void:
	var now := Time.get_ticks_usec()
	var d := (now - last) / 1e6
	last = now
	if level >= 1 and not g.menu:            # camera and picture stay together: the ground shows the last whole reflection
		odd = not odd
		if odd: g.street.mirror.render_target_update_mode = SubViewport.UPDATE_ONCE
	near_t -= d
	if level >= 2 and near_t <= 0:
		near_t = .5
		_lamps()
	if d > .25 or g.menu or g.over or g.time < 2.0: return      # loading, menu, switching windows: says nothing about the street
	feel(d)

func feel(d: float) -> void:
	ms = lerpf(ms, d * 1000, 1 - exp(-d / .25))
	gave += d
	slow = slow + d if ms > SLOW else 0.0
	calm = calm + d if ms < SLOW - .8 else 0.0
	if slow > PATIENCE and level < NAMES.size() - 1:
		if gave < 30: fixed = true
		level += 1
		slow = -1.0                             # a second to feel the difference before the next step
		_apply()
	elif calm > 25 and level > 0 and not fixed:
		level -= 1
		calm = 0
		gave = 0
		_apply()

func _apply() -> void:
	if level == 0: g.street.mirror.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_lamps()
	var s: float = [1.0, 1.0, 1.0, .92, .85][level]
	var v := get_viewport()
	v.scaling_3d_scale = s

## Only the two lamps nearest to you keep their shadows; a third gets one when it is clearly nearer.
func _lamps() -> void:
	var all := g.street.lamps.duplicate()
	if level < 2:
		for l: Lamp in all: l.light.shadow_enabled = true
		return
	var at := g.player.global_position
	var far := func(l: Lamp) -> float: return l.global_position.distance_to(at) - (1.5 if l.light.shadow_enabled else 0.0) + (0.0 if l.alive else 99.0)
	all.sort_custom(func(a: Lamp, b: Lamp) -> bool: return far.call(a) < far.call(b))
	for i in all.size(): all[i].light.shadow_enabled = i < 2

func words() -> String: return "" if level == 0 else "   ·   " + NAMES[level]

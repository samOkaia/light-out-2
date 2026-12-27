class_name Fx extends Node3D
## Short-lived things: sparks, shards, tracers, flashes, sounds. All from fixed pools.
static var me: Fx
var shards: MultiMeshInstance3D; var sp: Array[Dictionary] = []; const N := 220; var next := 0
var flash := OmniLight3D.new(); var players: Array[AudioStreamPlayer3D] = []; var flat: Array[AudioStreamPlayer] = []; var tr: Array[Node3D] = []
static var snd := {}
func _ready() -> void:
	me = self
	shards = MultiMeshInstance3D.new(); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.instance_count = N
	var pm := PrismMesh.new(); pm.size = Vector3(.05, .07, .012); mm.mesh = pm; shards.multimesh = mm; shards.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	shards.material_override = m; shards.custom_aabb = AABB(Vector3(-40, -5, -80), Vector3(80, 40, 120)); add_child(shards)
	for i in N: sp.append({"t": 0.0}); mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	flash.omni_range = 9; flash.light_energy = 0; add_child(flash)
	for i in 20: var a := AudioStreamPlayer3D.new(); a.max_distance = 45; a.unit_size = 6; a.attenuation_filter_cutoff_hz = 9000; add_child(a); players.append(a)
	for i in 8: var a := AudioStreamPlayer.new(); add_child(a); flat.append(a)
	for i in 8: var t := Mats.pick(preload("res://assets/gear.glb"), "Tracer"); t.visible = false; add_child(t); tr.append(t); t.set_meta("t", 0.0)
static func stream(n: String) -> AudioStream:
	if not snd.has(n): snd[n] = load("res://assets/snd/%s.wav" % n)
	return snd[n]
static func play(n: String, at: Vector3, db := 0.0, vary := .07) -> void:
	for a in me.players:
		if not a.playing: a.stream = stream(n); a.position = at; a.volume_db = db; a.pitch_scale = randf_range(1 - vary, 1 + vary); a.play(); return
static func ui(n: String, db := 0.0, vary := .05) -> void:
	for a in me.flat:
		if not a.playing: a.stream = stream(n); a.volume_db = db; a.pitch_scale = randf_range(1 - vary, 1 + vary); a.play(); return
static func burst(at: Vector3, dir: Vector3, n: int, col: Color, speed := 5.0, size := 1.0, life := .6) -> void:
	for i in n:
		var s := me.sp[me.next]
		s.p = at; s.v = (dir + Vector3(randf_range(-1, 1), randf_range(-.6, 1), randf_range(-1, 1)) * .8) * speed * randf_range(.4, 1.0)
		s.t = life * randf_range(.6, 1.4); s.s = size * randf_range(.5, 1.3); s.r = Vector3(randf(), randf(), randf()).normalized(); s.a = randf() * 6
		me.shards.multimesh.set_instance_color(me.next, col); me.next = (me.next + 1) % N
static func light(at: Vector3, col: Color, e: float, r := 9.0) -> void:
	me.flash.global_position = at; me.flash.light_color = col; me.flash.light_energy = e; me.flash.omni_range = r
static func tracer(a: Vector3, b: Vector3, mine: bool) -> void:
	for t in me.tr:
		if not t.visible:
			t.visible = true; t.set_meta("t", .06); var d := a.distance_to(b)
			if d < .5: t.visible = false; return
			t.look_at_from_position(a.lerp(b, .5), b, Vector3.UP if absf((b - a).normalized().y) < .98 else Vector3.RIGHT); t.scale = Vector3(1, 1, d) * Vector3(.8 if mine else 1.4, .8 if mine else 1.4, 1); return
func _process(d: float) -> void:
	flash.light_energy = maxf(0, flash.light_energy - flash.light_energy * 16 * d - .1 * d)
	for t in tr:
		if t.visible: t.set_meta("t", t.get_meta("t") - d); if t.get_meta("t") <= 0: t.visible = false
	for i in N:
		var s := sp[i]
		if s.t <= 0: continue
		s.t -= d; s.v.y -= 13 * d; s.p += s.v * d; s.a += 9 * d
		if s.p.y < .03: s.p.y = .03; s.v = Vector3(s.v.x * .5, absf(s.v.y) * .3, s.v.z * .5)
		var k: float = s.s * clampf(s.t * 6, 0, 1) if s.t > 0 else 0.0
		shards.multimesh.set_instance_transform(i, Transform3D(Basis(s.r, s.a).scaled(Vector3.ONE * k), s.p))

class_name Fx extends Node3D
## Short-lived things: sparks, shards, tracers, flashes, sounds. All from fixed pools.
static var me: Fx
const N := 220
class Bit:
	var p := Vector3.ZERO
	var v := Vector3.ZERO
	var r := Vector3.UP
	var a := 0.0
	var s := 1.0
	var t := 0.0
var shards: MultiMeshInstance3D
var sp: Array[Bit] = []
var next := 0
var live := 0                              # shards in the air; nothing is computed when there are none
var flash := OmniLight3D.new()
var players: Array[AudioStreamPlayer3D] = []
var flat: Array[AudioStreamPlayer] = []
var tr: Array[Node3D] = []
var blue: ShaderMaterial                   # your own shots are blue, theirs amber
var tr_t := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0])
static var snd := {}

func _ready() -> void:
	me = self
	blue = Mats.get_mat("glow_hush").duplicate()
	blue.set_shader_parameter("color", Color("9db8ff"))
	blue.set_shader_parameter("power", 2.2)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	shards = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = N
	var pm := PrismMesh.new()
	pm.size = Vector3(.05, .07, .012)
	mm.mesh = pm
	shards.multimesh = mm
	shards.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	shards.material_override = m
	shards.custom_aabb = AABB(Vector3(-40, -5, -80), Vector3(80, 40, 120))
	add_child(shards)
	for i in N:
		sp.append(Bit.new())
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	flash.omni_range = 9
	flash.light_energy = 0
	add_child(flash)
	for i in 20:
		var a := AudioStreamPlayer3D.new()
		a.max_distance = 45
		a.unit_size = 6
		a.attenuation_filter_cutoff_hz = 9000
		add_child(a)
		players.append(a)
	for i in 8:
		var a := AudioStreamPlayer.new()
		add_child(a)
		flat.append(a)
	for i in 8:
		var t := Mats.pick(preload("res://assets/gear.glb"), "Tracer")
		t.visible = false
		add_child(t)
		tr.append(t)

static func stream(n: String) -> AudioStream:
	if not snd.has(n): snd[n] = load("res://assets/snd/%s.wav" % n)
	return snd[n]

static func play(n: String, at: Vector3, db := 0.0, vary := .07) -> void:
	for a in me.players:
		if not a.playing:
			a.stream = stream(n)
			a.position = at
			a.volume_db = db
			a.pitch_scale = randf_range(1 - vary, 1 + vary)
			a.play()
			return

static func ui(n: String, db := 0.0, vary := .05) -> void:
	for a in me.flat:
		if not a.playing:
			a.stream = stream(n)
			a.volume_db = db
			a.pitch_scale = randf_range(1 - vary, 1 + vary)
			a.play()
			return

static func burst(at: Vector3, dir: Vector3, n: int, col: Color, speed := 5.0, size := 1.0, life := .6) -> void:
	for i in n:
		var s := me.sp[me.next]
		if s.t <= 0: me.live += 1
		s.p = at
		s.v = (dir + Vector3(randf_range(-1, 1), randf_range(-.6, 1), randf_range(-1, 1)) * .8) * speed * randf_range(.4, 1.0)
		s.t = life * randf_range(.6, 1.4)
		s.s = size * randf_range(.5, 1.3)
		s.r = Vector3(randf(), randf(), randf()).normalized()
		s.a = randf() * 6
		me.shards.multimesh.set_instance_color(me.next, col)
		me.next = (me.next + 1) % N

static func light(at: Vector3, col: Color, e: float, r := 9.0) -> void:
	me.flash.global_position = at
	me.flash.light_color = col
	me.flash.light_energy = e
	me.flash.omni_range = r

static func tracer(a: Vector3, b: Vector3, mine: bool) -> void:
	var d := a.distance_to(b)
	if d < .5: return
	for i in me.tr.size():
		var t := me.tr[i]
		if t.visible: continue
		t.visible = true
		me.tr_t[i] = .06
		t.look_at_from_position(a.lerp(b, .5), b, Vector3.UP if absf((b - a).normalized().y) < .98 else Vector3.RIGHT)
		t.scale = Vector3(.45, .45, d) if mine else Vector3(1.4, 1.4, d)
		(t.get_child(0) as MeshInstance3D).set_surface_override_material(0, me.blue if mine else Mats.get_mat("glow_lens"))
		return

func _process(d: float) -> void:
	if flash.light_energy > 0: flash.light_energy = maxf(0, flash.light_energy * exp(-16 * d) - .1 * d)
	flash.visible = flash.light_energy > 0
	for i in tr.size():
		if tr[i].visible:
			tr_t[i] -= d
			if tr_t[i] <= 0: tr[i].visible = false
	if live == 0: return
	for i in N:
		var s := sp[i]
		if s.t <= 0: continue
		s.t -= d
		s.v.y -= 13 * d
		s.p += s.v * d
		s.a += 9 * d
		if s.p.y < .03:
			s.p.y = .03
			s.v = Vector3(s.v.x * .5, absf(s.v.y) * .3, s.v.z * .5)
		if s.t <= 0: live -= 1
		var k := s.s * clampf(s.t * 6, 0, 1)
		shards.multimesh.set_instance_transform(i, Transform3D(Basis(s.r, s.a).scaled(Vector3.ONE * k), s.p))

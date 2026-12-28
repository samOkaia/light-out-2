class_name LampFx extends Node3D
## Everything that flies around a street lamp: light being drunk, sparks, drops, smoke, glass. One for the whole street, made with
## the first lamp so nothing has to be prepared in the middle of a fight. Sleeps when nothing is in the air.
enum {SPARK, DROP, SMOKE, GLASS}
const N := 200
const STRANDS := 110
static var one: LampFx
var bits := MultiMeshInstance3D.new(); var strands := MultiMeshInstance3D.new(); var bm: ShaderMaterial; var sm: ShaderMaterial
var clock := 0.0; var until := 0.0; var next := 0; var s_clock := 0.0; var s_until := -1.0; var drain := AudioStreamPlayer3D.new()

static func at(home: Node) -> LampFx:
	if not is_instance_valid(one) or one.is_queued_for_deletion():
		one = LampFx.new(); one.top_level = true; home.add_child(one)
	return one

func _init() -> void:
	name = "LampFx"; physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var qm := QuadMesh.new(); qm.size = Vector2(2, 2)
	bm = _mat(preload("res://shaders/lamp_bits.gdshader")); bm.set_shader_parameter("paint", Mats.PAINT); _multi(bits, qm, N, false, bm)
	for i in N: bits.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.ZERO, Vector3(0, 0, .01), Vector3(-99, 0, 0)), Vector3.ZERO))
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var seg := 12
	for i in seg + 1:
		for x in [-1, 1]: st.set_uv(Vector2(x, float(i) / seg)); st.add_vertex(Vector3(x, i, 0))
	for i in seg:
		for j in [0, 1, 2, 2, 1, 3]: st.add_index(i * 2 + j)
	sm = _mat(preload("res://shaders/lamp_strand.gdshader")); _multi(strands, st.commit(), STRANDS, true, sm)
	var r := RandomNumberGenerator.new(); r.seed = 11
	for i in STRANDS: strands.multimesh.set_instance_transform(i, Transform3D.IDENTITY); strands.multimesh.set_instance_custom_data(i, Color(r.randf(), r.randf(), r.randf(), r.randf()))
	drain.max_distance = 40; drain.unit_size = 7; add_child(drain); set_process(false)

func _mat(s: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = s; return m

func _multi(g: MultiMeshInstance3D, mesh: Mesh, n: int, custom: bool, m: Material) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = custom; mm.mesh = mesh; mm.instance_count = n
	g.multimesh = mm; g.material_override = m; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.custom_aabb = AABB(Vector3(-60, -60, -120), Vector3(120, 120, 180)); g.visible = false; add_child(g)

func throw(kind: int, p: Vector3, dir: Vector3, n: int, speed: float, wild: float, size: float, life: float, low: float) -> void:
	for i in n:
		var v := (dir + Vector3(randfn(0, .6), randfn(0, .6), randfn(0, .6)) * wild) * speed * randf_range(.35, 1.0); var l := life * randf_range(.55, 1.2)
		bits.multimesh.set_instance_transform(next, Transform3D(Basis(v, Vector3(size * randf_range(.6, 1.4), kind, l), Vector3(clock, randf(), low)), p + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * .05))
		next = (next + 1) % N; until = maxf(until, clock + l)
	bits.visible = true; bm.set_shader_parameter("clock", clock); set_process(true)

func pull(src: Vector3, palm: Vector3, back: Vector3, pool: Vector3, eat: float, wide: float) -> void:
	if not strands.visible: s_clock = 0.0
	strands.visible = true; s_until = 1e6; set_process(true)
	for q: Array in [["src", src], ["palm", palm], ["back", back], ["pool", pool], ["eat", eat], ["wide", wide], ["stop", 1e6], ["fade", 1.0]]: sm.set_shader_parameter(q[0], q[1])

## No new light; what is on its way still arrives.
func end_pull() -> void:
	if not strands.visible or s_until < 1e5: return
	s_until = s_clock + .30; sm.set_shader_parameter("stop", s_clock)

func sing(p: Vector3) -> void: drain.stream = Fx.stream("lamp_drain"); drain.global_position = p; drain.volume_db = -3; drain.play()

func _process(d: float) -> void:
	clock += d; s_clock += d
	if bits.visible: bm.set_shader_parameter("clock", clock); bits.visible = clock < until
	if strands.visible: sm.set_shader_parameter("clock", s_clock); sm.set_shader_parameter("fade", clampf((s_until - s_clock) / .25, 0, 1)); strands.visible = s_clock < s_until
	if not bits.visible and not strands.visible: set_process(false)        # the clock only stands still: old sparks must not fly again

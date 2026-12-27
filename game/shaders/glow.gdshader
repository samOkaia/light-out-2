shader_type spatial;
render_mode unshaded;
uniform vec3 color : source_color = vec3(1.0, 0.75, 0.4);
uniform float power = 2.0;
uniform float core = 0.45;
instance uniform float on : instance_index(1) = 1.0;
void fragment() {
	float f = smoothstep(0.25, 0.35, dot(NORMAL, VIEW));
	ALBEDO = mix(vec3(0.03, 0.04, 0.07), mix(color, vec3(1.0), f * core) * power, clamp(on, 0.0, 1.0));
}

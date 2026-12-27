shader_type spatial;
render_mode unshaded;
uniform vec3 color : source_color = vec3(1.0, 0.75, 0.4);
uniform float power = 2.0;
uniform float core = 0.45;
instance uniform float on : instance_index(1) = 1.0;
varying vec3 wp;
uniform float room = 0.0; // windows: brighter near a lamp inside, dim and uneven at the edges
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 q = vec2(wp.x + wp.z, wp.y); float r = 0.62 + 0.30 * sin(q.x * 1.9 + 0.7) * sin(q.y * 1.3 + q.x * 0.4) + 0.16 * sin(q.x * 5.1 + q.y * 2.2); float k = mix(1.0, clamp(r, 0.18, 1.1), room);
	float f = smoothstep(0.25, 0.35, dot(NORMAL, VIEW));
	ALBEDO = mix(vec3(0.03, 0.04, 0.07), mix(color, vec3(1.0), f * core) * power * k, clamp(on, 0.0, 1.0));
}

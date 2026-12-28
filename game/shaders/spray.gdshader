shader_type spatial;
render_mode skip_vertex_transform, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
#include "tone.gdshaderinc"
// The sheet of blood in the air, for a quarter of a second: a drawn shape that turns to you, grows and tears open.
// Instance: origin = start, x axis = where it goes (length = how far). Custom: start time, seconds, size, cell.
uniform sampler2D shapes : filter_linear_mipmap, repeat_disable;
uniform float now = 0.0;
varying float age; varying vec2 st;
void vertex() {
	vec3 p = MODEL_MATRIX[3].xyz; vec3 v = MODEL_MATRIX[0].xyz; age = (now - INSTANCE_CUSTOM.x) / INSTANCE_CUSTOM.y; float on = step(0.0, age) * step(age, 1.0); float e = 1.0 - (1.0 - age) * (1.0 - age); float s = INSTANCE_CUSTOM.z * (0.45 + 0.75 * e) * on;
	vec3 x = normalize(v); vec3 eye = normalize(CAMERA_POSITION_WORLD - p); float side = length(cross(x, eye)); vec3 y = normalize(cross(eye, x) + vec3(0.0, 1e-4, 0.0)); vec3 ax = normalize(mix(cross(y, eye), x, 0.35));
	vec3 w = p + v * e * 0.45 - vec3(0.0, 1.6 * age * age * INSTANCE_CUSTOM.y, 0.0) + (ax * (VERTEX.x + 0.42) * mix(0.55, 1.15, side) + y * VERTEX.y * 0.95) * s;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz; NORMAL = vec3(0.0, 0.0, 1.0); st = (vec2(UV.x, UV.y) * 0.97 + 0.015 + vec2(INSTANCE_CUSTOM.w, 3.0)) * 0.25;
}
void fragment() {
	vec3 a = texture(shapes, st).rgb; float cut = mix(0.42, 0.80, age * age) + (a.b - 0.5) * 0.25 * age; float w = max(fwidth(a.r), 0.02); float in_ = smoothstep(cut - w, cut + w, a.r); if (in_ < 0.01) discard;
	float thick = smoothstep(cut, cut + 0.35, a.r) * a.g; vec3 c = mix(vec3(0.17, 0.004, 0.003), vec3(0.040, 0.001, 0.0015), smoothstep(0.1, 0.75, thick));
	NORMAL = normalize(vec3(a.g - texture(shapes, st + vec2(0.004, 0.0)).g, texture(shapes, st + vec2(0.0, 0.004)).g - a.g, 0.45)); ALBEDO = c; ALPHA = in_ * (1.0 - smoothstep(0.75, 1.0, age)); EMISSION = c * 0.25; SPECULAR = 0.0; ROUGHNESS = 0.2;
}
void light() { float d = (0.35 + 0.65 * abs(dot(NORMAL, LIGHT))) * min(ATTENUATION, 1.6); DIFFUSE_LIGHT += LIGHT_COLOR * (painted(d, 0.5, 0.15) * 0.30); vec3 h = normalize(LIGHT + VIEW); SPECULAR_LIGHT += LIGHT_COLOR * (0.03 * pow(max(dot(NORMAL, h), 0.0), 50.0) * min(ATTENUATION, 1.6)); }

shader_type spatial;
render_mode skip_vertex_transform, cull_back, shadows_disabled;
#include "tone.gdshaderinc"
// Drops and lumps on real arcs, worked out here: the game only says where, how fast and until when. Costs the processor nothing in flight.
// Instance: origin = start, x axis = speed, y axis = (gravity, turn, seconds it stays lying). Custom: start time, flight time, size, stretch.
uniform float now = 0.0;
uniform float lump = 0.0;
varying vec3 col;
void vertex() {
	vec3 p = MODEL_MATRIX[3].xyz; vec3 v = MODEL_MATRIX[0].xyz; vec3 k = MODEL_MATRIX[1].xyz; float t = now - INSTANCE_CUSTOM.x; float life = INSTANCE_CUSTOM.y;
	float on = step(0.0, t) * step(t, life + k.z); float f = min(t, life); vec3 g = vec3(0.0, -k.x, 0.0); vec3 s = v + g * f; vec3 at = p + v * f + 0.5 * g * f * f; float sp = length(s); vec3 z = s / max(sp, 0.01);
	vec3 x = normalize(cross(z, abs(z.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0))); vec3 y = cross(x, z); float size = INSTANCE_CUSTOM.z * on * smoothstep(0.0, 0.03, t + 0.01);
	vec3 q = VERTEX; vec3 n = NORMAL;
	if (lump > 0.5) { float a = k.y * f; float ca = cos(a), sa = sin(a); q = vec3(q.x, q.y * ca - q.z * sa, q.y * sa + q.z * ca); n = vec3(n.x, n.y * ca - n.z * sa, n.y * sa + n.z * ca); x = vec3(1.0, 0.0, 0.0); y = vec3(0.0, 1.0, 0.0); z = vec3(0.0, 0.0, 1.0); size *= 1.0 - smoothstep(life + k.z - 0.8, life + k.z, t); }
	else { float l = 1.0 + sp * INSTANCE_CUSTOM.w; float w = inversesqrt(l) * mix(1.0, 0.30, smoothstep(-0.1, 0.5, -q.z)); q = vec3(q.xy * w, q.z * l); }
	vec3 w = at + (x * q.x + y * q.y + z * q.z) * size; vec3 wn = normalize(x * n.x + y * n.y + z * n.z); VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz; NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz); col = COLOR.rgb;
}
void fragment() {
	float rim = 1.0 - max(dot(NORMAL, VIEW), 0.0); vec3 c = mix(vec3(0.042, 0.001, 0.0015), vec3(0.17, 0.004, 0.003), rim * rim); if (lump > 0.5) c = mix(vec3(0.07, 0.002, 0.003), vec3(0.26, 0.10, 0.06), col.b * 0.6) * mix(0.35, 1.0, col.r);
	ALBEDO = c; ROUGHNESS = 0.2; SPECULAR = 0.0; EMISSION = c * 0.25;
}
void light() { float d = dot(NORMAL, LIGHT) * min(ATTENUATION, 1.6); if (d > 0.002) { DIFFUSE_LIGHT += LIGHT_COLOR * (painted(d, 0.5, 0.15) * 0.764); vec3 h = normalize(LIGHT + VIEW); float nh = max(dot(NORMAL, h), 0.0); SPECULAR_LIGHT += LIGHT_COLOR * (0.10 * pow(nh, 60.0) * d); } }

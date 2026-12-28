shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, world_vertex_coords;
// Light being pulled out of a lamp: each instance is one filament that runs along its own path, from the bulb (or from the lit street) into
// the palm and on along the wrist. Everything follows from the clock, so it looks the same at every frame rate.
uniform vec3 src; uniform vec3 palm; uniform vec3 back = vec3(0.0, 0.0, 1.0); uniform vec3 pool; uniform float clock = 0.0; uniform float stop = 1e6; uniform float eat = 0.0; uniform float wide = 3.0; uniform float fade = 1.0;
varying float vu; varying float side; varying float vs; varying float glow;
vec3 rnd3(float n) { return fract(sin(vec3(n, n + 1.7, n + 3.1) * vec3(91.3, 47.7, 73.9)) * vec3(43758.5, 22578.1, 19642.3)); }
vec3 path(float s, vec3 r, vec3 q, float far) {
	vec3 d = normalize(q - 0.5 + vec3(0.0, 0.0001, 0.0)); vec3 a = src + d * 0.10; vec3 b = src + d * vec3(1.0, 0.55, 1.0) * (0.55 + 0.75 * r.x) + vec3(0.0, 0.12 * r.y, 0.0);
	vec3 g = pool + vec3(cos(r.x * 6.283), 0.0, sin(r.x * 6.283)) * wide * (0.45 + 0.55 * r.y) + vec3(0.0, 0.05, 0.0);
	a = mix(a, g, far); b = mix(b, mix(g, src, 0.30) * vec3(1.0, 0.55, 1.0) + (g - pool) * vec3(0.55, 0.0, 0.55) + d * 0.3, far);
	vec3 u = normalize(cross(back, vec3(0.31, 0.91, 0.27))); vec3 v = cross(back, u); float w = r.z * 6.283; vec3 c = palm - back * 0.20 + (u * cos(w) + v * sin(w)) * 0.24;
	float t = clamp(s / 0.72, 0.0, 1.0); float i = 1.0 - t; vec3 p = a * i * i * i + b * 3.0 * i * i * t + c * 3.0 * i * t * t + palm * t * t * t;
	p += d.yzx * sin(s * 19.0 + r.y * 6.0) * mix(0.028, 0.16, far) * sin(t * 3.1416);
	float o = max(0.0, s - 0.72); float h = w + o * 26.0; return p + back * o * 1.9 + (u * cos(h) + v * sin(h)) * 0.062 * smoothstep(0.0, 0.12, o);
}
void vertex() {
	vec4 k = INSTANCE_CUSTOM; float far = step(0.84, k.w); float ember = step(k.y, 0.36) * (1.0 - far); float rate = mix(mix(2.0, 3.0, k.z), 1.9, far); float ph = clock * rate - k.x * 1.15; float n = floor(ph); float s = fract(ph) * 1.55;
	float born = (n + k.x * 1.15) / rate; vec3 r = rnd3(n * 7.13 + k.y * 61.0 + k.x * 13.0); vec3 q = rnd3(n * 3.77 + k.z * 37.0 + 5.0);
	float len = mix(mix(0.30, 0.52, r.z), 0.045, ember); float u = UV.y; float at = max(s - (1.0 - u) * len, 0.0); vu = u; side = UV.x; vs = at;
	float lives = step(0.0, ph) * step(born, stop); glow = lives * (1.0 - smoothstep(0.88, 1.02, at)) * smoothstep(0.0, 0.25, eat - k.z * 0.35);
	vec3 p = path(at, r, q, far); vec3 t = normalize(path(at + 0.012, r, q, far) - p + vec3(1e-5)); vec3 e = CAMERA_POSITION_WORLD - p; float dist = length(e); vec3 x = normalize(cross(t, e));
	float w = mix(mix(0.0080, 0.0210, r.y), 0.0150, ember); w = mix(w, 0.0045, far); w = max(w, dist * 0.0015) * mix(sin(3.1416 * pow(u, 1.8)), 1.0 - abs(u * 2.0 - 1.0), ember);
	w *= smoothstep(0.0, 0.04, at) * step(0.001, glow); VERTEX = lives > 0.0 ? p + x * UV.x * w : vec3(0.0, -50.0, 0.0);
}
void fragment() {
	float c = 1.0 - abs(side); vec3 am = mix(vec3(1.5, 0.42, 0.06), vec3(2.2, 1.35, 0.55), smoothstep(0.45, 0.75, c)); vec3 bl = mix(vec3(0.05, 0.13, 1.5), vec3(0.55, 0.85, 2.4), smoothstep(0.55, 0.85, c));
	ALBEDO = mix(am, bl, smoothstep(0.52, 0.74, vs)) * glow * smoothstep(0.0, 0.25, c) * smoothstep(0.0, 0.5, vu) * fade;
}

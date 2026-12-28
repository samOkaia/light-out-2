shader_type spatial;
render_mode unshaded;
uniform vec3 color : source_color = vec3(1.0, 0.75, 0.4);
uniform float power = 2.0;
uniform float core = 0.45;
instance uniform float on : instance_index(1) = 1.0;
varying vec3 wp;
uniform float room = 0.0; // windows: brighter near a lamp inside, dim and uneven at the edges
uniform float shelves = 0.0; // shop windows: a back wall with shelves and goods, drawn with plain sums
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
vec3 shop(vec2 q, vec2 view) {
	q += view * 0.9; float row = floor(q.y / 0.46); float y = fract(q.y / 0.46) * 0.46; float bay = fract(q.x / 1.7) * 1.7;
	float c = floor(q.x / 0.115); float x = (fract(q.x / 0.115) - 0.5) * 0.115; float h = hash(vec2(c, row)); float tall = 0.10 + 0.20 * h; float has = step(0.22, hash(vec2(c, row + 9.0)));
	float w = mix(0.045, 0.016, smoothstep(tall * 0.55, tall * 0.75, y) * step(0.45, h)); float aa = fwidth(q.y) + 0.002;
	float item = has * (1.0 - smoothstep(w - aa, w + aa, abs(x))) * (1.0 - smoothstep(tall - aa, tall + aa, y)); float hue = hash(vec2(c + 3.0, row));
	vec3 v = vec3(0.62, 0.50, 0.42) * (0.55 + 0.6 * smoothstep(-0.2, 0.46, y));
	v = mix(v, mix(vec3(0.42, 0.16, 0.08), mix(vec3(0.12, 0.17, 0.12), vec3(0.75, 0.62, 0.42), step(0.66, hue)), step(0.33, hue)) * (0.65 + 0.5 * smoothstep(0.03, -0.03, x)), item * 0.92);
	float board = max(1.0 - smoothstep(0.024, 0.024 + aa, 0.46 - y), 1.0 - smoothstep(0.03, 0.03 + aa, bay)); return mix(v, vec3(0.10, 0.055, 0.03), board);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 q = vec2(wp.x + wp.z, wp.y); float r = 0.62 + 0.30 * sin(q.x * 1.9 + 0.7) * sin(q.y * 1.3 + q.x * 0.4) + 0.16 * sin(q.x * 5.1 + q.y * 2.2); float k = mix(1.0, clamp(r, 0.18, 1.1), room);
	float f = smoothstep(0.25, 0.35, dot(NORMAL, VIEW));
	vec3 what = vec3(1.0); if (shelves > 0.5) { vec3 v = (INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz; what = shop(q, vec2(v.x + v.z, v.y) / max(abs(v.x), 0.35) * 0.5) * 1.5; }
	ALBEDO = what * mix(vec3(0.03, 0.04, 0.07), mix(color, vec3(1.0), f * core) * power * k, clamp(on, 0.0, 1.0));
}

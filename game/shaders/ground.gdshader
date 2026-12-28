shader_type spatial;
#include "tone.gdshaderinc"
// Wet stone. Water fills the joints and low spots first, so puddles have real shores; the street is mirrored in it.
uniform sampler2D tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paint : filter_linear_mipmap, repeat_enable;
uniform sampler2D mirror : source_color, filter_linear, repeat_disable;
uniform vec3 tint : source_color = vec3(0.45, 0.47, 0.52);
uniform float tile = 2.0;
uniform float water = 0.5;
varying vec3 wp; varying float rough; varying float brush; varying float pool; varying float soft;
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
vec2 drops(vec2 p, float t) { // rings where rain lands
	vec2 o = vec2(0.0);
	for (int i = 0; i < 2; i++) {
		vec2 q = p * (i == 0 ? 2.6 : 3.7) + float(i) * 7.7; vec2 c = floor(q); float h = hash(c + float(i)); float k = fract(t * 1.15 + h); float cyc = floor(t * 1.15 + h);
		vec2 ctr = vec2(hash(c + cyc), hash(c + cyc + 5.3)) * 0.5 + 0.25; vec2 v = q - c - ctr; float r = length(v); float w = (r - k * 0.45) * 42.0;
		o += v / max(r, 0.01) * sin(w) * exp(-w * w * 0.10) * (1.0 - k) * (1.0 - k);
	}
	return o;
}
void fragment() {
	vec2 uv = wp.xz / tile; vec4 a = texture(tex_a, uv); vec4 n = texture(tex_n, uv);
	vec3 big = texture(paint, wp.xz * 0.043).rgb; vec3 br = texture(paint, wp.zx * 0.37).rgb; float dist = -VERTEX.z; soft = clamp(0.10 + dist * 0.012, 0.10, 0.45);
	float level = (big.r - 1.0 + water) * 1.9 + (br.r - 0.5) * 0.25; float depth = level - n.a;
	pool = smoothstep(-0.03, 0.05, depth); float damp = smoothstep(-0.45, 0.02, depth);
	vec3 c = a.rgb * tint * 1.35 * mix(0.8, 1.15, big.g); c *= (1.0 - a.a * 0.85) * mix(0.40, 1.0, smoothstep(0.05, 0.55, n.a)); c *= mix(0.80, 0.40, damp);
	c = mix(c, c * 0.45 + vec3(0.004, 0.007, 0.012), pool);
	float far = clamp(-VERTEX.z / 30.0, 0.0, 1.0);
	vec2 ring = vec2(0.0); if (dist < 16.0 && pool > 0.01) { ring = drops(wp.xz, TIME) * (1.0 - smoothstep(6.0, 16.0, dist)); }
	vec2 s = (n.rg - 0.5) * 4.0 * (1.0 - pool) + ring * 0.16 * pool;
	vec3 N = normalize(vec3(s.x, 1.0, -s.y)); vec3 nv = normalize((VIEW_MATRIX * vec4(N, 0.0)).xyz); NORMAL = nv;
	vec2 off = vec2(N.x, N.z) * mix(vec2(0.10, 0.22), vec2(0.06, 0.12), pool) * mix(1.0, 0.35, far);
	vec2 mu = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + off;
	vec3 r = texture(mirror, mu).rgb; if (pool < 0.99) { r = r * 0.55 + texture(mirror, mu + vec2(0.003, 0.021)).rgb * 0.45; }
	float fr = 0.06 + 0.94 * pow5(1.0 - max(dot(nv, VIEW), 0.0));
	rough = mix(mix(n.b, 0.34, damp), 0.12, pool); brush = br.g * 0.6 + br.b * 0.4;
	ALBEDO = c; ROUGHNESS = rough; SPECULAR = 0.0;
	EMISSION = r * mix(fr * mix(0.15, 0.55, damp) * (0.4 + 0.6 * n.a), min(fr * 1.25 + 0.16, 1.0), pool);
}
void light() {
	float d = dot(NORMAL, LIGHT) * min(ATTENUATION, 1.6);
	if (d > 0.002) {
		DIFFUSE_LIGHT += LIGHT_COLOR * (mix(painted(d, brush, soft), d, pool) * 0.764);
		vec3 h = normalize(LIGHT + VIEW); float nh = max(dot(NORMAL, h), 0.0); float a2 = rough * rough; a2 *= a2; float q = nh * nh * (a2 - 1.0) + 1.0;
		SPECULAR_LIGHT += LIGHT_COLOR * ((0.03 + 0.97 * pow5(1.0 - max(dot(VIEW, h), 0.0))) * min(a2 * 0.191 / (q * q), 7.0) * d);
	}
}

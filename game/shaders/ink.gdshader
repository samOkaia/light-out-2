shader_type spatial;
render_mode cull_back;
// Flat paint, hard steps of light. Patterns are computed with exact edges, so they stay sharp near and far.
uniform vec3 base : source_color = vec3(0.3);
uniform vec3 base2 : source_color = vec3(0.2);
uniform float wear = 0.35;
uniform float gloss = 0.2;
uniform float lift = 0.0; // readable in the dark: work clothes catch every bit of light
uniform int pattern = 0; // 1 brick 2 cobble 3 boards 4 slabs 5 shutter ribs
uniform sampler2D paint : filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform float flash : instance_index(0) = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
// returns x: line amount, y: cell id
vec2 grid(vec2 uv, vec2 size, float shift, float w) {
	float row = floor(uv.y / size.y);
	uv.x += row * shift * size.x;
	vec2 c = uv / size;
	vec2 fw = fwidth(uv);
	vec2 d = (0.5 - abs(fract(c) - 0.5)) * size;
	vec2 aw = max(fw, vec2(0.0004));
	vec2 l = 1.0 - smoothstep(vec2(w) - aw * 0.5, vec2(w) + aw * 0.5, d);
	l *= clamp(vec2(w * 5.0) / aw, 0.0, 1.0);
	return vec2(max(l.x, l.y), hash(floor(c)));
}
void fragment() {
	vec3 t = texture(paint, UV * 0.23).rgb;
	vec3 t2 = texture(paint, UV.yx * 0.9 + 0.37).rgb;
	float w = smoothstep(0.52, 0.56, t.r) * 0.6 + smoothstep(0.55, 0.60, t2.g) * 0.4;
	vec3 c = mix(base, base2, w * wear);
	vec2 g = vec2(0.0);
	if (pattern == 1) g = grid(UV, vec2(0.24, 0.08), 0.5, 0.005);
	else if (pattern == 2) g = grid(UV, vec2(0.20, 0.13), 0.5, 0.010);
	else if (pattern == 3) g = grid(UV.yx, vec2(2.4, 0.14), 0.37, 0.004);
	else if (pattern == 4) g = grid(UV, vec2(0.9, 0.6), 0.5, 0.007);
	else if (pattern == 5) g = grid(UV, vec2(60.0, 0.09), 0.0, 0.012);
	if (pattern > 0) {
		float id = floor(g.y * 4.0) / 3.0;
		c *= mix(1.0, mix(0.72, 1.18, id), pattern == 5 ? 0.0 : 0.75);
		c = mix(c, base2 * 0.35, g.x);
	}
	ALBEDO = c;
	ROUGHNESS = clamp(1.0 - gloss - (t2.b - 0.5) * 0.15, 0.05, 1.0);
	SPECULAR = 0.4;
	EMISSION = c * lift * 0.55 + vec3(flash) * vec3(1.0, 0.9, 0.75);
}
float bands(float x) {
	float a = fwidth(x) * 0.7 + 0.002;
	return 0.30 * smoothstep(0.03 - a, 0.03 + a, x) + 0.32 * smoothstep(0.16 - a, 0.16 + a, x) + 0.38 * smoothstep(0.42 - a, 0.42 + a, x);
}
void light() {
	float d = max(dot(NORMAL, LIGHT), 0.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * bands(d * min(ATTENUATION, 1.4)) / PI * 2.2;
	vec3 h = normalize(LIGHT + VIEW);
	float s = pow(max(dot(NORMAL, h), 0.0), mix(12.0, 240.0, 1.0 - ROUGHNESS));
	float a = fwidth(s) * 0.7 + 0.01;
	SPECULAR_LIGHT += LIGHT_COLOR * smoothstep(0.5 - a, 0.5 + a, s) * min(ATTENUATION, 1.0) * (1.0 - ROUGHNESS) * 0.9 * step(0.001, d);
}

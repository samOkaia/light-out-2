shader_type spatial;
// Wet ground: cobbles or slabs, puddles that mirror the street (mirror picture drawn by mirror.gd).
uniform vec3 base : source_color = vec3(0.10, 0.12, 0.19);
uniform vec3 base2 : source_color = vec3(0.05, 0.065, 0.12);
uniform vec2 stone = vec2(0.24, 0.15);
uniform float puddle = 0.52;
uniform sampler2D paint : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mirror : source_color, filter_linear, repeat_disable;
varying vec3 wp;
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 uv = wp.xz;
	float row = floor(uv.y / stone.y);
	vec2 q = vec2(uv.x + row * 0.5 * stone.x, uv.y);
	vec2 cell = floor(q / stone);
	vec2 d = (0.5 - abs(fract(q / stone) - 0.5)) * stone;
	vec2 aw = max(fwidth(uv), vec2(0.0005));
	vec2 l = (1.0 - smoothstep(vec2(0.009) - aw * 0.5, vec2(0.009) + aw * 0.5, d)) * clamp(vec2(0.05) / aw, 0.0, 1.0);
	float line = max(l.x, l.y);
	vec3 t = texture(paint, uv * 0.045).rgb;
	vec3 t2 = texture(paint, uv * 0.4).rgb;
	float pf = t.r + (t2.r - 0.5) * 0.12;
	float pa = fwidth(pf) + 0.004;
	float wet = smoothstep(puddle - pa, puddle + pa, pf);
	float id = floor(hash(cell) * 4.0) / 3.0;
	vec3 c = mix(base, base2, 0.25 + 0.5 * id);
	c = mix(c, base2 * 0.35, line * (1.0 - wet * 0.75));
	float edge = 1.0 - smoothstep(0.0, 0.012 + pa, abs(pf - puddle));
	c *= mix(1.0, 0.42, wet);
	c *= 1.0 - edge * 0.45;
	// mirror
	float rip = sin(uv.x * 23.0 + TIME * 1.7) * sin(uv.y * 19.0 - TIME * 1.3);
	vec2 off = vec2(rip * 0.0012, rip * 0.004) * wet + (hash(cell) - 0.5) * vec2(0.006, 0.05) * (1.0 - wet);
	vec3 r = texture(mirror, vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + off).rgb;
	float fr = mix(0.25, 1.0, pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0));
	ALBEDO = c;
	ROUGHNESS = mix(0.55, 0.12, wet);
	EMISSION = r * fr * mix(0.34 * (1.0 - line), 0.85, wet);
}
float bands(float x) {
	float a = fwidth(x) * 0.7 + 0.002;
	return 0.30 * smoothstep(0.03 - a, 0.03 + a, x) + 0.32 * smoothstep(0.16 - a, 0.16 + a, x) + 0.38 * smoothstep(0.42 - a, 0.42 + a, x);
}
void light() {
	float d = max(dot(NORMAL, LIGHT), 0.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * bands(d * min(ATTENUATION, 1.4)) / PI * 2.2;
}

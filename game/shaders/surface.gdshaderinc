// One surface, used twice: ink.gdshader (things, people) and wall.gdshader (the houses, with WALL defined: damp, soot, streaks).
#include "tone.gdshaderinc"
uniform sampler2D tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paint : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.6);
uniform float tile = 2.4;        // metres per picture
uniform float slope = 1.0;       // how deep the relief reads
uniform float gloss = 0.0;       // added shine
uniform float wet = 0.5;         // rain on it
uniform float grime = 0.6;       // dirt rising from the ground
uniform float inking = 0.8;
uniform float metal = 0.0;
uniform float lift = 0.0;        // work clothes that catch every bit of light
#ifndef WALL
uniform float masked = 0.0;      // 1 = only lift where the relief picture's alpha says so
instance uniform float flash : instance_index(0) = 0.0;
#ifdef MAN
// a man of flesh: which parts are off (bits), and four bloody places, both measured on his body at rest (CUSTOM0: place, part)
instance uniform float gone : instance_index(3) = 0.0;
instance uniform vec4 wound0 : instance_index(4) = vec4(0.0);
instance uniform vec4 wound1 : instance_index(5) = vec4(0.0);
instance uniform vec4 wound2 : instance_index(6) = vec4(0.0);
instance uniform vec4 wound3 : instance_index(7) = vec4(0.0);
varying vec3 p0; varying float blood;
float stained(vec4 w, vec3 p) { vec3 v = p - w.xyz; v.y *= v.y < 0.0 ? 0.55 : 1.15; return w.w > 0.0 ? max(0.0, 1.0 - length(v) / w.w) : 0.0; }   // runs down further than up
#else
instance uniform float blood : instance_index(2) = 0.0;     // Gore.wet: on the limbs and the gun
#endif
#endif
varying vec3 wp; varying vec3 wn;
varying float rough; varying float brush; varying vec3 spec0; varying float ao; varying float soft;
void vertex() {
#ifdef MAN
	p0 = CUSTOM0.xyz; if ((uint(gone + 0.5) >> uint(CUSTOM0.w + 0.5) & 1u) == 1u) VERTEX = vec3(0.0);
	blood = max(max(stained(wound0, p0), stained(wound1, p0)), max(stained(wound2, p0), stained(wound3, p0)));
#endif
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec2 uv = vec2(UV.x, -UV.y) / tile;
	vec4 a = texture(tex_a, uv); vec4 n = texture(tex_n, uv);
	ao = COLOR.r; float up = clamp(wn.y, 0.0, 1.0); float line = a.a * inking; float far = -VERTEX.z;
	vec3 c = a.rgb * tint * 1.55;
#ifdef WALL
	// One read of the paint picture, stretched downward: water runs. The large patches are plain sums.
	vec3 br = texture(paint, UV * vec2(0.30, 0.045)).rgb;
	float m = sin(UV.x * 0.61 + 1.3 * sin(UV.y * 0.43)) * sin(UV.y * 0.52 + UV.x * 0.17); float run = smoothstep(0.42, 0.78, br.r);
	float h = wp.y - 0.14; float edge = 0.25 + br.r * 0.85 + 0.28 * sin(UV.x * 0.9 + 2.0 * sin(UV.x * 0.37));
	float damp = (1.0 - smoothstep(edge - 0.22, edge + 0.04, h)) * (1.0 - up); float tide = smoothstep(edge - 0.04, edge + 0.02, h) * (1.0 - smoothstep(edge + 0.02, edge + 0.22, h)) * (1.0 - up);
	c *= 0.98 + 0.17 * m; c *= mix(vec3(1.0), vec3(0.50, 0.53, 0.50), damp * grime); c += c * tide * 0.35 * grime * br.b;
	float soot = clamp((1.0 - COLOR.g) * (0.35 + 1.1 * run) + run * 0.22 * grime, 0.0, 1.0) * (1.0 - up); c *= mix(vec3(1.0), vec3(0.30, 0.31, 0.35), soot);
	c *= 1.0 - wet * 0.26; rough = n.b - gloss - wet * 0.14 - damp * 0.34 - soot * 0.12 - up * wet * 0.25;
#else
	vec3 br = texture(paint, UV * 0.11).rgb;
	c *= mix(0.80, 1.16, br.r); float low = (1.0 - smoothstep(0.0, 1.5, wp.y + (br.r - 0.5) * 1.6)) * (1.0 - up);
	c = mix(c, vec3(0.045, 0.045, 0.05), low * grime * 0.45); c *= mix(1.0, 0.62, wet * mix(0.55, 1.0, br.g));
	rough = n.b - gloss - wet * mix(0.10, 0.34, up) * mix(0.6, 1.0, br.g);
#endif
	c *= (1.0 - line * 0.88) * (0.505 + 0.495 * ao);
#ifndef WALL
	// Blood: hard-edged like ink, dark where thick, bright at the thin rim. Read only where there is some.
	vec3 glow = vec3(0.0);
	if (blood > 0.01) {
#ifdef MAN
		float q = texture(paint, vec2(p0.x + p0.z * 0.7, p0.y * 0.40) * 0.9).r * 0.70 + (1.0 - n.b) * 0.22 + a.a * 0.16; float x = blood * 1.5 + q * 1.35 - 1.22;
#else
		float q = texture(paint, UV * vec2(9.0, 5.0)).r * 0.66 + texture(paint, UV.yx * 23.0).r * 0.34; float x = blood * 0.42 + q - 0.95;
#endif
		float in_ = smoothstep(0.0, 0.035, x); float thick = smoothstep(0.02, 0.30, x);
		vec3 b = mix(vec3(0.135, 0.004, 0.003), vec3(0.046, 0.0012, 0.0016), thick); b = b * (0.55 + 0.45 * ao) * (0.45 + 1.6 * min(dot(c, vec3(0.333)) * 3.0, 0.8)) * (1.0 - line * 0.8); c = mix(c, b, in_ * 0.95); rough = mix(rough, 0.24 + n.b * 0.25, in_ * 0.8); glow = b * in_ * 0.35;
	}
#endif
	rough = clamp(rough + min(far * 0.006, 0.15), 0.10, 1.0);   // calmer highlights in the distance: no sparkle
	brush = br.g * 0.65 + br.b * 0.35; soft = clamp(0.10 + far * 0.012, 0.10, 0.45);
	NORMAL = cotangent(NORMAL, VERTEX, UV, (n.rg - 0.5) * 4.0 * slope);
	spec0 = mix(vec3(0.045), c * 1.6 + 0.10, metal);
	// night sky from above, street from below: relief stays readable where no lamp reaches
	float sky = 0.72 + 0.34 * dot(NORMAL, VIEW_MATRIX[1].xyz);
	ALBEDO = c * (1.0 - metal * 0.55); ROUGHNESS = rough; SPECULAR = 0.0; METALLIC = 0.0; AO = mix(0.25, 1.0, ao) * (1.0 - line * 0.5) * sky; AO_LIGHT_AFFECT = 0.0;
#ifdef WALL
	EMISSION = c * lift * 0.5;
#else
	EMISSION = c * lift * mix(1.0, n.a, masked) * 0.5 * (1.0 - min(blood, 1.0) * 0.7) + flash * vec3(1.0, 0.9, 0.75) + glow;
#endif
}
void light() {
	float d = dot(NORMAL, LIGHT) * min(ATTENUATION, 1.6);
	if (d > 0.002) {   // most lamps do not reach most pixels: skip all the rest
		d *= mix(0.55, 1.0, ao); DIFFUSE_LIGHT += LIGHT_COLOR * (painted(d, brush, soft) * 0.764);
		vec3 h = normalize(LIGHT + VIEW); float nh = max(dot(NORMAL, h), 0.0); float lh = max(dot(LIGHT, h), 0.05); float al = rough * rough; float a2 = al * al; float q = nh * nh * (a2 - 1.0) + 1.0;
		vec3 F = spec0 + (1.0 - spec0) * pow5(1.0 - lh);
		SPECULAR_LIGHT += LIGHT_COLOR * F * (min(a2 * 0.0796 / (q * q * mix(lh * lh, 1.0, 0.5 * al + 0.5)), 9.0) * d);
	}
}

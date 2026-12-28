shader_type spatial;
render_mode cull_back;
#include "tone.gdshaderinc"
uniform sampler2D tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paint : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(0.6);
uniform float tile = 2.4;        // metres per picture
uniform float slope = 1.0;       // how deep the relief reads
uniform float gloss = 0.0;       // added shine
uniform float wet = 0.5;         // rain on it
uniform float grime = 0.6;       // dirt rising from the ground
uniform float inking = 0.8;
uniform float metal = 0.0;
uniform float lift = 0.0;        // work clothes that catch every bit of light
uniform float masked = 0.0;      // 1 = only lift where the relief picture's alpha says so
instance uniform float flash : instance_index(0) = 0.0;
varying vec3 wp; varying vec3 wn;
varying float rough; varying float brush; varying vec3 spec0; varying float ao;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
void fragment() {
	vec2 uv = vec2(UV.x, -UV.y) / tile;
	vec4 a = texture(tex_a, uv); vec4 n = texture(tex_n, uv);
	vec3 big = texture(paint, UV * 0.11).rgb; vec3 br = texture(paint, uv.yx * 1.7 + 0.31).rgb;
	ao = COLOR.r;
	vec3 c = a.rgb * tint * 1.55 * mix(0.80, 1.16, big.r);
	float up = clamp(wn.y, 0.0, 1.0);
	float low = (1.0 - smoothstep(0.0, 1.5, wp.y + (big.r - 0.5) * 1.6)) * (1.0 - up);
	c = mix(c, vec3(0.045, 0.045, 0.05), low * grime * 0.45);
	c *= mix(1.0, 0.62, wet * mix(0.55, 1.0, big.g));
	float line = a.a * inking; c *= 1.0 - line * 0.88;
	c *= mix(1.0, 0.45 + 0.55 * ao, 0.9);
	vec2 s = (n.rg - 0.5) * 4.0 * slope;
	NORMAL = cotangent(NORMAL, VERTEX, UV, vec2(s.x, s.y));
	rough = clamp(n.b - gloss - wet * mix(0.10, 0.34, up) * mix(0.6, 1.0, big.g), 0.10, 1.0);
	brush = br.g * 0.65 + br.b * 0.35; spec0 = mix(vec3(0.045), c * 1.6 + 0.10, metal);
	ALBEDO = c * (1.0 - metal * 0.55); ROUGHNESS = rough; SPECULAR = 0.0; METALLIC = 0.0; AO = mix(0.25, 1.0, ao) * (1.0 - line * 0.5); AO_LIGHT_AFFECT = 0.0;
	EMISSION = c * lift * mix(1.0, n.a, masked) * 0.5 + flash * vec3(1.0, 0.9, 0.75);
}
void light() {
	float d = max(dot(NORMAL, LIGHT), 0.0); float at = min(ATTENUATION, 1.6) * mix(0.55, 1.0, ao);
	DIFFUSE_LIGHT += LIGHT_COLOR * painted(d * at, brush) / PI * 2.4;
	vec3 h = normalize(LIGHT + VIEW); float nh = max(dot(NORMAL, h), 0.0); float al = rough * rough; float q = nh * nh * (al * al - 1.0) + 1.0;
	float D = al * al / (PI * q * q); float vis = 0.25 / mix(max(dot(LIGHT, h), 0.05) * max(dot(LIGHT, h), 0.05), 1.0, 0.5 * al + 0.5);
	vec3 F = spec0 + (1.0 - spec0) * pow(1.0 - max(dot(VIEW, h), 0.0), 5.0);
	SPECULAR_LIGHT += LIGHT_COLOR * F * min(D * vis, 9.0) * d * at;
}

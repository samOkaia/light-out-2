shader_type spatial;
render_mode cull_disabled;
#include "tone.gdshaderinc"
// Torn ends, strands, lumps. Vertex colour: corner darkness, bone, fat, torn cloth. Wet, inked, painted.
uniform sampler2D fibre : filter_linear_mipmap, repeat_enable;
varying float brush; varying float ao; varying float rough;
void fragment() {
	vec3 f = texture(fibre, UV * 0.62).rgb; vec3 k = COLOR.gba; ao = COLOR.r; brush = f.r;
	vec3 c = mix(vec3(0.070, 0.002, 0.003), vec3(0.32, 0.016, 0.012), smoothstep(0.30, 0.72, f.r)); c = mix(c, vec3(0.42, 0.16, 0.11), f.b * 0.35);
	c = mix(c, mix(vec3(0.30, 0.035, 0.022), vec3(0.50, 0.24, 0.12), smoothstep(0.42, 0.75, f.g)), clamp(k.g, 0.0, 1.0) * 0.72);
	c = mix(c, mix(vec3(0.26, 0.022, 0.014), vec3(0.42, 0.31, 0.19), smoothstep(0.40, 0.58, f.g)), clamp(k.r, 0.0, 1.0));
	c = mix(c, mix(vec3(0.016, 0.014, 0.020), vec3(0.09, 0.004, 0.005), smoothstep(0.50, 0.70, f.r)), clamp(k.b * 1.2 - 0.1, 0.0, 1.0));
	float ink = max(smoothstep(0.62, 0.22, ao), smoothstep(0.40, 0.30, f.r) * 0.55 * (1.0 - k.r)); c *= 1.0 - ink * 0.90;
	rough = mix(0.20, 0.42, max(k.r * 0.6, k.b)) + f.g * 0.08; vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = cotangent(n, VERTEX, UV, vec2(f.g - texture(fibre, UV * 0.62 + vec2(0.006, 0.0)).g, f.g - texture(fibre, UV * 0.62 + vec2(0.0, 0.006)).g) * 5.0); NORMAL = normalize(mix(n, NORMAL, 0.6));
	ALBEDO = c; ROUGHNESS = rough; SPECULAR = 0.0; AO = mix(0.3, 1.0, ao); AO_LIGHT_AFFECT = 0.0; EMISSION = c * 0.22 * ao;
}
void light() {
	float d = dot(NORMAL, LIGHT) * min(ATTENUATION, 1.6);
	if (d > 0.002) {
		DIFFUSE_LIGHT += LIGHT_COLOR * (painted(d, brush, 0.12) * 0.764); vec3 h = normalize(LIGHT + VIEW); float nh = max(dot(NORMAL, h), 0.0); float a2 = rough * rough; a2 *= a2; float q = nh * nh * (a2 - 1.0) + 1.0;
		SPECULAR_LIGHT += LIGHT_COLOR * ((0.05 + 0.95 * pow5(1.0 - max(dot(VIEW, h), 0.0))) * min(a2 * 0.10 / (q * q), 3.0) * d * ao);
	}
}

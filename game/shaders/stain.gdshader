shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;
#include "tone.gdshaderinc"
// Blood on street and walls: one quad each, all in one call. Custom: cell, start time, seconds to grow, strength.
// Colour: r = how fast the rain takes it, g = 1 on the ground (mirrors the street), b = a pool that spreads.
uniform sampler2D shapes : filter_linear_mipmap, repeat_disable;
uniform sampler2D paint : filter_linear_mipmap, repeat_enable;
uniform sampler2D mirror : source_color, filter_linear, repeat_disable;
uniform float now = 0.0;
varying flat vec4 k; varying flat vec3 how; varying vec3 wp;
void vertex() {
	k = INSTANCE_CUSTOM; how = COLOR.rgb; if (now < k.y || k.w <= 0.0) VERTEX = vec3(0.0); wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 cell = vec2(mod(k.x, 4.0), floor(k.x * 0.25 + 0.01)); vec2 uv = (clamp(UV, 0.01, 0.99) + cell) * 0.25; vec3 a = texture(shapes, uv).rgb; float age = now - k.y;
	float g = clamp(age / max(k.z, 0.01), 0.0, 1.0); g = 1.0 - (1.0 - g) * (1.0 - g); float puddle = 0.0; float br = texture(paint, wp.zx * 0.9).g;
	if (how.g > 0.5) puddle = smoothstep(0.42, 0.60, texture(paint, wp.xz * 0.043).r + (br - 0.5) * 0.12);
	float wash = clamp(age * how.r * (1.0 + puddle * 1.5) / 60.0, 0.0, 1.0);                                   // the rain takes it back
	float cut = mix(mix(1.0, 0.46, g), mix(0.92, 0.50, g), how.b) + (a.b - 0.5) * 0.35 * wash; float w = max(fwidth(a.r) * 0.8, 0.015) + puddle * 0.10; float in_ = smoothstep(cut - w, cut + w, a.r);
	if (in_ < 0.01) discard;
	float thick = clamp(mix(a.g * 1.15, (a.r - cut) * 5.0, how.b), 0.0, 1.0) * (1.0 - wash * 0.6) * k.w; thick *= 0.75 + 0.5 * br;
	vec3 c = mix(vec3(0.088, 0.0028, 0.0026), mix(vec3(0.034, 0.0009, 0.0012), vec3(0.016, 0.0004, 0.0006), how.b), smoothstep(0.05, 0.42, thick)); c = mix(c, vec3(0.075, 0.006, 0.008), puddle * 0.6);
	vec3 a1 = texture(shapes, uv + vec2(0.005, 0.0)).rgb; vec3 a2_ = texture(shapes, uv + vec2(0.0, 0.005)).rgb; vec2 s = how.b > 0.5 ? vec2(a1.r - a.r, a2_.r - a.r) * 1.5 : vec2(a1.g - a.g, a2_.g - a.g); vec3 n = normalize(NORMAL + (-TANGENT * s.x + BINORMAL * s.y) * 1.1 * (1.0 - puddle)); float fr = 0.05 + 0.95 * pow5(1.0 - max(dot(n, VIEW), 0.0));
	vec3 r = how.g > 0.5 ? texture(mirror, vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + (n.xy - NORMAL.xy) * 0.10).rgb * min(fr * 0.9 + 0.015, 0.7) * smoothstep(0.15, 0.6, thick) : vec3(0.0);
	NORMAL = n; ALBEDO = c; ROUGHNESS = 0.18; SPECULAR = 0.0; EMISSION = c * 0.30 + r; ALPHA = in_ * mix(mix(0.93, 0.98, how.b), 0.50, clamp(wash + puddle * 0.45, 0.0, 1.0)) * mix(0.82, 1.0, smoothstep(0.05, 0.35, thick));
}
void light() {
	float d = dot(NORMAL, LIGHT) * min(ATTENUATION, 1.6);
	if (d > 0.002) { DIFFUSE_LIGHT += LIGHT_COLOR * (painted(d, 0.5, 0.15) * 0.764); vec3 h = normalize(LIGHT + VIEW); float nh = max(dot(NORMAL, h), 0.0); float q = nh * nh * -0.996 + 1.0; SPECULAR_LIGHT += LIGHT_COLOR * ((0.04 + 0.96 * pow5(1.0 - max(dot(VIEW, h), 0.0))) * min(0.0006 / (q * q), 5.0) * d); }
}

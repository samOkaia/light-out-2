shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
#include "tone.gdshaderinc"
// Posters, paint, rust runs and cement on the walls: one picture, one read, simple light.
uniform sampler2D tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying float brush; varying float soft;
void fragment() {
	vec4 a = texture(tex_a, UV); ALBEDO = a.rgb * 0.80; ALPHA = a.a; brush = a.g; soft = clamp(0.12 - VERTEX.z * 0.012, 0.12, 0.45);
	ROUGHNESS = 0.8; SPECULAR = 0.0; AO = 0.85; AO_LIGHT_AFFECT = 0.0;
}
void light() { float d = dot(NORMAL, LIGHT) * min(ATTENUATION, 1.6); if (d > 0.002) { DIFFUSE_LIGHT += LIGHT_COLOR * (painted(d, brush, soft) * 0.764); } }

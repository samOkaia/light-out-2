shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
uniform vec3 base : source_color;
void fragment() { ALBEDO = base; }

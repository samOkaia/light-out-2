shader_type spatial;
render_mode unshaded;
// The light body that casts his shadow: parts that are off cast none.
instance uniform float gone : instance_index(3) = 0.0;
void vertex() { if ((uint(gone + 0.5) >> uint(CUSTOM0.w + 0.5) & 1u) == 1u) VERTEX = vec3(0.0); }
void fragment() { ALBEDO = vec3(0.0); }

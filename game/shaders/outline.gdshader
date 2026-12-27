shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// Real geometry pushed outward: gets the same edge smoothing as everything else and cannot shimmer.
uniform float px = 1.9;       // width in pixels at a picture height of 1000
uniform float max_m = 0.028;  // never thicker than this in metres
uniform float min_m = 0.0012;
uniform vec3 ink : source_color = vec3(0.012, 0.016, 0.035);
void vertex() {
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float m = -v.z * px * 2.0 / (1000.0 * PROJECTION_MATRIX[1][1]);
	VERTEX += normalize(NORMAL) * clamp(m, min_m, max_m);
}
void fragment() { ALBEDO = ink; }

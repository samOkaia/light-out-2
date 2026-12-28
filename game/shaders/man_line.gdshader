shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// Real geometry pushed outward: gets the same edge smoothing as everything else and cannot shimmer.
uniform float px = 2.6;       // width in pixels at a picture height of 1000
uniform float max_m = 0.034;  // never thicker than this in metres
uniform float min_m = 0.0012;
uniform float back = 0.0;       // metres away from the eye: on a busy surface only the contour is left, no shards
uniform vec3 ink : source_color = vec3(0.012, 0.016, 0.035);
instance uniform float gone : instance_index(3) = 0.0;
void vertex() {
	if ((uint(gone + 0.5) >> uint(CUSTOM0.w + 0.5) & 1u) == 1u) VERTEX = vec3(0.0); else {
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float m = -v.z * px * 2.0 / (1000.0 * PROJECTION_MATRIX[1][1]);
	VERTEX += normalize(NORMAL) * clamp(m, min_m, max_m);
	if (back > 0.0) { vec3 e = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz; VERTEX += normalize(VERTEX - e) * back; }
	}
}
void fragment() { ALBEDO = ink; }

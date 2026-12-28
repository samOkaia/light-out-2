shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The glazier's light in the wet air. halo 0: a cone along -Z that fades towards its edge and its end. halo 1: a disc that always faces you.
uniform float halo = 0.0;
uniform vec3 color : source_color = vec3(1.0, 0.86, 0.62);
instance uniform float power : instance_index(0) = 1.0;
instance uniform float reach : instance_index(1) = 14.0;
instance uniform float white : instance_index(2) = 0.0;
varying vec3 at;
void vertex() {
	at = VERTEX;
	if (halo > 0.5) MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec3 c = mix(color, vec3(1.0, 0.98, 0.94), white);
	if (halo > 0.5) {
		vec2 q = (UV - 0.5) * 2.0; float r = length(q); float a = atan(q.y, q.x);
		float g = pow(max(1.0 - r, 0.0), 3.0) + 0.55 * exp(-r * 13.0); g *= 0.86 + 0.14 * sin(a * 9.0 + 2.0 * sin(a * 4.0));
		ALBEDO = c * g * power * smoothstep(1.0, 0.86, r);
	} else {
		float x = -at.z; float edge = pow(abs(dot(normalize(NORMAL), VIEW)), 1.7);
		float a = atan(at.y, at.x); float dust = 0.84 + 0.16 * sin(a * 3.0 + x * 0.9 - TIME * 0.7) * sin(a * 5.0 - x * 0.55 + TIME * 0.4);
		float f = (0.10 + 0.90 * exp(-x * 0.34)) * smoothstep(reach, reach * 0.72, x) * smoothstep(0.0, 0.20, x) * smoothstep(0.25, 1.6, -VERTEX.z);
		ALBEDO = c * edge * f * dust * power;
	}
}
